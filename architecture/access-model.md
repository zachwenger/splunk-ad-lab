# Access model

Every account in this lab, human or machine, gets only what it needs. This doc is the permission map: who exists, what each one can touch, and why. It grows with every phase.

The same rule applies to the AI agent planned for a later phase. That agent is just another non-human identity, so it follows the exact same pattern as the service accounts below.

## The pattern

1. **One identity per job.** Nothing shares an account. If something gets abused, the logs point at one identity.
2. **Least privilege.** Read-only unless writing is the whole point of the account.
3. **No interactive logins for machine accounts.** A service account that logs in at a keyboard is an alert, not a normal event.
4. **No secrets in code, prompts, or the repo.** Credentials live in the system that uses them, never in Git.
5. **Every action is logged to Splunk under that identity.**

## Accounts

| Identity | Type | Lives on | Can do | Can't do | Status |
|---|---|---|---|---|---|
| `zachw` | Human admin (OS) | WM-SIEM | sudo for maintenance, over SSH (localhost-forwarded only) | Reach the box from anywhere but the host PC | Built (Step 2) |
| `splunk` | Service (OS) | WM-SIEM | Run the Splunk daemon, own `/opt/splunk` | Log in (password locked, shell `/usr/sbin/nologin`), use sudo, touch anything outside Splunk | Built (Step 3) |
| Splunk `Administrator` | Human admin (app) | Splunk Web | Configure Splunk | Be reached from off the host (Splunk Web only through the localhost forward) | Built (Step 3) |
| Lab automation key (`wm_lab_ed25519`) | SSH key (ed25519) | Host PC only → WM-SIEM as `zachw` | Script build and config steps over SSH; host key verified against `known_hosts` before connecting | Leave the host PC (it's never copied into the repo or the VMs) | Built (Step 3) |
| Universal Forwarder | Service, virtual account `NT SERVICE\SplunkForwarder` | WS01 (DC01 next) | Read local event logs (member of **Event Log Readers**, read-only), send to `10.10.10.30:9997`. Its local admin has a random password nobody holds | Run as SYSTEM, query Splunk, or change anything in it | Built on WS01 (Step 6b) |
| `svc-backup`, `svc-deploy` | Service (AD) | wengermotors.local, `OU=ServiceAccounts` | Their one job | Interactive logon (to be denied by GPO, pending) | Accounts built (Step 5a), GPO pending |
| `svc-ai-agent` (planned) | Service, non-human AI agent | Splunk role + its own host account | Run **read-only** searches on an allowed list of indexes, through its own Splunk role and token | Write, delete, change config, read indexes outside its list, see any other secrets | Later phase, after Phase 2 |

## Indexes

Data is split by source, so access can be split the same way. A role can be given some indexes and denied others.

| Index | Holds | Who reads it |
|---|---|---|
| `wineventlog` | Windows Security / System logs from DC01 + WS01 | Analysts |
| `sysmon` | Sysmon endpoint telemetry | Analysts |
| `ai_agent` *(reserved)* | Every tool call the AI agent makes: prompt, tool, arguments, result, identity | Analysts. **Never the agent itself** (it shouldn't be able to read or tamper with its own audit trail) |

## Why this matters past this lab

The cloud version of this same idea is IAM: one role per workload, scoped policies, no long-lived keys in code, everything logged to CloudTrail. AI agent security is the newest version of it. An agent is a non-human identity that can take actions, so the core controls are the same: give it a narrow identity, scope its tools, keep secrets out of its context, and log every tool call where it can't erase them.
