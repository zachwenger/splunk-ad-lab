gpupdate /force | Out-Null
auditpol /get /subcategory:"Process Creation","Logon","Account Lockout"
cmd.exe /c "echo wm-audit-marker-5b"
