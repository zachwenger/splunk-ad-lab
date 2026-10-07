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
