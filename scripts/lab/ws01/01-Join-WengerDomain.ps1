# 01-Join-WengerDomain.ps1  (runs INSIDE WM-WS01)
# Puts the workstation on the lab network and joins it to wengermotors.local:
# adapters matched by MAC, static 10.10.10.20, DNS pointed at the DC, Pacific time,
# renamed WM-WS01, computer account dropped straight into the Workstations OU. Reboots when done.
# The domain join password is passed in at run time, never stored in the repo.

param(
    [Parameter(Mandatory)][string]$LabMac,          # NIC 1 = WengerLAN
    [Parameter(Mandatory)][string]$JoinUser,        # e.g. WENGERMOTORS\Administrator
    [Parameter(Mandatory)][string]$JoinPassword,
    [string]$IP       = '10.10.10.20',
    [string]$DnsIP    = '10.10.10.10',
    [string]$Domain   = 'wengermotors.local',
    [string]$OUPath   = 'OU=Workstations,OU=WengerMotors,DC=wengermotors,DC=local',
    [string]$NewName  = 'WM-WS01'
)

$ErrorActionPreference = 'Stop'

$edition = (Get-CimInstance Win32_OperatingSystem).Caption
if ($edition -notmatch 'Pro|Enterprise|Education') { throw "$edition can't join a domain. Needs Pro or higher." }

$LabMac = ($LabMac -replace '[:\-]', '').ToUpper() -replace '(..)(?!$)', '$1-'
$lab = Get-NetAdapter | Where-Object MacAddress -eq $LabMac
$nat = Get-NetAdapter | Where-Object { $_.MacAddress -ne $LabMac } | Select-Object -First 1
if (-not $lab) { throw "No adapter with MAC $LabMac" }
if ($lab.Name -ne 'WengerLAN') { Rename-NetAdapter -Name $lab.Name -NewName 'WengerLAN' }
if ($nat -and $nat.Name -ne 'Internet-NAT') { Rename-NetAdapter -Name $nat.Name -NewName 'Internet-NAT' }

Set-NetIPInterface -InterfaceAlias 'WengerLAN' -Dhcp Disabled
Get-NetIPAddress -InterfaceAlias 'WengerLAN' -AddressFamily IPv4 -ErrorAction SilentlyContinue | Remove-NetIPAddress -Confirm:$false
New-NetIPAddress -InterfaceAlias 'WengerLAN' -IPAddress $IP -PrefixLength 24 | Out-Null
Set-DnsClientServerAddress -InterfaceAlias 'WengerLAN' -ServerAddresses $DnsIP
Set-TimeZone -Id 'Pacific Standard Time'

# the join needs DNS (53) and LDAP (389) on the DC. Ping isn't a real test: the DC's firewall
# can drop ICMP, and a freshly set IP needs a few seconds before it's usable. Retry up to 60s.
$ok = $false
for ($i = 0; $i -lt 12 -and -not $ok; $i++) {
    try {
        Resolve-DnsName $Domain -Server $DnsIP -ErrorAction Stop | Out-Null
        $ok = (Test-NetConnection $DnsIP -Port 389 -WarningAction SilentlyContinue).TcpTestSucceeded
    } catch { $ok = $false }
    if (-not $ok) { Start-Sleep 5 }
}
if (-not $ok) { throw "DC at $DnsIP isn't answering DNS + LDAP after 60s" }
"DC reachable (DNS + LDAP 389) and $Domain resolves."

$cred = New-Object System.Management.Automation.PSCredential($JoinUser, (ConvertTo-SecureString $JoinPassword -AsPlainText -Force))
if ((Get-CimInstance Win32_ComputerSystem).PartOfDomain) { "Already joined to $((Get-CimInstance Win32_ComputerSystem).Domain)."; return }

# rename and join in two passes. Doing both in one Add-Computer call joins fine but the rename
# often fails with "The directory service is busy" (hit this on the first build).
if ($env:COMPUTERNAME -ne $NewName) {
    Rename-Computer -NewName $NewName -Force
    "Renamed to $NewName. Rebooting. Run this script again after the reboot to join the domain."
    Restart-Computer -Force
    return
}

Add-Computer -DomainName $Domain -OUPath $OUPath -Credential $cred -Force
"Joined $Domain as $NewName in $OUPath. Rebooting."
Restart-Computer -Force
