#!/usr/bin/env bash
# TI - Desligamento programado de estacoes Linux Mint
# Versao 1.2 - tarefas de cron em horarios fixos, sem novo desligamento ao religar.
# Uso: sudo bash ./desligamento_linux_ti_v12.sh teste
#      sudo bash ./desligamento_linux_ti_v12.sh instalar 20:00
#      sudo bash ./desligamento_linux_ti_v12.sh status
#      sudo bash ./desligamento_linux_ti_v12.sh remover
set -euo pipefail

DESTINO='/usr/local/sbin/ti-desligamento-linux'
CONFIG='/etc/default/ti-desligamento-linux'
CRON='/etc/cron.d/ti-desligamento-linux'
ESTADO='/run/ti-desligamento-linux'

log() { printf '[TI-Desligamento] %s\n' "$*"; }
falha() { printf '[TI-Desligamento] ERRO: %s\n' "$*" >&2; exit 1; }
exigir_root() { [[ $EUID -eq 0 ]] || falha 'Execute com sudo bash.'; }

ajuda() {
  cat <<'TXT'
Modo teste (aviso grafico imediato + confirmacao + desligamento em 3 minutos):
  sudo bash ./desligamento_linux_ti_v12.sh teste

Instalar para todos os dias as 20h (altere HH:MM conforme a loja):
  sudo bash ./desligamento_linux_ti_v12.sh instalar 20:00

Consultar ou remover a programacao:
  sudo bash ./desligamento_linux_ti_v12.sh status
  sudo bash ./desligamento_linux_ti_v12.sh remover

PRODUCAO: aviso em T-10min, novo aviso em T-2min e desligamento em T.
Nao existe regra para desligar novamente caso o PC seja religado apos o horario.
O popup depende de haver um usuario logado na sessao grafica.
TXT
}

# Envia um aviso por DBus para usuarios logados na interface grafica.
# A mesma logica foi exercitada na VM, mas o popup depende do desktop.
avisar() {
  local titulo="$1" mensagem="$2" sessao ativo tipo uid usuario display xdg bus resultado=1
  local -A visitados=()
  command -v notify-send >/dev/null 2>&1 || { log 'notify-send nao encontrado.'; return 1; }

  if command -v loginctl >/dev/null 2>&1; then
    while IFS= read -r sessao; do
      [[ -n "$sessao" ]] || continue
      ativo=$(loginctl show-session "$sessao" -p Active --value 2>/dev/null || true)
      tipo=$(loginctl show-session "$sessao" -p Type --value 2>/dev/null || true)
      [[ "$ativo" == yes && ( "$tipo" == x11 || "$tipo" == wayland ) ]] || continue
      uid=$(loginctl show-session "$sessao" -p User --value 2>/dev/null || true)
      [[ "$uid" =~ ^[0-9]+$ && "$uid" -ge 1000 ]] || continue
      [[ -z "${visitados[$uid]+ok}" ]] || continue
      usuario=$(getent passwd "$uid" | cut -d: -f1)
      [[ -n "$usuario" ]] || continue
      display=$(loginctl show-session "$sessao" -p Display --value 2>/dev/null || true)
      xdg="/run/user/$uid"; bus="unix:path=$xdg/bus"
      if [[ "$tipo" == wayland ]]; then
        if runuser -u "$usuario" -- env XDG_RUNTIME_DIR="$xdg" DBUS_SESSION_BUS_ADDRESS="$bus" WAYLAND_DISPLAY=wayland-0 \
            /usr/bin/notify-send -u critical -t 30000 -i dialog-warning "$titulo" "$mensagem"; then
          resultado=0
        fi
      else
        if runuser -u "$usuario" -- env XDG_RUNTIME_DIR="$xdg" DBUS_SESSION_BUS_ADDRESS="$bus" DISPLAY="${display:-:0}" \
            /usr/bin/notify-send -u critical -t 30000 -i dialog-warning "$titulo" "$mensagem"; then
          resultado=0
        fi
      fi
      visitados[$uid]=1
    done < <(loginctl list-sessions --no-legend 2>/dev/null | awk '{print $1}')
  fi
  if [[ "$resultado" -ne 0 && -n "${SUDO_USER:-}" && "$SUDO_USER" != root ]]; then
    uid=$(id -u "$SUDO_USER" 2>/dev/null || true)
    if [[ "$uid" =~ ^[0-9]+$ ]]; then
      if runuser -u "$SUDO_USER" -- env XDG_RUNTIME_DIR="/run/user/$uid" DBUS_SESSION_BUS_ADDRESS="unix:path=/run/user/$uid/bus" DISPLAY="${DISPLAY:-:0}" \
          /usr/bin/notify-send -u critical -t 30000 -i dialog-warning "$titulo" "$mensagem"; then
        resultado=0
      fi
    fi
  fi
  if [[ "$resultado" -ne 0 ]]; then log 'Nao foi possivel mostrar a notificacao na sessao grafica.'; fi
  return "$resultado"
}

validar_horario() {
  [[ "${1:-}" =~ ^([01][0-9]|2[0-3]):[0-5][0-9]$ ]] || falha 'Horario invalido. Use HH:MM, por exemplo: 20:00.'
}

# Converte horario em minuto/hora de T-deslocamento, incluindo virada do dia.
cron_hora() {
  local total="$1" deslocamento="$2" m
  m=$(( (total + deslocamento + 1440) % 1440 ))
  printf '%d %d' "$((m % 60))" "$((m / 60))"
}

cancelar_anterior_se_nosso() {
  # A v1.1 marcava em /run quando ela propria agendava um shutdown.
  # Nao cancela um shutdown de terceiros por padrao.
  if [[ -e "$ESTADO/programado" ]]; then
    if /sbin/shutdown -c >/dev/null 2>&1; then
      log 'Desligamento pendente da versao antiga cancelado.'
    else
      log 'Confira se ha desligamento pendente: sudo shutdown --show'
    fi
  fi
  rm -rf "$ESTADO"
}

