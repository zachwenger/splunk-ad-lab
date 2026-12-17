# move the forwarder off LocalSystem onto its virtual account (DC installs default to LocalSystem)
$uf='C:\Program Files\SplunkUniversalForwarder'
Stop-Service SplunkForwarder
sc.exe config SplunkForwarder obj= "NT SERVICE\SplunkForwarder" | Out-Null
# virtual account needs full control of its own install dir (it writes indexes/state/logs there)
icacls $uf /grant "NT SERVICE\SplunkForwarder:(OI)(CI)F" /T /C /Q | Out-Null
Start-Service SplunkForwarder
Start-Sleep 20
"Runs as: " + (Get-CimInstance Win32_Service -Filter "Name='SplunkForwarder'").StartName
(Get-Service SplunkForwarder).Status
Get-Content "$uf\var\log\splunk\splunkd.log" -Tail 400 | Select-String 'errorCode|ERROR|WARN.*Winevent' | Select-Object -Last 8
