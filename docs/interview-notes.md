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