instalar() {
  exigir_root
  local horario="${1:-20:00}" total hh mm a10 a2 h10 h2 m10 m2
  validar_horario "$horario"
  command -v notify-send >/dev/null 2>&1 || falha 'Instale a dependencia: sudo apt install libnotify-bin'
  [[ -x /sbin/shutdown ]] || falha 'Comando /sbin/shutdown nao encontrado.'
  [[ -f "${BASH_SOURCE[0]}" ]] || falha 'Arquivo do script nao localizado.'
  command -v cron >/dev/null 2>&1 || falha 'Serviço cron nao encontrado (sudo apt install cron).'
  hh=${horario%%:*}; mm=${horario##*:}
  total=$(( 10#$hh * 60 + 10#$mm ))
  read -r m10 h10 <<< "$(cron_hora "$total" -10)"
  read -r m2  h2  <<< "$(cron_hora "$total" -2)"

  # Remove a regra antiga primeiro: evita novo agendamento enquanto migra.
  rm -f "$CRON"
  cancelar_anterior_se_nosso
  install -o root -g root -m 0755 "${BASH_SOURCE[0]}" "$DESTINO"
  printf 'HORARIO="%s"\nVERSAO="1.2"\n' "$horario" > "$CONFIG"
  chown root:root "$CONFIG"; chmod 0644 "$CONFIG"
  {
    printf 'SHELL=/bin/bash\nPATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin\n'
    printf '%s %s * * * root %s aviso10\n' "$m10" "$h10" "$DESTINO"
    printf '%s %s * * * root %s aviso2\n' "$m2" "$h2" "$DESTINO"
    printf '%s %s * * * root %s desligar\n' "$mm" "$hh" "$DESTINO"
  } > "$CRON"
  chown root:root "$CRON"; chmod 0644 "$CRON"
  if ! systemctl is-active --quiet cron; then
    systemctl enable --now cron || falha 'Nao foi possivel ativar o cron.'
  fi
  log "Instalado para TODOS OS DIAS: $horario."
  log 'Avisos: 10 minutos antes e 2 minutos antes, se houver sessao grafica.'
  log 'Desligamento: no horario configurado (pode haver atraso de segundos pelo cron).'
  log 'Ao ligar novamente depois do horario, o PC NAO desliga automaticamente pela rotina.'
}

aviso10() {
  exigir_root
  [[ -f "$CONFIG" ]] || exit 0
  # shellcheck disable=SC1090
  source "$CONFIG"
  avisar 'ATENCAO: DESLIGAMENTO PROGRAMADO' "Este computador sera desligado as ${HORARIO}. Salve seus arquivos. Restam 10 minutos." || true
}
aviso2() {
  exigir_root
  [[ -f "$CONFIG" ]] || exit 0
  # shellcheck disable=SC1090
  source "$CONFIG"
  avisar 'DESLIGAMENTO EM 2 MINUTOS' "Este computador sera desligado as ${HORARIO}. Salve seus arquivos agora." || true
}
desligar() {
  exigir_root
  [[ -f "$CONFIG" ]] || exit 0
  logger -t ti-desligamento 'Encerramento no horario diario configurado.' || true
  /sbin/shutdown -h now
}

teste() {
  exigir_root
  command -v notify-send >/dev/null 2>&1 || falha 'Instale libnotify-bin.'
  log 'Testando notificacao grafica. A VM AINDA NAO sera desligada.'
  if ! avisar 'TESTE DE NOTIFICACAO - TI' 'Aviso de teste. Ainda nao ha desligamento agendado.'; then
    falha 'Nao foi possivel mostrar o aviso. Nenhum desligamento foi agendado.'
  fi
  printf '\nVoce viu a notificacao? [s/N]: '
  read -r resp
  if [[ "$resp" != s && "$resp" != S && "$resp" != sim && "$resp" != SIM ]]; then
    log 'Teste cancelado. Nenhum desligamento foi programado.'
    exit 0
  fi
  /sbin/shutdown -h +3 'TESTE TI: desligamento em 3 minutos.'
  avisar 'TESTE: DESLIGAMENTO EM 3 MINUTOS' 'A VM sera desligada em aproximadamente 3 minutos.' || true
  log 'Teste programado para daqui a aproximadamente 3 minutos.'
  log 'Cancelar, se necessario: sudo shutdown -c'
}

status() {
  if [[ -f "$CRON" && -f "$CONFIG" ]]; then
    log 'Programacao instalada:'
    cat "$CONFIG"
    log 'Tarefas registradas:'
    cat "$CRON"
    if systemctl is-active --quiet cron; then log 'cron ativo'; else log 'ATENCAO: cron inativo'; fi
  else
    log 'Nenhuma rotina diaria instalada pelo script.'
  fi
}

remover() {
  exigir_root
  # Desliga cron primeiro, impedindo novas chamadas agendadas.
  rm -f "$CRON"
  cancelar_anterior_se_nosso
  rm -f "$CONFIG" "$DESTINO"
  log 'Rotina diaria removida. Nao havera novas tarefas de desligamento pelo cron.'
  log 'Caso tenha executado um teste manual, cancele com: sudo shutdown -c'
}

case "${1:-ajuda}" in
  teste) teste ;;
  instalar) instalar "${2:-20:00}" ;;
  status) status ;;
  remover) remover ;;
  aviso10) aviso10 ;;
  aviso2) aviso2 ;;
  desligar) desligar ;;
  ajuda|-h|--help) ajuda ;;
  *) ajuda; exit 2 ;;
esac
