# 02-Install-WengerDomain.ps1  (runs INSIDE WM-DC01, after 01 + reboot)
# Turns WM-DC01 into the first domain controller of a brand new forest: wengermotors.local.
# Installs AD DS + DNS, promotes, and reboots on its own when done (~5-10 min).
#
# The Directory Services Restore Mode password is passed in at run time, never stored here.

param(
    [Parameter(Mandatory)][string]$DsrmPassword,
    [string]$Domain  = 'wengermotors.local',
    [string]$NetBIOS = 'WENGERMOTORS'
)

$ErrorActionPreference = 'Stop'

if ((Get-CimInstance Win32_ComputerSystem).DomainRole -ge 4) { "Already a domain controller."; return }

Install-WindowsFeature AD-Domain-Services -IncludeManagementTools | Select-Object Success, RestartNeeded, FeatureResult | Format-List | Out-String

Import-Module ADDSDeployment
Install-ADDSForest `
    -DomainName $Domain `
    -DomainNetbiosName $NetBIOS `
    -InstallDns `
    -SafeModeAdministratorPassword (ConvertTo-SecureString $DsrmPassword -AsPlainText -Force) `
    -NoRebootOnCompletion:$false `
    -Force
