# Wenger Motors SOC Lab

A small Windows domain I built to attack, watch in Splunk, and write detection rules for. Everything runs locally in VirtualBox, no cloud, no cost.

**Status: work in progress.** Phase 1 is the build + first 5 detection rules. This README gets filled in as each piece ships.

---

## The story

Wenger Motors is a made-up connected-car company in San Diego. A made-up threat actor called DarkAxle wants its firmware. I play the blue team. Every attack I run and every rule I write ties back to that one scenario, so the whole repo reads like one incident instead of a pile of random labs.

## Phase 1 plan

| Piece | What | Status |
|---|---|---|
| Domain Controller | Windows Server 2022 (eval), Active Directory, Wenger Motors users | not started |
| Client | Windows machine joined to the domain, Sysmon installed | not started |
| SIEM | Splunk, fed by the Universal Forwarder | not started |
| Attacker | Kali, only powered on for the attack runs | not started |
| Detections | 5 Sigma rules + the Splunk SPL version of each, mapped to MITRE ATT&CK | not started |
| Writeup | What I attacked, what showed up in the logs, what I wrote to catch it | not started |

## Repo layout

```
architecture/        lab network + identity model
detections/sigma/    vendor-neutral rules
detections/splunk/   the same rules as SPL searches
attacks/             what I ran, and the evidence it left behind
incident-response/   NIST 800-61 style playbooks
writeups/            the readable stuff
```

## Lab specs

- Host: 16 GB RAM, VirtualBox
- Everything on an isolated host-only / internal network, nothing exposed to the internet
- Kali stays off until an attack run (RAM is tight)

## Later phases

Identity-focused attacks (Kerberoasting, password spray, MFA fatigue), more rules (target 20+), and IR playbooks. Not touching these until Phase 1 is done.
