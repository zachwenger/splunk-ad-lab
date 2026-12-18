# Disposition — New Privileged Group Member (T1098 / T1136.001)

**Detection:** `WM-Detect-NewPrivilegedGroupMember` ([Sigma](../../detections/sigma/new_privileged_group_member.yml) / [SPL](../../detections/splunk/new_privileged_group_member.spl))
**Attack:** [attacks/phase2/04-new-privileged-group-member.md](../../attacks/phase2/04-new-privileged-group-member.md)
**Fired:** 2026-12-17, 17:32 PST — [screenshot](alert-fired.jpg)

## What happened

A 4728 event ("A member was added to a security-enabled global group") shows `intern.summer` added
to **Domain Admins**. The event's `Account_Name` field (the actor who made the change) shows
`Administrator` — in this lab that's expected since I ran it from the DC as the local admin, but in a
real incident this is exactly the field that tells you *whose* credentials or session actually made
the change, which may itself be the compromised account.

## What I'd do as an analyst

1. **Treat this as a page-worthy event, not a queue item.** There's no "probably fine" version of a
   summer intern landing in Domain Admins. Unlike the password spray or brute-force detections, this
   one doesn't need a threshold or a burst of activity to matter — one event is the whole incident.
2. **Check the actor, not just the target.** `Account_Name=Administrator` here means the Administrator
   account (or whoever authenticated as it) made the change. If that's not a name on a change ticket
   for this exact action, the Administrator account itself needs to be treated as compromised, not
   just `intern.summer`.
3. **Immediate containment:** pull `intern.summer` back out of Domain Admins, then separately
   investigate how whatever ran this got the rights to do it in the first place — reversing the
   membership change doesn't answer that question.
4. **Compare against the audit policy work from Phase 1.** This event type (Security Group Management)
   is part of Advanced Audit Policy's "Account Management" subcategory — the same subcategory the
   GPO from Phase 1 explicitly turns on. Worth remembering in an interview: this detection only works
   because that earlier, less flashy GPO work was done correctly.

## Notes on building this one

This was the first detection in Phase 2 that didn't fight me. The Security log's fields
(`Group_Name`, `Member_Name`, `Account_Name`) extracted natively, exactly like detections 1 and 2 -
no field-extraction work needed, because this isn't a Sysmon event. That's a useful contrast to point
to in an interview: the Sysmon gap from detection 3 was specific to Sysmon's XML rendering, not a
general problem with the lab's logging pipeline.

## Verdict

**True positive (simulated).** Clean first-try detection once the attack ran — correctly flags a
genuinely anomalous privilege change with no ambiguity about whether it's worth investigating.
