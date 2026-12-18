# Interview notes

One card per thing I built. Each card is how I'd explain it to an interviewer in about 30 seconds, plus the follow-up questions I should expect.

---

## Detection-as-code (Phase 0)

**Say it:** "My detections are Sigma rules stored in Git. Every push triggers a GitHub Actions pipeline that lints each rule, checks it has required fields like a MITRE ATT&CK tag, and compiles it into Splunk's query language. If someone commits a broken rule, the build fails, the same way broken code fails a build."

**Why it matters:** detection teams treat rules like software. They get version history, review, and automated testing, instead of someone hand-editing searches in the SIEM and hoping nothing breaks.

**Expect:**
- *Why Sigma instead of writing SPL directly?* Sigma is vendor-neutral. The same rule compiles to Splunk, Sentinel, or Elastic, so the detection logic outlives whatever SIEM a company uses.
- *What does the pipeline catch?* Bad YAML, invalid Sigma, missing fields like the MITRE tag, and rules that fail to convert.

---

## Lab-as-code + isolated network (Phase 1, Step 1)

**Say it:** "I didn't click through VirtualBox. I wrote a PowerShell script that builds every VM with the same specs and networking, so the lab is reproducible. The VMs sit on an isolated internal network. Each one has a second NAT adapter only for downloading installers, and I unplug it with a second script before running attacks, so the lab is air-gapped while live attack tools are running."

**Why it matters:** it shows I think about containment before I run anything dangerous, which is the same instinct a SOC needs.

**Expect:**
- *Why not bridged networking?* Bridged puts the VMs on my real home network. I'm running attack tools, so they need to be walled off.
- *How do you reach Splunk then?* A NAT port forward bound to `127.0.0.1`, so only my own PC can reach it, never another device on my Wi-Fi.
- *Why 10.10.10.0/24 with no gateway?* There's nothing to route to. The lab only needs to talk to itself.

**Cloud / AI link:** this is the on-prem version of a private VPC subnet with tight security groups and no public IPs. It's the same isolation an AI agent's runtime needs, so if it gets tricked into doing something bad, it can't reach anything it shouldn't.

---

## Troubleshooting: VMs crawling (Phase 1)

**Say it:** "My first VM install hung. Instead of guessing, I read the VirtualBox log. It said AMD-V wasn't available and it was falling back to a slow mode. Windows' Virtual Machine Platform had the hypervisor running, which grabs the CPU's virtualization extensions for itself. I turned that off, confirmed in the log that VirtualBox was using AMD-V with nested paging, and the VMs ran at full speed."

**Why it matters:** it's the troubleshooting loop a SOC uses every day. Symptom → read the logs → find the root cause → fix → verify.

**Expect:**
- *What's the tradeoff?* Turning off the Windows hypervisor also turns off virtualization-based security on the host. Fine for a lab machine. On a work laptop I'd keep it on and use Hyper-V for VMs instead.
- *What's nested paging?* The CPU translates the VM's memory addresses in hardware instead of software. That's a big part of why it's fast.

---

## The SIEM server (Phase 1, Step 2)

**Say it:** "Splunk runs on an Ubuntu Server VM with a static IP on the isolated lab network, the same way a SIEM usually sits on a Linux box in a real SOC. I manage it over SSH, not a console. The first time I connected, I checked the host-key fingerprint against the one the server printed at boot."

**Expect:**
- *Why a static IP?* Every log forwarder points at it. If it changed, logs would stop flowing and nobody would notice until an investigation came up empty.
- *Why check the SSH fingerprint?* That's how you know you're talking to the real server and not a man-in-the-middle. Blindly typing "yes" defeats the point.
- *Why does time matter for a SIEM?* Correlation and timelines depend on timestamps. Bad time sync is a classic reason investigations go wrong.

**Cloud / AI link:** in AWS this is a private instance you reach through a bastion or SSM instead of an open SSH port. Verifying identity before trusting a connection is the same idea behind locking down what an AI agent is allowed to connect to.

---

