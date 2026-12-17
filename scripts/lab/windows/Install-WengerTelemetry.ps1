# Install-WengerTelemetry.ps1  (runs INSIDE a Windows lab box: WM-WS01 or WM-DC01)
# Installs Sysmon with the SwiftOnSecurity config and the Splunk Universal Forwarder, then drops in
# the two forwarder apps from this repo (what to collect, where to send it). Safe to re-run.
# Expects the installers + config + app folders already copied to C:\WengerLab.

$ErrorActionPreference = 'Stop'
$src = 'C:\WengerLab'
$uf  = 'C:\Program Files\SplunkUniversalForwarder'

# --- Sysmon
if (-not (Get-Service Sysmon64 -ErrorAction SilentlyContinue)) {
    & "$src\Sysmon64.exe" -accepteula -i "$src\sysmonconfig-export.xml" | Out-Null
    "Sysmon installed."
} else {
    & "$src\Sysmon64.exe" -c "$src\sysmonconfig-export.xml" | Out-Null
    "Sysmon already installed, config refreshed."
}

# --- Universal Forwarder
# GENRANDOMPASSWORD: the forwarder's local admin gets a random password nobody knows or stores.
# It's never logged into, it just ships logs. Runs as the low-privilege virtual account by default.
if (-not (Test-Path "$uf\bin\splunk.exe")) {
    $msi = (Get-ChildItem "$src\splunkforwarder-*.msi" | Select-Object -First 1).FullName
    $p = Start-Process msiexec.exe -Wait -PassThru -ArgumentList @(
        '/i', "`"$msi`"", 'AGREETOLICENSE=Yes', 'GENRANDOMPASSWORD=1',
        'SERVICESTARTTYPE=auto', 'LAUNCHSPLUNK=0', '/quiet', '/norestart')
    if ($p.ExitCode -ne 0) { throw "forwarder install failed, msiexec exit $($p.ExitCode)" }
    "Universal Forwarder installed."
}

# --- least privilege: the forwarder runs as the virtual account NT SERVICE\SplunkForwarder, which
# can't read the Sysmon channel by default (its ACL only allows admins + Event Log Readers), and
# fails with errorCode=5. Read-only log access is all it needs, so add it to Event Log Readers
# instead of running it as LocalSystem. Workstations/member servers only; a DC has no local groups.
$isDC = (Get-CimInstance Win32_ComputerSystem).DomainRole -ge 4
if (-not $isDC) {
    $members = (Get-LocalGroupMember 'Event Log Readers' -ErrorAction SilentlyContinue).Name
    if ($members -notcontains 'NT SERVICE\SplunkForwarder') {
        Add-LocalGroupMember -Group 'Event Log Readers' -Member 'NT SERVICE\SplunkForwarder'
        "Added NT SERVICE\SplunkForwarder to Event Log Readers."
    }
}

# DC version of the same fix. A DC has no local groups, and a virtual service account can't join a
# domain group, so grant read on each channel directly: add an ACE for the forwarder's service SID to
# the channel's security descriptor. 0x1 = read only. Skipped if the SID is already in there.
if ($isDC) {
    $sid = ((sc.exe showsid SplunkForwarder) | Select-String 'SERVICE SID:\s*(\S+)').Matches.Groups[1].Value
    foreach ($ch in 'Security', 'System', 'Application', 'Microsoft-Windows-Sysmon/Operational',
                    'Microsoft-Windows-PowerShell/Operational') {
        $cur = (wevtutil gl $ch | Select-String '^channelAccess:\s*(.+)$').Matches.Groups[1].Value.Trim()
        if ($cur -and $cur -notlike "*$sid*") {
            wevtutil sl $ch "/ca:$cur(A;;0x1;;;$sid)"
            "Granted read on $ch to forwarder SID."
        }
    }
}

# --- config as code: the two apps from the repo
foreach ($app in 'wm_windows_inputs', 'wm_forwarder_outputs') {
    Copy-Item "$src\$app" "$uf\etc\apps\" -Recurse -Force
}
"Forwarder apps deployed."

Restart-Service SplunkForwarder -ErrorAction SilentlyContinue
if ((Get-Service SplunkForwarder).Status -ne 'Running') { Start-Service SplunkForwarder }

Start-Sleep 10
Get-Service Sysmon64, SplunkForwarder | Format-Table Name, Status, StartType -AutoSize | Out-String
"Runs as: " + (Get-CimInstance Win32_Service -Filter "Name='SplunkForwarder'").StartName
"Connection to SIEM: " + (Test-NetConnection 10.10.10.30 -Port 9997 -WarningAction SilentlyContinue).TcpTestSucceeded
