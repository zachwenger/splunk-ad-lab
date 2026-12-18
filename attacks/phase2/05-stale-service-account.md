# Attack 5: Stale Service Account Used Interactively — T1078

**Who:** DarkAxle, using credentials they found rather than credentials they guessed or stole live
(that's attacks 1 and 2). `svc-backup` is a service account that exists only to run scheduled backup
jobs under the hood — the kind of account that ends up in an old script, a shared drive, a config
file, or a breach dump years after anyone thinks about it. The attacker doesn't need to crack
anything; the password already works.

**The attack:** log on with `svc-backup`'s credentials from WS01 — not through whatever scheduled
task normally uses them, just a plain interactive logon.

```powershell
whoami   # run as WENGERMOTORS\svc-backup, interactively, from a regular workstation
```

## This one started as a different attack

The original plan was simpler: disable an account (`t.brooks`, simulating an offboarded employee)
and attempt a logon with it, expecting a 4625 with the "account disabled" sub-status. Running that
from the domain controller itself produced the right-looking Windows error ("this account is
currently disabled") but **no Security event at all** — the DC apparently resolves the account's
disabled state locally before any authentication packet is even sent, so nothing hits the audit log.
Running the identical attempt from WS01 instead of the DC *still* produced no event for that account,
for reasons that weren't fully pinned down in the time available — worth revisiting, but not worth
blocking this detection on.

**Pivoted to a stronger, more realistic version of T1078 instead:** rather than a disabled account
failing to log on (which barely generates a usable signal, apparently), a *valid, enabled* service
account succeeding at a kind of logon it should never produce. The credentials aren't the anomaly —
the context of use is. That's arguably closer to how real T1078 abuse actually looks: the account
isn't broken, it's just being used wrong.

## Result

4624 (successful logon) fired immediately, `Account_Name=svc-backup`, `Logon_Type=2` (interactive),
from `WM-WS01`. No field-extraction work needed — same as detections 1, 2, and 4, this is a plain
Windows Security event.

## Why this attack fifth

Closes out the set with the other classic persistence/initial-access angle: detection 4 was a brand
new, obviously-wrong privilege grant; this one is an old, legitimate account being used somewhere it
never should be. Between the five detections, the lab now covers credential guessing (1, 2),
post-compromise execution (3), and both flavors of persistence via identity (4, 5) — a complete,
if small, identity-centric detection story.
