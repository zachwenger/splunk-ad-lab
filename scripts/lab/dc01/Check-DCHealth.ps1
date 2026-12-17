# quick "is this DC actually healthy" check. run after any unclean shutdown.
Write-Output "--- services ---"
foreach($s in 'NTDS','DNS','Kdc','Netlogon','W32Time'){ $x=Get-Service $s -ErrorAction SilentlyContinue; "{0,-10} {1}" -f $s,$x.Status }
Write-Output "--- time ---"; Get-Date
Write-Output "--- dcdiag (brief) ---"
dcdiag /q 2>&1 | Select-Object -First 20
Write-Output "--- users ---"
(Get-ADUser -Filter *).Count
