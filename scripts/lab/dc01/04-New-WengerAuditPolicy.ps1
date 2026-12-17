# 04-New-WengerAuditPolicy.ps1  (runs ON WM-DC01, as a domain admin)
# Builds one GPO, "WM-Audit-Policy", linked at the domain root, that turns on the logging the Phase 2
# detections need. Without an audit policy Windows just doesn't write most security events, so there
# would be nothing in Splunk to detect on. Safe to re-run.
#
#   Advanced audit subcategories -> logons, lockouts, account/group changes, Kerberos, process creation
#   4688 command line            -> so we see WHAT ran, not just that something ran
#   PowerShell script block log  -> event 4104, the decoded script (beats -enc obfuscation)
#
# Advanced audit settings aren't a registry value, they live in an audit.csv file inside the GPO's
# SYSVOL folder, so this script writes that file by hand and tells AD the GPO has it (the extension GUIDs).

$ErrorActionPreference = 'Stop'
Import-Module GroupPolicy, ActiveDirectory

$name   = 'WM-Audit-Policy'
$domain = Get-ADDomain
$gpo    = Get-GPO -Name $name -ErrorAction SilentlyContinue
if (-not $gpo) { $gpo = New-GPO -Name $name -Comment 'Wenger Motors lab: audit policy + PowerShell logging (Phase 1 step 5b)' }

# --- registry-based settings (these ride in Registry.pol, Set-GPRegistryValue handles it)
Set-GPRegistryValue -Name $name -Key 'HKLM\Software\Microsoft\Windows\CurrentVersion\Policies\System\Audit' `
    -ValueName 'ProcessCreationIncludeCmdLine_Enabled' -Type DWord -Value 1 | Out-Null
Set-GPRegistryValue -Name $name -Key 'HKLM\Software\Policies\Microsoft\Windows\PowerShell\ScriptBlockLogging' `
    -ValueName 'EnableScriptBlockLogging' -Type DWord -Value 1 | Out-Null

# --- advanced audit policy (audit.csv). Setting value: 1 = success, 2 = failure, 3 = both
$sub = @(
  @('Audit Credential Validation',                 '{0CCE923F-69AE-11D9-BED3-505054503030}', 3),
  @('Audit Kerberos Authentication Service',       '{0CCE9242-69AE-11D9-BED3-505054503030}', 3),
  @('Audit Kerberos Service Ticket Operations',    '{0CCE9240-69AE-11D9-BED3-505054503030}', 3),
  @('Audit Logon',                                 '{0CCE9215-69AE-11D9-BED3-505054503030}', 3),
  @('Audit Logoff',                                '{0CCE9216-69AE-11D9-BED3-505054503030}', 1),
  @('Audit Account Lockout',                       '{0CCE9217-69AE-11D9-BED3-505054503030}', 3),
  @('Audit Special Logon',                         '{0CCE921B-69AE-11D9-BED3-505054503030}', 1),
  @('Audit User Account Management',               '{0CCE9235-69AE-11D9-BED3-505054503030}', 3),
  @('Audit Computer Account Management',           '{0CCE9236-69AE-11D9-BED3-505054503030}', 3),
  @('Audit Security Group Management',             '{0CCE9237-69AE-11D9-BED3-505054503030}', 3),
  @('Audit Directory Service Changes',             '{0CCE923C-69AE-11D9-BED3-505054503030}', 1),
  @('Audit Process Creation',                      '{0CCE922B-69AE-11D9-BED3-505054503030}', 1),
  @('Audit Other Object Access Events',            '{0CCE9227-69AE-11D9-BED3-505054503030}', 3),  # scheduled tasks 4698
  @('Audit Audit Policy Change',                   '{0CCE922F-69AE-11D9-BED3-505054503030}', 1)
)
$csv = @('Machine Name,Policy Target,Subcategory,Subcategory GUID,Inclusion Setting,Exclusion Setting,Setting Value')
$word = @{ 1 = 'Success'; 2 = 'Failure'; 3 = 'Success and Failure' }
foreach ($s in $sub) { $csv += ",System,$($s[0]),$($s[1]),$($word[$s[2]]),,$($s[2])" }

$gpoPath = "\\$($domain.DNSRoot)\SYSVOL\$($domain.DNSRoot)\Policies\{$($gpo.Id)}"
$auditDir = "$gpoPath\Machine\Microsoft\Windows NT\Audit"
$secDir   = "$gpoPath\Machine\Microsoft\Windows NT\SecEdit"
New-Item -ItemType Directory -Force $auditDir, $secDir | Out-Null
Set-Content "$auditDir\audit.csv" $csv -Encoding ASCII

# make advanced audit policy win over the old 9 basic categories
@"
[Unicode]
Unicode=yes
[Version]
signature="`$CHICAGO`$"
Revision=1
[Registry Values]
MACHINE\System\CurrentControlSet\Control\Lsa\SCENoApplyLegacyAuditPolicy=4,1
"@ | Set-Content "$secDir\GptTmpl.inf" -Encoding Unicode

# --- tell AD this GPO carries those two files: client-side extension GUID pairs, in ascending order
$gpoDn = "CN={$($gpo.Id)},CN=Policies,CN=System,$($domain.DistinguishedName)"
$ext = '[{35378EAC-683F-11D2-A89A-00C04FBBCFA2}{D02B1F72-3407-48AE-BA88-E8213C6761F1}]' +
       '[{827D319E-6EAC-11D2-A4EA-00C04F79F83A}{803E14A0-B4FB-11D0-A0D0-00A0C90F574B}]' +
       '[{F3CCC681-B74C-4060-9F26-CD84525DCA2A}{0F3F3735-573D-9804-99E4-AB2A69BA5FD4}]'
$obj = Get-ADObject $gpoDn -Properties versionNumber
$newVer = [int]$obj.versionNumber + 1
Set-ADObject $gpoDn -Replace @{ gPCMachineExtensionNames = $ext; versionNumber = $newVer }
# GPT.INI must carry the same version or clients think nothing changed
Set-Content "$gpoPath\GPT.INI" "[General]`r`nVersion=$newVer" -Encoding ASCII

# --- link at the domain root (applies to DC01, WS01, everything)
$linked = (Get-GPInheritance -Target $domain.DistinguishedName).GpoLinks | Where-Object DisplayName -eq $name
if (-not $linked) {
    New-GPLink -Name $name -Target $domain.DistinguishedName -LinkEnabled Yes | Out-Null
}
"GPO ready: $name  (version $newVer)"
gpupdate /force | Out-Null
"--- applied on this DC ---"
auditpol /get /subcategory:"Process Creation","Logon","Account Lockout","User Account Management","Kerberos Authentication Service"
