Get-Service SplunkForwarder,Sysmon64 -ErrorAction SilentlyContinue | Format-Table Name,Status -Auto | Out-String
(Test-NetConnection 10.10.10.30 -Port 9997).TcpTestSucceeded
