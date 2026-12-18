# Attack 4: New Privileged Group Member — T1098 / T1136.001

**Who:** DarkAxle, now well past the initial foothold and past running commands as a regular user
(attack 3). This is the escalation move: use whatever access was gained to grant a controlled
account real, standing power, so the attacker doesn't need to keep re-exploiting anything to stay in
charge.

**What:** `intern.summer` — a Summer Intern account, about as low-privilege and unremarkable as an
account gets — added straight to **Domain Admins**.

```powershell
Add-ADGroupMember -Identity "Domain Admins" -Members "intern.summer"
```

Run from DC01 as `Administrator` to keep the lab simple, but the detection doesn't care who ran it —
it fires on the group-membership change itself, not on who was logged in when it happened.

## Why this one is obviously wrong

A summer intern does not need Domain Admins. There is no job function on a help desk or junior
sysadmin tier that requires it. This is the whole point of this detection: unlike a password spray
(noisy but could, in theory, be fat-fingering) or a brute force (same), **there is no legitimate
reason for this specific account to end up in this specific group outside of a planned, ticketed
change.** Any hit on this rule deserves a look even before correlating it with anything else.

## Result

4728 (security-enabled global group member added) logged immediately, `Group_Name=Domain Admins`,
`Member_Name=CN=Summer Intern,OU=IT,...`, `Account_Name=Administrator` (who actually ran the change).
Picked up cleanly — this one didn't need any of the Sysmon-field-extraction work from attack 3, since
Security-log events get Splunk's native field extraction for free, the same thing that made attacks 1
and 2 straightforward.

## Why this attack fourth

Moves the story from "getting access" (1, 2) and "acting on access" (3) to "keeping access on your
own terms" — privilege escalation and persistence. One detection left (stale/disabled account logon)
rounds out the picture with the other classic persistence angle: an old, forgotten account instead of
a new, obviously-wrong one.
