# Build log

A running journal of how this lab got built: what I did, why, what broke, and how I fixed it. Newest entries go at the bottom.

**Screenshots** live in [`evidence/screenshots/`](../evidence/screenshots/), named `P<phase>-<step>-<what>.png` (for example `P1-03-splunk-first-login.png`). Screenshots of the VM screens are taken host-side with `VBoxManage controlvm <vm> screenshotpng`, which captures the VM's real display with no desktop or cropping.

---

## Phase 0 — Detection-as-code pipeline (2026-09-30)

- Set up the repo layout, a [required-fields schema](../detections/schema.json), and a [validator](../scripts/validate_rules.py) every rule has to pass.
- Wrote the first Sigma rule: [encoded PowerShell](../detections/sigma/powershell_encoded_command.yml) (MITRE T1059.001).
- Built the [GitHub Actions pipeline](../.github/workflows/detections-ci.yml): lint → schema check → compile Sigma to Splunk SPL on every push.
- **Result:** green CI run. The detection side was built before any VMs existed, so the lab plugs into a pipeline that already works.

---

## Phase 1 — Lab build + log flow

**Goal:** a real logon event from `WM-WS01` shows up in Splunk.

### Step 1 — Lab-as-code VM build (2026-10-07)

**What:** wrote [`New-WengerLab.ps1`](../scripts/lab/New-WengerLab.ps1), which creates every VM from code, and [`Set-LabInternet.ps1`](../scripts/lab/Set-LabInternet.ps1), the air-gap switch. Ran it: `WM-SIEM` (Ubuntu Server, 4 GB, 80 GB disk) and `WM-WS01` (Windows 10, 3 GB, 50 GB disk) got created. `WM-DC01` was skipped automatically because the Server 2022 ISO wasn't downloaded yet. Re-running the script later builds just that one.

**Why:**
- **Reproducible.** Anyone (or future me) can rebuild the identical lab from one script.
- **Isolated by design.** Each VM gets one NIC on the internal `WengerLAN` network and one NAT NIC that only exists for downloads. That NIC gets unplugged before attacks.
- **Locked-down management.** Splunk Web and SSH are forwarded to `127.0.0.1` only, so nothing on my home network can reach them.
- **Disk placement.** VMs live on `D:\VMs\WengerMotors`. `C:` only had 16 GB free, and a full host disk mid-install can corrupt a VM.

**Design doc:** [`architecture/network-design.md`](../architecture/network-design.md)

### Troubleshooting — VMs crawling because Hyper-V owned the CPU (2026-10-07)

**Symptom:** the Ubuntu installer on `WM-SIEM` hung at "Loading essential drivers" for 3+ minutes, then dumped kernel call traces (CPU-stall warnings).

**Diagnosis:** read the VM's `VBox.log`:
```
HM: HMR3Init: Attempting fall back to NEM: AMD-V is not available
```
Windows' **Virtual Machine Platform** feature had the Windows hypervisor running, which takes exclusive control of the CPU's virtualization extensions (AMD-V). VirtualBox was forced into its slow fallback mode (NEM, running through the Hyper-V API). `Win32_ComputerSystem.HypervisorPresent` was `True` and virtualization-based security was running.

**Fix:** turned off Virtual Machine Platform, ran `bcdedit /set hypervisorlaunchtype off`, rebooted.

**Verified:**
```
HM: HMR3Init: AMD-V w/ nested paging
HM: Using AMD-V implementation 2.0
```
`HypervisorPresent` = `False`. VMs now get full hardware virtualization.

**Tradeoff, noted on purpose:** this disables Windows' virtualization-based security layer on the host (and WSL2/Docker/Sandbox, which I don't use). Reversible with `bcdedit /set hypervisorlaunchtype auto`. Acceptable for a dedicated lab host.

### Step 2 — Ubuntu Server on WM-SIEM (2026-10-07)

**What:** installed Ubuntu Server 26.04 on `WM-SIEM`.
- `enp0s3` (lab, WengerLAN): **static `10.10.10.30/24`**, no gateway, no DNS. "Autoconfiguration failed" in the installer was expected, because WengerLAN has no DHCP server on purpose.
- `enp0s8` (NAT): DHCP `10.0.3.15`, build-time internet only.
- Whole disk, no LVM (the Ubuntu installer's LVM default only uses about half the disk, and Splunk indexes need the room).
- OpenSSH installed. Managed over SSH from the host (`ssh -p 2222 zachw@127.0.0.1`) instead of the VirtualBox console.
- Checked the server's ED25519 host-key fingerprint on first SSH connect against the one printed on the VM console at first boot.
- `apt full-upgrade`, time zone set to `America/Los_Angeles`, ISO ejected, VM snapshot `siem-base`.

**Why static IP:** every forwarder in the lab sends logs to `10.10.10.30:9997`. If that address could change, log collection would silently break.

**Why the time zone matters:** Splunk lines events up by timestamp. A wrong clock or zone means a wrong attack timeline.

![SIEM network config](../evidence/screenshots/P1-02-siem-network.png)
![IP check over SSH](../evidence/screenshots/P1-02-siem-ip-check.png)

**Snag — PC slept mid-snapshot:** the first snapshot was taken live (VM running), and the host PC went to sleep partway through. `VBox.log` showed `Pausing VM execution, reason 'HostSuspend'`, then `SSM: Giving up: Too many passes!`. That left the VM wedged: VirtualBox's manager reported "Running" while the VM engine was actually suspended, so pause, resume, and snapshot all failed with `VERR_VM_INVALID_VM_STATE`. Fixed by forcing the VM off, booting it to confirm it was healthy (SSH back in 15 s), shutting it down cleanly, and taking the snapshot **while powered off**. Lesson: snapshot lab VMs powered off, and don't let the host sleep while the lab is running.
