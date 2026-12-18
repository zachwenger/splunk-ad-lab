# Run-NewAdminAttack.ps1 - simulates DarkAxle escalating a low-priv account to Domain Admins
# after an earlier compromise. Fires 4728 (member added to a security-enabled global group).
Add-ADGroupMember -Identity "Domain Admins" -Members "intern.summer"
Get-ADGroupMember "Domain Admins" | Select-Object Name, SamAccountName
