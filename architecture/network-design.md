# Network design

Wenger Motors runs on one isolated network called **WengerLAN**. Nothing in the lab is reachable from my home network or the internet, which is the whole point: I'm going to run real attack tools against these machines.

## Topology

```mermaid
flowchart LR
    subgraph HOST["My PC (Windows 11 host)"]
        browser["Browser → 127.0.0.1:8000<br/>(Splunk Web)"]
        ps["PowerShell → 127.0.0.1:2222<br/>(SSH to WM-SIEM)"]
    end

    subgraph LAN["WengerLAN — 10.10.10.0/24 (VirtualBox internal network, isolated)"]
        dc["WM-DC01<br/>10.10.10.10<br/>Domain Controller · DNS"]
        ws["WM-WS01<br/>10.10.10.20<br/>Workstation (victim)"]
        siem["WM-SIEM<br/>10.10.10.30<br/>Splunk Enterprise"]
        kali["WM-KALI<br/>10.10.10.66<br/>Attacker (DarkAxle)"]
    end

    ws -- "logs (UF → 9997)" --> siem
    dc -- "logs (UF → 9997)" --> siem
    kali -. "attacks" .-> ws
    kali -. "attacks" .-> dc
    browser -. "NAT port-forward, localhost only" .-> siem
    ps -. "NAT port-forward, localhost only" .-> siem
```

## IP plan

| Host | IP | Role | Notes |
|---|---|---|---|
| `WM-DC01` | 10.10.10.10 | Domain Controller, AD DS, DNS | Every Windows box uses it for DNS |
| `WM-WS01` | 10.10.10.20 | Domain-joined workstation | The machine DarkAxle goes after |
| `WM-SIEM` | 10.10.10.30 | Splunk Enterprise on Ubuntu Server | Receives logs on 9997 |
| `WM-KALI` | 10.10.10.66 | Attacker | Only powered on for network attacks |

Domain: `wengermotors.local`. No default gateway on WengerLAN, because there's nothing to route to.

## Two NICs per VM

| NIC | Attached to | Why |
|---|---|---|
| NIC 1 | Internal network `WengerLAN` | Where the lab lives. VMs talk to each other here and nowhere else. |
| NIC 2 | NAT | Build-time internet only: OS updates, Splunk and Sysmon installers. |

Before any attack runs, [`Set-LabInternet.ps1 off`](../scripts/lab/Set-LabInternet.ps1) unplugs NIC 2 on every VM, so the lab is fully air-gapped. Flip it back on only when something needs downloading.

`WM-SIEM` also has two NAT port forwards so I can use it from my PC: Splunk Web (`127.0.0.1:8000`) and SSH (`127.0.0.1:2222`). Both bind to `127.0.0.1`, so they're only reachable from my own machine and never from anything else on my home Wi-Fi.

## RAM budget (16 GB host)

| VM | RAM |
|---|---|
| Host OS (Windows 11) | ~4 GB |
| `WM-SIEM` | 4 GB |
| `WM-DC01` | 3 GB |
| `WM-WS01` | 3 GB |
| **Total, log-collection mode** | **~14 GB** |

Kali stays off most of the time, because most Atomic Red Team tests run locally on `WM-WS01`. For network attacks (password spray over SMB, for example), I drop the SIEM and workstation to 3 GB and 2 GB and bring Kali up.

## Reproducible build

All VMs are created by [`scripts/lab/New-WengerLab.ps1`](../scripts/lab/New-WengerLab.ps1), not by clicking through VirtualBox. Running it again rebuilds the same hardware, the same networks, and the same port forwards.
