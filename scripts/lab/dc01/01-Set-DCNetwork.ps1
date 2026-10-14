# 01-Set-DCNetwork.ps1  (runs INSIDE WM-DC01)
# Gets the box ready to become the domain controller: clear adapter names, static lab IP,
# DNS pointed at itself, right time zone, real hostname. Reboot after.
#
# Adapters are matched by MAC address (from VirtualBox) so there's no guessing which is which.

param(
    [Parameter(Mandatory)][string]$LabMac,   # NIC 1 = WengerLAN
    [string]$IP      = '10.10.10.10',
    [int]$Prefix     = 24,
    [string]$NewName = 'WM-DC01'
)

$ErrorActionPreference = 'Stop'
$LabMac = ($LabMac -replace '[:\-]', '').ToUpper() -replace '(..)(?!$)', '$1-'

$lab = Get-NetAdapter | Where-Object MacAddress -eq $LabMac
$nat = Get-NetAdapter | Where-Object { $_.MacAddress -ne $LabMac -and $_.Status -eq 'Up' } | Select-Object -First 1
if (-not $lab) { throw "No adapter with MAC $LabMac" }

if ($lab.Name -ne 'WengerLAN')    { Rename-NetAdapter -Name $lab.Name -NewName 'WengerLAN' }
if ($nat -and $nat.Name -ne 'Internet-NAT') { Rename-NetAdapter -Name $nat.Name -NewName 'Internet-NAT' }

# static IP on the lab side, no gateway (nothing to route to on WengerLAN)
Set-NetIPInterface -InterfaceAlias 'WengerLAN' -Dhcp Disabled
Get-NetIPAddress -InterfaceAlias 'WengerLAN' -AddressFamily IPv4 -ErrorAction SilentlyContinue |
    Remove-NetIPAddress -Confirm:$false
New-NetIPAddress -InterfaceAlias 'WengerLAN' -IPAddress $IP -PrefixLength $Prefix | Out-Null

# a DC is its own DNS server. Both adapters point at 127.0.0.1 so lookups never leak to
# the NAT side's DNS, and the NAT address never gets registered in the domain's DNS
Set-DnsClientServerAddress -InterfaceAlias 'WengerLAN'    -ServerAddresses 127.0.0.1
if ($nat) {
    Set-DnsClientServerAddress -InterfaceAlias 'Internet-NAT' -ServerAddresses 127.0.0.1
    Set-DnsClient -InterfaceAlias 'Internet-NAT' -RegisterThisConnectionsAddress $false
}

Set-TimeZone -Id 'Pacific Standard Time'

if ($env:COMPUTERNAME -ne $NewName) { Rename-Computer -NewName $NewName -Force }

Get-NetIPAddress -AddressFamily IPv4 | Where-Object InterfaceAlias -in 'WengerLAN', 'Internet-NAT' |
    Select-Object InterfaceAlias, IPAddress, PrefixLength | Format-Table -AutoSize | Out-String
"Time zone: $((Get-TimeZone).Id)"
"Rename to $NewName pending reboot."
