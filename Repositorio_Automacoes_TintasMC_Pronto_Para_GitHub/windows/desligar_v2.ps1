# Suporte TI - Desligamento programado Windows (v2.0)
# Compatibilidade pretendida: Windows 7/10/11 e PowerShell 2.0+
# Instalar / alterar: powershell -NoProfile -ExecutionPolicy Bypass -File .\desligar_v2.ps1 -Acao instalar -Horario 20:00
# Consultar:          powershell -NoProfile -ExecutionPolicy Bypass -File .\desligar_v2.ps1 -Acao status
# Remover:            powershell -NoProfile -ExecutionPolicy Bypass -File .\desligar_v2.ps1 -Acao remover
# Atencao: /f fecha aplicativos a forca; confirme o horario de encerramento do caixa/GIX.

param(
    [ValidateSet('instalar', 'status', 'remover')]
    [string]$Acao = 'instalar',
    [string]$Horario = '20:00'
)

$ErrorActionPreference = 'Stop'
$Nome = 'Desligamento_Programado_Estacao'

function Testar-Administrador {
    $identidade = [Security.Principal.WindowsIdentity]::GetCurrent()
    $principal = New-Object -TypeName Security.Principal.WindowsPrincipal -ArgumentList $identidade
    return $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}

function Conectar-Agendador {
    $servico = New-Object -ComObject 'Schedule.Service'
    $servico.Connect()
    return $servico
}

try {
    if (($Acao -eq 'instalar' -or $Acao -eq 'remover') -and -not (Testar-Administrador)) {
        throw 'Abra o PowerShell como administrador para instalar, alterar ou remover.'
    }

    $servico = Conectar-Agendador
    $raiz = $servico.GetFolder('\')

    if ($Acao -eq 'remover') {
        try {
            $raiz.GetTask($Nome) | Out-Null
        } catch {
            Write-Host '[TI] Nenhuma tarefa encontrada para remover.'
            return
        }
        $raiz.DeleteTask($Nome, 0)
        Write-Host '[TI] Tarefa removida. Nao havera novos desligamentos por esta rotina.'
        Write-Host '[TI] Se ja houver contagem de shutdown ativa, cancele manualmente com: shutdown /a'
        return
    }

    if ($Acao -eq 'status') {
        try {
            $registrada = $raiz.GetTask($Nome)
        } catch {
            Write-Host '[TI] Desligamento automatico nao instalado.'
            return
        }
        $def = $registrada.Definition
        Write-Host ('[TI] Tarefa: ' + $Nome)
        Write-Host ('[TI] Ativa: ' + $registrada.Enabled)
        Write-Host ('[TI] Proxima execucao: ' + $registrada.NextRunTime)
        Write-Host ('[TI] Recuperar execucao perdida: ' + $def.Settings.StartWhenAvailable)
        Write-Host ('[TI] Comando: ' + $def.Actions.Item(1).Path + ' ' + $def.Actions.Item(1).Arguments)
        return
    }

    if ($Horario -notmatch '^([01][0-9]|2[0-3]):[0-5][0-9]$') {
        throw 'Horario invalido. Informe HH:MM, por exemplo 20:00 ou 21:30.'
    }

    $hora = [int]$Horario.Substring(0, 2)
    $minuto = [int]$Horario.Substring(3, 2)
    $proxima = (Get-Date).Date.AddHours($hora).AddMinutes($minuto)
    if ($proxima -le (Get-Date)) { $proxima = $proxima.AddDays(1) }

    # Agendador de Tarefas 2.0 via COM: compativel tambem com Windows 7.
    $tarefa = $servico.NewTask(0)
    $tarefa.RegistrationInfo.Description = 'Desliga a estacao diariamente no horario definido pelo Suporte TI.'
    $tarefa.RegistrationInfo.Author = 'Suporte TI'
    $tarefa.Principal.UserId = 'SYSTEM'
    $tarefa.Principal.LogonType = 5  # TASK_LOGON_SERVICE_ACCOUNT
    $tarefa.Principal.RunLevel = 1   # TASK_RUNLEVEL_HIGHEST

    $tarefa.Settings.Enabled = $true
    $tarefa.Settings.StartWhenAvailable = $false  # nao executar desligamento perdido
    $tarefa.Settings.WakeToRun = $false          # nao ligar computador para desligar
    $tarefa.Settings.DisallowStartIfOnBatteries = $false
    $tarefa.Settings.StopIfGoingOnBatteries = $false
    $tarefa.Settings.ExecutionTimeLimit = 'PT5M'

    $gatilho = $tarefa.Triggers.Create(2)       # TASK_TRIGGER_DAILY
    $gatilho.StartBoundary = $proxima.ToString('yyyy-MM-ddTHH:mm:ss')
    $gatilho.DaysInterval = 1
    $gatilho.Enabled = $true

    $acaoExecutavel = $tarefa.Actions.Create(0) # TASK_ACTION_EXEC
    $acaoExecutavel.Path = Join-Path $env:SystemRoot 'System32\shutdown.exe'
    $acaoExecutavel.Arguments = '/s /f /t 30 /c "Esta estacao sera desligada em 30 segundos. Salve seus arquivos."'

    # 6 = criar ou atualizar; 5 = executar como conta de servico (SYSTEM).
    $raiz.RegisterTaskDefinition($Nome, $tarefa, 6, 'SYSTEM', $null, 5) | Out-Null

    Write-Host ('[TI] Instalado/atualizado para todos os dias as ' + $Horario + '.')
    Write-Host '[TI] Desligamento forçado com aviso de 30 segundos.'
    Write-Host '[TI] Se religado apos o horario, o PC continua ligado ate o proximo dia.'
    Write-Host '[TI] A rotina nao executa tarefas perdidas e nao liga a maquina sozinha.'
} catch {
    Write-Error ('[TI] Falha: ' + $_.Exception.Message)
    exit 1
}
