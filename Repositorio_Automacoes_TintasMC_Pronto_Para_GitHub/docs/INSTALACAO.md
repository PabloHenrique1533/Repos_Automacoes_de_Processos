# Instalação e operação dos scripts

Endereço do repositório: https://github.com/PabloHenrique1533/Repos_Automacoes_de_Processos

> **Aviso:** os comandos de download funcionam depois que estes arquivos tiverem sido publicados na branch `main` do repositório. O repositório é público. Para uso em produção, preferir links fixados por commit/tag revisado (não `main`) e hashes conferidos. Scripts locais operam sem internet depois de instalados.

## Linux Mint — baixar e instalar às 20h com verificação

Execute no terminal da estação autorizada:

```bash
curl -fsSL 'https://raw.githubusercontent.com/PabloHenrique1533/Repos_Automacoes_de_Processos/main/linux/desligamento_linux_ti_v12.sh' -o /tmp/desligamento_linux_ti_v12.sh && echo '647a92ded559f4c00808e50f778c60950cae4e44475888c492996fd743b6c889  /tmp/desligamento_linux_ti_v12.sh' | sha256sum -c - && sudo bash /tmp/desligamento_linux_ti_v12.sh instalar 20:00
```

Para alterar o horário (ex. 21h):

```bash
curl -fsSL 'https://raw.githubusercontent.com/PabloHenrique1533/Repos_Automacoes_de_Processos/main/linux/desligamento_linux_ti_v12.sh' -o /tmp/desligamento_linux_ti_v12.sh && echo '647a92ded559f4c00808e50f778c60950cae4e44475888c492996fd743b6c889  /tmp/desligamento_linux_ti_v12.sh' | sha256sum -c - && sudo bash /tmp/desligamento_linux_ti_v12.sh instalar 21:00
```

Para consultar e remover sem o download original:

```bash
sudo /usr/local/sbin/ti-desligamento-linux status
sudo /usr/local/sbin/ti-desligamento-linux remover
```

**Atenção:** o modo instalado copia o próprio script para `/usr/local/sbin/ti-desligamento-linux`. A instalação verifica `notify-send`, `cron` e outras dependências. Notificações exigem sessão gráfica ativa. Se `curl` não existir, instalar pelo procedimento interno aprovado ou baixar o arquivo manualmente.

## Windows — arquivo original recebido (não homologado)

O script `windows/desligar.ps1` só registra tarefa fixa diária às 20h. **Não usar para produção sem revisão**, porque contém `/f` (fecha aplicativos à força), `StartWhenAvailable` (pode tentar executar tarefa atrasada após o horário) e só avisa 30 segundos antes do desligamento. Também depende dos cmdlets `ScheduledTasks` (não funciona diretamente em Windows 7). 

Para apenas baixar e verificar (PowerShell moderno):

```powershell
$u='https://raw.githubusercontent.com/PabloHenrique1533/Repos_Automacoes_de_Processos/main/windows/desligar.ps1'; $p=Join-Path $env:TEMP 'desligar.ps1'; Invoke-WebRequest -Uri $u -OutFile $p; if ((Get-FileHash -Algorithm SHA256 $p).Hash -ne '91a7cb973ac7edc1e3cc715725960fc52faad870a8f6766ec0ec817b9ccaffe2'.ToUpper()) { throw 'SHA-256 incorreto. Nao executar.' }; Write-Host 'Download verificado:' $p
```

A execução do arquivo Windows exige PowerShell administrador e aprovação do procedimento. Para remover a tarefa criada pelo script original, no PowerShell como administrador:

```powershell
Unregister-ScheduledTask -TaskName 'Desligamento_Programado_Estacao' -Confirm:$false
```

O comando de remoção acima depende dos cmdlets `ScheduledTasks`.

## Regras de implantação

1. Homologar Linux Mint XFCE/MATE em VM e uma estação real, observando popup e desligamento no horário.
2. Revisar o script Windows para remover `/f`, definir notificação mais antecipada e evitar execução fora do horário antes de distribuir.
3. Confirmar horários e exceções por loja. Evitar servidores e equipamentos com operações noturnas.
4. Registrar loja, estação, data e horário instalado. Mudanças no GitHub **não atualizam automaticamente** tarefas já instaladas.
