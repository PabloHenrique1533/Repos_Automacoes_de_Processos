# Atualizacao do desligamento Windows — V2

Esta versao mantem o desligamento forcado (`/s /f /t 30`), mas evita executar a tarefa perdida depois de ligar o computador. Usa API COM do Agendador de Tarefas (prevista para Windows 7/10/11).

## Publicacao no GitHub

O repositorio esta disponivel em https://github.com/PabloHenrique1533/Repos_Automacoes_de_Processos . Publique `desligar_v2.ps1` no diretorio:

`Repositorio_Automacoes_TintasMC_Pronto_Para_GitHub/windows/`

Mantenha `desligar.ps1` apenas como historico e use a V2 daqui em diante.

## Instalar localmente (PowerShell como administrador)

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File '.\desligar_v2.ps1' -Acao instalar -Horario 20:00
```

Para alterar o horario: executar de novo com `-Horario 21:00`.

Para consultar: `powershell.exe -NoProfile -ExecutionPolicy Bypass -File '.\desligar_v2.ps1' -Acao status`

Para remover: `powershell.exe -NoProfile -ExecutionPolicy Bypass -File '.\desligar_v2.ps1' -Acao remover`

## Instalar com um comando baixando do GitHub

Depois de publicar **exatamente este arquivo**, execute no PowerShell como administrador:

```powershell
$u='https://raw.githubusercontent.com/PabloHenrique1533/Repos_Automacoes_de_Processos/main/Repositorio_Automacoes_TintasMC_Pronto_Para_GitHub/windows/desligar_v2.ps1'; $p=Join-Path $env:TEMP 'desligar_v2.ps1'; (New-Object Net.WebClient).DownloadFile($u,$p); $h=[BitConverter]::ToString(([Security.Cryptography.SHA256]::Create().ComputeHash([IO.File]::ReadAllBytes($p)))).Replace('-','').ToLowerInvariant(); if($h -ne '28207d7b2086c782b616920d6df8d1c79e0975c7d8f87f5ea0f26173eddcf51f') { throw 'Arquivo alterado ou hash diferente. Nao executar.' }; powershell.exe -NoProfile -ExecutionPolicy Bypass -File $p -Acao instalar -Horario 20:00
```

Esse comando verifica o hash antes de executar e usa `-ExecutionPolicy Bypass` apenas no processo filho, sem alterar a politica permanente. Em Windows 7, HTTPS pode exigir suporte atualizado a TLS.

SHA-256 esperado: `28207d7b2086c782b616920d6df8d1c79e0975c7d8f87f5ea0f26173eddcf51f`

## Comportamento

- 20h00 — inicia `shutdown.exe /s /f /t 30`; desligamento aproximadamente 30 segundos depois.
- Se o PC estiver desligado as 20h, nao ha tarefa atrasada ao ligar as 21h.
- Ao executar de novo com outro horario, a tarefa existente e atualizada.
- Sem internet, o computador continua com a agenda instalada.

**Cuidado:** `/f` encerra aplicacoes sem salvar. Confirmar com o responsavel da loja que o fechamento de caixa e o processamento GIX estao concluidos. Nunca aplicar em servidores ou estacoes com rotinas noturnas.

A sintaxe/compatibilidade nao foi testada num Windows real aqui. Validar em uma estacao-piloto antes de distribuir.
