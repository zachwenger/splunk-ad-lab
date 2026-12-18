# Disposition — Brute Force Against AD, Ending in Lockout (T1110.001)

**Detection:** `WM-Detect-BruteForceLockout` ([Sigma](../../detections/sigma/brute_force_lockout.yml) / [SPL](../../detections/splunk/brute_force_lockout.spl))
**Attack:** [attacks/phase2/02-brute-force-lockout.md](../../attacks/phase2/02-brute-force-lockout.md)
**Fired:** 2026-12-17, 15:16 PST — [screenshot](alert-fired.jpg)

## What happened

`contractor.acme` on WM-DC01 locked out (EventCode 4740) at 15:16:49. Correlating that lockout back
against the preceding 30 minutes (the account's lockout observation window) turns up 8 failed NTLM
network logons (4625, Logon Type 3) against that same account, all from **10.10.10.66** — 1 from an
earlier password-spray run, 7 from this attack. Either way: one source, one account, repeated bad
passwords, ending in lockout. That's the brute-force shape, the mirror of detection 1's spray shape.

## What I'd do as an analyst

1. **Contain:** same unauthorized source as detection 1 (10.10.10.66), already flagged. If this were
   a second, unrelated source, I'd treat it as a second actor and widen the response.
2. **Don't rush to unlock:** the account is already locked, which did its job — there's no urgency to
   restore access before confirming nothing got through. Check whether any of the 8 attempts actually
   succeeded (none did here) before touching the lockout.
3. **User impact:** if `contractor.acme` needs access back sooner than the 30-minute auto-unlock, a
   helpdesk unlock should require out-of-band verification — not just "they called in," since the
   account being targeted is itself the finding.
4. **Policy note to leadership:** this detection only exists because I turned lockout on. Before that,
   this attack would have run forever, with nothing but a wall of 4625s to notice. Worth flagging as a
   real finding, not just a lab setup step.

## Why the search took real debugging (left in, not smoothed over)

Three real issues came up building the correlation, each worth being able to explain in an interview:

1. **Multivalued field.** `Account_Name` on a 4740 event holds *two* values — the Subject (almost
   always the DC's own machine account) and the account that got locked out. A plain `rename` grabs
   whichever Splunk puts first; I used `mvindex(Account_Name, -1)` to reliably get the locked-out one.
2. **`join` picks the wrong row.** My first version joined the lockout to the failed-logon bucket on
   account name alone. Since the same account had two different time buckets (an isolated spray hit
   earlier, then this burst), `join`'s default "first match" grabbed the *wrong* one. Switched to
   `map`, which runs a fresh subsearch per lockout and can bound the time window to *that* lockout's
   own 30-minute lookback — the semantically correct correlation, not just a syntax fix.
3. **Time-modifier arithmetic doesn't work inline.** `earliest=$lockout_time$-1800` isn't valid —
   Splunk's time parser doesn't evaluate arithmetic embedded in a time modifier. Had to `eval` the
   window bounds as plain numbers first, then substitute those into `map`.

## Verdict

**True positive (simulated).** The attack ran, the policy I turned on caught it as designed, and the
correlation search — once fixed — reliably ties the lockout back to its real cause instead of to a
coincidentally-named but unrelated event.
