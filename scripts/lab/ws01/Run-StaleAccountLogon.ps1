# Run-StaleAccountLogon.ps1 - simulates DarkAxle using stolen svc-backup credentials (found in a
# backup script, a share, or a breach dump) to log on INTERACTIVELY from a workstation.
# svc-backup exists only to run scheduled backup jobs - it should never produce an interactive
# (Logon_Type 2) or RDP (Logon_Type 10) session. That mismatch between what the account is for
# and how it's being used is the whole signal, independent of whether the password is "valid".
#
# Run from a non-DC host (WS01) so the logon goes through a real network auth round trip -
# running this same idea FROM the DC itself short-circuits locally before any Security event
# is logged (found that out the hard way testing a disabled-account version of this attack -
# see build log).
whoami
