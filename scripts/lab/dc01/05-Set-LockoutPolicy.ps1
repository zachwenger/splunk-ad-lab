# 05-Set-LockoutPolicy.ps1 (runs ON WM-DC01, domain admin)
# Wenger Motors had no account lockout policy (threshold 0 = never locks). That's a real finding:
# without it, a brute force against one account runs forever with nothing to stop it, and this
# detection (T1110.001) has no lockout event (4740) to catch. 5 bad attempts / 30 min window / 30 min
# lockout is a common baseline (CIS-aligned: enough to stop fast brute force, not so low that typos
# lock people out constantly).
Set-ADDefaultDomainPasswordPolicy -Identity (Get-ADDomain).DistinguishedName `
    -LockoutThreshold 5 -LockoutDuration 00:30:00 -LockoutObservationWindow 00:30:00
Get-ADDefaultDomainPasswordPolicy | Select-Object LockoutThreshold,LockoutDuration,LockoutObservationWindow
