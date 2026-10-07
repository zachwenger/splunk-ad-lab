# Set-LabInternet.ps1
# The lab's "air gap switch." Every VM has a second NIC on NAT so it can grab updates and
# installers during the build. Before running any attack, flip this off so nothing in the
# lab can reach the real internet. Works whether the VM is running or powered off.
#
#   .\Set-LabInternet.ps1 off      # air-gapped, attack mode
#   .\Set-LabInternet.ps1 on       # build mode
#   .\Set-LabInternet.ps1 off -Vm WM-SIEM

param(
    [Parameter(Mandatory)][ValidateSet('on', 'off')][string]$State,
    [string[]]$Vm = @('WM-SIEM', 'WM-DC01', 'WM-WS01')
)

$vbm = 'C:\Program Files\Oracle\VirtualBox\VBoxManage.exe'

foreach ($name in $Vm) {
    $info = & $vbm showvminfo $name --machinereadable 2>$null
    if ($LASTEXITCODE -ne 0) { Write-Host "$name : not built yet, skipping"; continue }

    $running = ($info | Select-String '^VMState="running"') -ne $null
    if ($running) { & $vbm controlvm $name setlinkstate2 $State }
    else          { & $vbm modifyvm $name --cableconnected2 $State }

    Write-Host "$name : internet NIC $State"
}