## Access model (designed before Splunk went in)

**Say it:** "Before installing Splunk I wrote down every identity in the lab, human and machine, and what each one is allowed to do. One identity per job, least privilege, no interactive logins for service accounts, no secrets in the repo, and everything logged under its own name. I also split data into separate indexes so access can be split the same way."

**Expect:**
- *Why plan accounts before building?* Retrofitting permissions is how over-privileged accounts happen. Deciding up front keeps it tight.
- *Why separate indexes?* Retention, performance, and access control. A role can read `sysmon` without reading everything.

**Cloud / AI link:** this is IAM thinking. The planned AI agent gets its own read-only identity scoped to specific indexes, and its tool calls land in an index it can't read or change. An agent is just a non-human identity that can take actions, so it gets the same treatment as any service account. Doc: [`architecture/access-model.md`](../architecture/access-model.md)

---

## Splunk install (Phase 1, Step 3)

**Say it:** "I installed Splunk Enterprise on Linux and ran it as a dedicated service account, not root. I locked that account so it can't log in, and set Splunk up as a systemd service. Instead of clicking through settings, I put the indexes and the receiving port in a small Splunk app in Git, so the SIEM config is version-controlled like the detections."

**Expect:**
- *Why not run Splunk as root?* A SIEM takes in data from everywhere. If a bug gets exploited, running as an unprivileged account limits the damage.
- *What's port 9997?* The standard port Universal Forwarders use to send logs to Splunk.
- *Why put config in an app?* Splunk apps are the normal way to package config. It's repeatable, reviewable, and survives a rebuild.
- *What's an index?* A separate storage bucket. You split by source so you can set retention and permissions per source.

**Cloud / AI link:** running a workload under its own locked-down identity is the core of cloud IAM, like an EC2 instance role or a Lambda execution role. The AI agent later gets the same treatment: its own non-interactive identity and its own audit index it can't touch.

---

## The domain controller (Phase 1, Step 4)

**Say it:** "I built the domain controller from scripts instead of clicking through Server Manager. One script set the static IP and DNS, matching the network adapters by MAC address so there's no guessing. The second installed Active Directory and promoted the server into a new forest, wengermotors.local. Then I checked that the directory, DNS, Kerberos, and Netlogon services were all running."

**Expect:**
- *Why does a DC point DNS at itself?* Active Directory runs on DNS. Clients find the DC through DNS records the DC itself hosts.
- *What's Kerberos/KDC?* The ticket system Windows uses for logins. Attacks like Kerberoasting abuse it, which is why it's a detection target later.
- *Why is the DC the crown jewel?* It holds every account in the company. Whoever controls it controls the domain.

**Cloud / AI link:** AD is the on-prem identity provider. In the cloud the same role is Entra ID or AWS IAM Identity Center. Identity is the control plane for everything, including AI agents, which need their own identities issued and governed the same way.

---

## Joining the workstation (Phase 1, Step 6)

**Say it:** "I joined the workstation to the domain with a script that checks the Windows edition, sets a static IP with the DC as DNS, and verifies the DC answers DNS and LDAP before trying the join. The computer account lands directly in the Workstations OU, so the right policies apply from the first boot."

**Expect:**
- *Why check LDAP instead of ping?* A domain join talks to the DC over DNS and LDAP. Ping proves nothing about those, and servers often block it.
- *What's UAC remote restriction?* Windows strips admin rights from network-type logons by local accounts, so a stolen local admin password can't be used remotely at full power. Pass-the-hash attacks with local accounts are a big reason it exists.
- *Why put computers in an OU?* Group Policy targets OUs. Workstations and servers need different settings.

**Cloud / AI link:** this is joining a machine to a central identity system, like enrolling a device in Entra ID or Intune. Device identity is part of Zero Trust: you check *what* is connecting, not just *who*.

---

## Getting logs into Splunk (Phase 1, Steps 6b + 7)

