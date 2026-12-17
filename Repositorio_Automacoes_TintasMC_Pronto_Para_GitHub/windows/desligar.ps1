$Acao = New-ScheduledTaskAction -Execute "shutdown.exe" -Argument '/s /f /t 30 /c "Esta estacao sera desligada automaticamente em 30 segundos. Salve seus arquivos."'
$Gatilho = New-ScheduledTaskTrigger -Daily -At "20:00"
$Config = New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -StartWhenAvailable
Register-ScheduledTask -TaskName "Desligamento_Programado_Estacao" -Action $Acao -Trigger $Gatilho -Settings $Config -User "SYSTEM" -Force
