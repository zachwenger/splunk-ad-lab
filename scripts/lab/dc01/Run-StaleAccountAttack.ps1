# Run-StaleAccountAttack.ps1 - simulates DarkAxle reusing an old, disabled account they found
# credentials for (e.g. from a breach dump or a forgotten shared doc), rather than one they
# created themselves (that's detection 4). Disables the account first to make it genuinely
# stale/offboarded, then attempts a logon with it - the disabled-account logon attempt itself
# is EventCode 4625 with a specific sub-status (0xC0000072), distinct from a plain bad password.
Disable-ADAccount -Identity "t.brooks"
Get-ADUser -Identity "t.brooks" -Properties Enabled | Select-Object Name, Enabled

Start-Sleep -Seconds 3
net use \\WM-DC01\C$ /user:WENGERMOTORS\t.brooks "WhateverPassword123!"
net use \\WM-DC01\C$ /delete 2>$null