**Say it:** "I installed Sysmon and the Splunk Universal Forwarder on the workstation. I checked the installers' digital signatures before running them, kept the forwarder on a low-privilege virtual service account, and deployed what it collects as a config app from Git. Sysmon logs didn't arrive at first. The forwarder's own log showed access denied on the Sysmon channel, so instead of running it as SYSTEM I gave it read-only log access through Event Log Readers. Then I logged in as a domain user and found that exact 4624 event in Splunk."

**Expect:**
- *What does Sysmon add?* Process creation with full command lines and hashes, network connections, file creation, registry changes. Way more detail than the default Windows logs.
- *What's event 4624? Logon types?* Successful logon. Type 2 = interactive, 3 = network (like a file share), 10 = Remote Desktop. Type changes are a big part of hunting lateral movement.
- *Why check signatures?* Supply chain. A tampered security agent is the worst thing you could install, because it runs with deep access everywhere.
- *How did you troubleshoot the missing data?* Checked the receiving side first (connections + index size), then the sending side's log, found error 5, read the channel ACL, and fixed it with the narrowest permission.

**Cloud / AI link:** this is the same "collect, ship, least privilege" pattern as the CloudWatch agent or a cloud SIEM connector, each running under a scoped role. For an AI agent it maps to logging every tool call to a place the agent can write to but can't read back or change.

## Card: coming back to a lab, and Splunk licensing
**Say it (30s):** "After a long gap I health-checked the domain controller before trusting anything else: NTDS, DNS, Kerberos and Netlogon services plus dcdiag. Then I confirmed the log pipeline end to end by searching for fresh events from the workstation. Splunk's trial had expired, which blocks search entirely, so I moved to the Free license group. Free meters daily ingest and drops alerting and authentication, so for Phase 2 I'm getting a Developer license."
**Expected questions:** What does a DC need running to work? What happens when a Splunk license expires? How do you know logs are really arriving, not just that the service is up?
**Cloud / AI link:** same habit as checking agent/service health and ingest lag in a cloud SIEM before trusting alerts.
**Quiz:** Why check the DC before the workstation?

## Card: logging a domain controller with least privilege
**Say it (30s):** "The DC is the highest-value box, so it needs Sysmon and Security logging. The forwarder defaulted to running as SYSTEM there, so I moved it to its own virtual service account and gave that account read-only access to just the event channels it ships, via the channel ACLs. A log shipper should be able to read logs, not own the domain controller."
**Expected questions:** Why not just add it to Event Log Readers? What could an attacker do if the forwarder ran as SYSTEM on a DC? How do you verify the permissions are enough?
**Cloud / AI link:** same idea as giving a cloud log agent an IAM role scoped to read-only on specific log groups; and one scoped identity per AI agent.
**Quiz:** Why can't a virtual service account go into a domain group?

## Card: audit policy as code
**Say it (30s):** "Windows doesn't log most security events by default, so I built the audit policy as a GPO from a script: logons, lockouts, account and group changes, Kerberos, and process creation with the command line, plus PowerShell script block logging. I verified it end to end by running a marker command on a workstation and finding the 4688 event with its command line in Splunk. When it first didn't apply I traced it to a missing GPO link using auditpol, not guessing."
**Expected questions:** Why advanced audit policy over basic? Why log command lines? What's 4104 and why does it beat looking for `-enc`? What does SCENoApplyLegacyAuditPolicy do?
**Cloud / AI link:** same as turning on CloudTrail data events and agent tool-call logging: you can only detect what you chose to record.
**Quiz:** Which event ID shows a new process, and what extra field did the GPO add to it?

## Card: password spray detection (T1110.003)
**Say it (30s):** "I ran a password spray from an isolated attacker VM against the domain controller using real usernames pulled from AD, one guessed password against all 11 accounts. It showed up in Splunk as 11 failed NTLM logons from one source in under 30 seconds. I wrote a Sigma rule for the event shape, then layered a distinct-account threshold on top in the actual Splunk search, since Sigma's old syntax for that kind of aggregation is deprecated now — that's a Sigma Correlation rule's job, or in my case, the SIEM-side stats wrapper."
**Expected questions:** Why is spray different from brute force? Why can't Sigma alone express 'many accounts in N minutes'? What would you actually do when this fires?
**Cloud / AI link:** same shape as detecting credential stuffing against a cloud IdP, or one API key trying many agent tool-scopes in a row.
**Quiz:** why does a password spray avoid tripping an account lockout policy that a brute force would hit?

