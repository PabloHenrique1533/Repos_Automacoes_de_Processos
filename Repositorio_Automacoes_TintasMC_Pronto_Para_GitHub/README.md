# Repositório de Automações de Processos — Suporte TI

Repositório de distribuição de scripts para estações Windows e Linux Mint. **Repositório público:** nunca incluir senhas, chaves, tokens, logs pessoais, IPs internos ou dados de lojas.

## Arquivos

- `linux/desligamento_linux_ti_v12.sh`: avisos gráficos 10 e 2 minutos antes; desliga diariamente no horário instalado; não desliga novamente se religado depois da hora naquele dia.
- `windows/desligar.ps1`: cria tarefa Windows às 20h, com `/f` (**fecha programas à força; pode causar perda de dados**), aviso de apenas 30 segundos e `StartWhenAvailable` (**pode executar tarefa perdida fora do horário**). Não homologar para produção antes de revisar esses riscos. Não é compatível com PowerShell antigo/Windows 7 sem os cmdlets ScheduledTasks.

Os dois arquivos foram copiados sem alteração dos arquivos enviados. O Linux passou em `bash -n`; execução em estação real não foi validada aqui.

Consulte `docs/INSTALACAO.md` para baixar, validar o SHA-256, instalar ou remover. Instale somente em estação autorizada, jamais em servidor/caixa em fechamento.
