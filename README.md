# Wenger Motors SOC Lab

![detections-ci](https://github.com/zachwenger/splunk-ad-lab-priv/actions/workflows/detections-ci.yml/badge.svg)

A Windows Active Directory environment I built to attack, watch in Splunk, and write detections for — run as **detection-as-code**. Every detection is a version-controlled Sigma rule that a CI pipeline lints, validates, and compiles to Splunk SPL automatically. Everything runs locally in VirtualBox. No cloud, no cost.

> **Status: Phase 1 log pipeline working.** Domain controller, workstation, and Splunk are built from scripts, and a real domain login on the workstation shows up in Splunk with Sysmon telemetry alongside it. Phase 0's detection-as-code pipeline is green. Wrapping up the DC's telemetry and audit policy next. Follow along in the [build log](docs/build-log.md).

---

## The scenario

**Wenger Motors** is a fictional connected-car company in San Diego. Its crown jewel is autonomous-driving firmware. A fictional nation-state crew called **DarkAxle** wants it. I play the blue team: I run DarkAxle's playbook against the lab, catch each move in Splunk, and ship a detection for it. The whole repo reads like one defended intrusion, not a pile of unrelated labs.

## What makes this different

Most AD + Splunk home labs stop at "I installed the tools and ran a brute force." This one is built like a junior detection engineer actually did the job:

1. **Detection-as-code** — Sigma rules are the source of truth. A [CI pipeline](.github/workflows/detections-ci.yml) lints every rule, checks it against a [required-fields schema](detections/schema.json), and compiles it to Splunk SPL on every push. A broken rule turns the build red.
2. **Evidence for every detection** — each one ships the full chain: the attack run → the raw log → the rule → the alert screenshot → the analyst disposition. No claims without proof. *(lands Phase 2)*
3. **Reproducible attacks** — Atomic Red Team, each tied to a MITRE ATT&CK technique ID. *(Phase 2)*
4. **Coverage map** — a [MITRE ATT&CK Navigator layer](coverage/navigator-layer.json) showing exactly what's detected and what isn't.
5. **Identity-first / Zero Trust** — detections lead with credential and identity attacks, mapped to NIST 800-207, with NIST 800-61 incident-response playbooks. *(Phase 2+)*
6. **Reads like incident reports**, not a tutorial.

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
| `WM-KALI` | Kali Linux | Attacker (only on during network attacks) |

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