## Card: brute force + lockout correlation (T1110.001)
**Say it (30s):** "I checked the domain's lockout policy before attacking anything and found it was off — so I turned it on as a real fix, then brute-forced one account until it locked. Correlating the lockout back to its cause took three real debugging passes: AD's lockout event has a multivalued field that holds both the caller and the victim account, a naive join picked the wrong matching event when the same account had two separate incidents, and Splunk's time modifiers don't do inline arithmetic. I fixed each by testing the actual output at every stage instead of trusting the syntax."
**Expected questions:** Why check policy before attacking? Why is `join` the wrong tool here but `map` isn't? What's the actual difference between this attack and the password spray?
**Cloud / AI link:** same pattern as correlating a cloud WAF block back to the request burst that triggered it, or an agent's rate-limit event back to the tool calls that caused it.
**Quiz:** if `join` grabbed the wrong event, what made it wrong, specifically?

## Card: when a config "works" in isolation but not for real
**Say it (30s):** "Sysmon's logs were sitting in Splunk as unparsed raw XML, so I wrote field extraction as config instead of installing a Splunkbase add-on. I tested the exact regex with `rex` first and it worked - but once deployed as real config, it still came back empty. I isolated it by testing the identical approach on a field I knew already worked, which also failed, which told me the bug wasn't in the regex at all. It turned out a custom Splunk app's config isn't globally visible by default - one line in its metadata fixed it."
**Expected questions:** Why didn't you just install the Sysmon add-on? What's the difference between config-time and search-time field extraction? How did you know to suspect scope instead of syntax?
**Cloud / AI link:** same debugging instinct as a Terraform module or IAM policy that validates clean but doesn't apply where you expect - check scope/visibility before touching the logic again.
**Quiz:** why did the Security log's fields work without any add-on, but Sysmon's didn't?

## Card: privilege escalation via group membership (T1098 / T1136.001)
**Say it (30s):** "I added a low-priv service/intern account straight into Domain Admins to simulate privilege escalation after a foothold. The detection is a single-event match on the group-membership-change event, not a threshold - there's no legitimate reason that specific account lands in that group outside a ticketed change, so one hit is the whole incident. I deliberately picked an account where that's obvious, so the logic doesn't need defending."
**Expected questions:** Why no threshold/aggregation on this one, unlike the password spray or brute force rules? What's the real-world false-positive case here? What AD event IDs matter for group membership changes (4728 global, 4732 local, 4756 universal)?
**Cloud / AI link:** same pattern as detecting an IAM policy attach/role grant in AWS/GCP outside of IaC - a single unplanned privilege grant is itself the alert, not a volume signal.
**Quiz:** why does this detection need the Phase 1 audit policy GPO specifically (which subcategory)?

## Card: when the planned attack doesn't produce a usable signal
**Say it (30s):** "I planned to detect a disabled account attempting to log on, but running the attack showed Windows resolves the disabled state locally before any authentication event gets logged - so there was nothing for Splunk to catch. Rather than force a weak detection around that edge case, I pivoted to a stronger version of the same MITRE technique: a valid, enabled service account being used interactively, which it should never be. The credentials aren't the anomaly, the context of use is."
**Expected questions:** Why didn't the disabled-account logon generate a 4625? What's the difference between a credential being compromised versus misused? What other accounts in a real environment would you baseline this way?
**Cloud / AI link:** same instinct as flagging an AWS IAM access key used from a context it's never used from (a CI key suddenly used interactively) instead of only watching for failed auth.
**Quiz:** why does a service account producing Logon_Type 2 matter even though the password is correct?
