# Wenger Motors SOC Lab

![detections-ci](https://github.com/zachwenger/splunk-ad-lab/actions/workflows/detections-ci.yml/badge.svg)

A Windows Active Directory environment I built to attack, watch in Splunk, and write detections for — run as **detection-as-code**. Every detection is a version-controlled Sigma rule that a CI pipeline lints, validates, and compiles to Splunk SPL automatically. Everything runs locally in VirtualBox. No cloud, no cost.

> **Status: Phase 1 and Phase 2 both done — all 5 detections shipped with full evidence.** The lab is built from scripts: a domain controller, a domain-joined workstation, an isolated Kali attack box, and Splunk on Ubuntu. I ran a password spray, a brute force, an encoded PowerShell execution, a privilege escalation, and a stale-account abuse, caught all five in Splunk, and wrote Sigma rules and real alerts for each. Follow along in the [build log](docs/build-log.md).

---

## The scenario

**Wenger Motors** is a fictional connected-car company in San Diego. Its crown jewel is autonomous-driving firmware. A fictional nation-state crew called **DarkAxle** wants it. I play the blue team: I run DarkAxle's playbook against the lab, catch each move in Splunk, and ship a detection for it. The whole repo reads like one defended intrusion, not a pile of unrelated labs.

## What makes this different

Most AD + Splunk home labs stop at "I installed the tools and ran a brute force." This one is built like a junior detection engineer actually did the job:

1. **Detection-as-code** — Sigma rules are the source of truth. A [CI pipeline](.github/workflows/detections-ci.yml) lints every rule, checks it against a [required-fields schema](detections/schema.json), and compiles it to Splunk SPL on every push. A broken rule turns the build red.
2. **Evidence for every detection** — each one ships the full chain: the attack run → the raw log → the rule → the alert screenshot → the analyst disposition. No claims without proof.
3. **Reproducible attacks** — each one scripted and tied to a MITRE ATT&CK technique ID, in [attacks/phase2](attacks/phase2).
4. **Coverage map** — a [MITRE ATT&CK Navigator layer](coverage/navigator-layer.json) showing exactly what's detected and what isn't.
5. **Identity-first / Zero Trust** — detections lead with credential and identity attacks, mapped to NIST 800-207, with NIST 800-61 incident-response playbooks. *(Phase 2+)*
6. **Reads like incident reports**, not a tutorial.

## What I've built so far (Phase 1)

- **Domain controller** (`WM-DC01`, Server 2022) running a `wengermotors.local` domain with OUs by department, 12 employee accounts, groups, and a couple of service accounts. All made by script, so I can rebuild it.
- **Workstation** (`WM-WS01`, Windows 10 Pro) joined to that domain. When a domain user logs in on it, the event lands in Splunk. That was my Phase 1 goal.
- **Splunk** on a headless Ubuntu VM. It runs as its own `splunk` user, not root. Indexes and the receiving port are config files in this repo, not clicks in the UI.
- **Sysmon + Splunk forwarder** on both Windows boxes. The forwarder runs as a low-privilege service account, not SYSTEM. On the domain controller I had to fix that by hand, because the installer defaults to SYSTEM there.
- **Audit policy as a GPO**, written as a script ([`04-New-WengerAuditPolicy.ps1`](scripts/lab/dc01/04-New-WengerAuditPolicy.ps1)). It turns on logon, lockout, account and group changes, Kerberos and process creation with the command line, plus PowerShell script block logging. Windows doesn't log most of that by default. I checked it worked by running a harmless marker command on the workstation and finding it in Splunk as a 4688 event with its full command line.

Things that broke along the way are in the [build log](docs/build-log.md): VirtualBox falling back to a slow mode because Hyper-V grabbed the CPU feature, the forwarder being blocked from reading Sysmon logs, my audit GPO building fine but never getting linked, and Splunk's 60 day trial running out while I was away. I left them in on purpose.

**Honest limits right now:** Splunk is still on its Free license (developer license requested, pending approval), so these run as scheduled saved searches that I check manually rather than real emailed/paged alerts — the config for real alerting is already in place and will start firing the moment the license lands.

## Phase 2 — attacks + detections (5 of 5 shipped)

| # | Detection | MITRE | Status |
|---|---|---|---|
| 1 | [Password spray against AD](evidence/password_spray_smb/disposition.md) | T1110.003 | ✅ shipped, full evidence |
| 2 | [Brute force against one account, ends in lockout](evidence/brute_force_lockout/disposition.md) | T1110.001 | ✅ shipped, full evidence |
| 3 | [Encoded PowerShell execution](evidence/powershell_encoded_command/disposition.md) | T1059.001 | ✅ shipped, full evidence |
| 4 | [New privileged group member](evidence/new_privileged_group_member/disposition.md) | T1098 / T1136.001 | ✅ shipped, full evidence |
| 5 | [Stale service account, interactive logon](evidence/stale_service_account_interactive_logon/disposition.md) | T1078 | ✅ shipped, full evidence |

Detection #1, start to finish: I pulled the real Wenger Motors usernames out of AD, ran a password
spray from an isolated Kali box against the domain controller with [NetExec](attacks/phase2/01-password-spray.md),
watched all 11 attempts land in Splunk as failed NTLM logons from one source, wrote the matching
[Sigma rule](detections/sigma/password_spray_smb.yml), turned it into a real Splunk alert
([SPL](detections/splunk/password_spray_smb.spl)), and wrote up the [disposition](evidence/password_spray_smb/disposition.md) like
I'd hand it to a SOC lead — including a data quirk I found and didn't hide.

Detection #2 is the mirror image: one account, many passwords, instead of one password, many
accounts. Checking the domain's password policy before running anything turned up a real finding —
account lockout was off entirely (threshold 0), which I fixed as part of the attack, not just the
lab. The correlation search (tying a lockout back to the burst that caused it) took three real fixes
to get right: a multivalued AD field, a `join` grabbing the wrong matching row, and Splunk's time
modifiers not evaluating arithmetic inline. All three are written up in the [disposition](evidence/brute_force_lockout/disposition.md)
instead of hidden.

Detection #3 looked like the easy one — the Sigma rule already existed from Phase 0. Running the
attack showed otherwise: Sysmon's logs were landing in Splunk as completely unparsed raw XML, a real
gap from skipping the Sysmon add-on in Phase 1. Fixed it with my own field extraction as config
instead of installing the add-on, then hit a second, sneakier bug — the fix tested fine in isolation
but didn't apply for real, because the app wasn't marked globally visible. Both bugs, and how I found
each one, are in the [disposition](evidence/powershell_encoded_command/disposition.md).

Detection #4 is the cleanest one in the set: I added a Summer Intern account straight to Domain
Admins. There's no gray area here the way there can be with a lockout threshold — no account needs
to land in Domain Admins outside of a planned, ticketed change, so a single hit is the whole incident.
No infrastructure bugs this time either, since this is a plain Windows Security event, not Sysmon —
a useful contrast to point at when explaining that detection 3's XML parsing gap was specific to
Sysmon, not a problem with the lab's logging as a whole. Full writeup in the
[disposition](evidence/new_privileged_group_member/disposition.md).

Detection #5 didn't go as planned, and the pivot is the most interesting part. The original idea was
a disabled account attempting to log on — classic offboarded-employee reuse. Running that attack
surfaced something real: a disabled-account logon attempt, checked from the domain controller itself,
produces the right Windows error client-side but **no Security log event at all**, and re-running it
from a separate host still didn't produce one in the time I had to dig into why. Rather than force a
weak detection around an edge case I couldn't fully explain yet, I pivoted to a stronger, arguably
more realistic version of the same technique (T1078): `svc-backup`, a legitimate, enabled service
account, producing an interactive logon it should never produce. The credentials aren't the problem —
the context is. Full story, pivot included, in the [disposition](evidence/stale_service_account_interactive_logon/disposition.md).

**All 5 Phase 2 detections are done.** Next: this repo goes public.

## How the pipeline works

```
detections/sigma/*.yml   ──►   sigma check (lint)
   (source of truth)      ──►   validate_rules.py (required fields + MITRE tag)
                          ──►   sigma convert -t splunk -p sysmon
                          ──►   detections/splunk/*.spl   (ready to paste into Splunk)
```

Run it yourself:
```bash
pip install -r requirements.txt
sigma plugin install splunk && sigma plugin install sysmon
python scripts/validate_rules.py
sigma convert -t splunk -p sysmon detections/sigma/powershell_encoded_command.yml
```

## Lab architecture (runs on 16 GB RAM)

| VM | OS | Role |
|---|---|---|
| `WM-DC01` | Windows Server 2022 | Domain Controller, AD DS, DNS |
| `WM-WS01` | Windows 10/11 | Domain-joined workstation (victim) |
| `WM-SIEM` | Ubuntu Server | Splunk Enterprise |
| `WM-KALI` | Kali Linux | Attacker, static IP on `WengerLAN`. Powered on only when running a network-based attack (saves RAM the rest of the time) |

Isolated internal network (`WengerLAN`, 10.10.10.0/24), static IPs, nothing exposed to the internet. Every VM is created by a script ([`New-WengerLab.ps1`](scripts/lab/New-WengerLab.ps1)), not by hand, and an air-gap switch ([`Set-LabInternet.ps1`](scripts/lab/Set-LabInternet.ps1)) cuts all internet access before attacks run. Full design: [`architecture/network-design.md`](architecture/network-design.md).

## Repo map

```
detections/sigma/     Sigma rules — the source of truth
detections/splunk/    compiled SPL (generated from Sigma)
detections/schema.json  required fields every rule must have
configs/              Splunk config as code (wm_siem_base app: indexes + receiving)
scripts/              detection-as-code tooling + lab/ (VM build + air-gap switch)
evidence/             the 5-part proof chain per detection (Phase 2)
attacks/              what DarkAxle ran, MITRE-mapped (Phase 2)
incident-response/    NIST 800-61 playbooks (Phase 2+)
coverage/             MITRE ATT&CK Navigator layer
architecture/         lab topology, access model (who can do what), identity model
docs/                 build log + interview notes
writeups/             the readable incident-report posts (Phase 4)
```

## Where it's headed

After the first detections ship, this lab adds a small **AI agent with tools** (for example, read-only Splunk searches). It gets the same treatment as any service account: its own least-privilege identity, scoped tool permissions, no secrets in its prompts, and every tool call logged to Splunk. Then I attack it with prompt injection and tool misuse, and write detections mapped to MITRE ATLAS and the OWASP LLM / agentic Top 10. The permission design for it is already in [`architecture/access-model.md`](architecture/access-model.md).

## Toolchain

Sigma + `sigma-cli`/pySigma · Splunk Enterprise · Sysmon · Atomic Red Team · MITRE ATT&CK (+ Navigator) · NIST 800-61 / 800-207 · GitHub Actions · VirtualBox

---

*Built by [Zach Wenger](https://github.com/zachwenger) — SOC / detection-engineering portfolio. CompTIA Security+ (SY0-701).*

*How this was built: I designed the lab, ran every attack, read every log, and made the calls on what each detection should catch and why. I used Claude as a hands-on pair — running commands in the lab, writing first drafts of Sigma rules and configs that I reviewed and corrected, and catching real bugs (the Sysmon field-extraction gap, the lockout correlation search, the CI pipeline fix) that I then understood well enough to explain here myself. Every disposition and build-log entry reflects what actually happened and what I actually learned, not a polished retelling.*
