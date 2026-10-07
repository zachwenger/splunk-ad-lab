# New-WengerLab.ps1
# Builds the Wenger Motors lab VMs in VirtualBox from one script, so anyone can rebuild
# the exact same lab instead of clicking through wizards. Safe to re-run: VMs that already
# exist get skipped, and VMs whose ISO isn't downloaded yet get skipped too.
#
# Network design (see architecture/network-design.md):
#   NIC 1 = WengerLAN  internal network, isolated, where the lab actually lives
#   NIC 2 = NAT        build-time internet only, unplugged with Set-LabInternet.ps1 before attacks

param(
    [string]$VmRoot    = 'D:\VMs\WengerMotors',
    [string]$UbuntuIso = 'D:\Downloads\ubuntu-26.04-live-server-amd64.iso',
    [string]$ServerIso = 'D:\Downloads\SERVER_EVAL_x64FRE_en-us.iso',
    [string]$Win10Iso  = 'D:\Downloads\Windows.iso',
    [string]$LabNet    = 'WengerLAN'
)

$ErrorActionPreference = 'Stop'
$vbm = 'C:\Program Files\Oracle\VirtualBox\VBoxManage.exe'

# PowerShell 5.1 doesn't throw on a failed exe, so check the exit code ourselves
function vb {
    & $vbm @args
    if ($LASTEXITCODE -ne 0) { throw "VBoxManage $($args -join ' ') failed ($LASTEXITCODE)" }
}

$lab = @(
    # Splunk lives here. 4 GB is the floor for Splunk to index without choking.
    @{ Name = 'WM-SIEM'; OsType = 'Ubuntu_64';      RamMB = 4096; Cpus = 2; DiskGB = 80; Iso = $UbuntuIso; Gfx = 'vmsvga'
       # Splunk web + SSH reachable from the host only (127.0.0.1), never from the home network
       Forwards = @('ssh,tcp,127.0.0.1,2222,,22', 'splunkweb,tcp,127.0.0.1,8000,,8000') }
    @{ Name = 'WM-DC01'; OsType = 'Windows2022_64'; RamMB = 3072; Cpus = 2; DiskGB = 50; Iso = $ServerIso; Gfx = 'vboxsvga'; Forwards = @() }
    @{ Name = 'WM-WS01'; OsType = 'Windows10_64';   RamMB = 3072; Cpus = 2; DiskGB = 50; Iso = $Win10Iso;  Gfx = 'vboxsvga'; Forwards = @() }
)

$existing = (& $vbm list vms) -join "`n"

foreach ($vm in $lab) {
    $name = $vm.Name
    if ($existing -match [regex]::Escape("`"$name`"")) { Write-Host "$name : already exists, skipping"; continue }
    if (-not (Test-Path $vm.Iso)) { Write-Host "$name : ISO not downloaded yet ($($vm.Iso)), skipping for now"; continue }

    Write-Host "$name : creating"
    vb createvm --name $name --ostype $vm.OsType --basefolder $VmRoot --register | Out-Null

    vb modifyvm $name --memory $vm.RamMB --cpus $vm.Cpus --vram 128 --graphicscontroller $vm.Gfx `
        --nic1 intnet --intnet1 $LabNet `
        --nic2 nat --cableconnected2 on `
        --boot1 dvd --boot2 disk --boot3 none --boot4 none `
        --audio-enabled off --clipboard-mode bidirectional

    foreach ($rule in $vm.Forwards) { vb modifyvm $name --natpf2 $rule }

    $disk = Join-Path $VmRoot "$name\$name.vdi"
    vb createmedium disk --filename $disk --size ($vm.DiskGB * 1024) --format VDI | Out-Null
    vb storagectl $name --name SATA --add sata --controller IntelAhci --portcount 2
    vb storageattach $name --storagectl SATA --port 0 --device 0 --type hdd --medium $disk
    vb storageattach $name --storagectl SATA --port 1 --device 0 --type dvddrive --medium $vm.Iso

    Write-Host "$name : done ($($vm.RamMB) MB RAM, $($vm.DiskGB) GB disk, NIC1=$LabNet, NIC2=NAT)"
}

Write-Host "`nLab VMs now registered:"
& $vbm list vms | Select-String 'WM-'
