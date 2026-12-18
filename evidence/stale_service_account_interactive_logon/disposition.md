# Disposition — Stale Service Account Interactive Logon (T1078)

**Detection:** `WM-Detect-StaleServiceAccountInteractiveLogon` ([Sigma](../../detections/sigma/stale_service_account_interactive_logon.yml) / [SPL](../../detections/splunk/stale_service_account_interactive_logon.spl))
**Attack:** [attacks/phase2/05-stale-service-account.md](../../attacks/phase2/05-stale-service-account.md)
**Fired:** 2026-12-17, 17:54 PST — [screenshot](alert-fired.jpg)

## What happened

`svc-backup` — a service account with no business logging on interactively — produced four 4624
(successful logon) events with `Logon_Type=2` on `WM-WS01`. The account itself isn't compromised in
the sense of a cracked password; the credentials are valid. What's wrong is the *way* they were used.

## What I'd do as an analyst

1. **Don't dismiss it because authentication succeeded.** A successful logon with valid credentials
   feels less urgent than a pile of failures, but for a service account it's the opposite — failed
   logons from it would almost be more explainable (a misconfigured job) than a clean interactive
   session.
2. **Check what ran under that session.** The logon itself is the trigger, but the real investigation
   is what happened next — this account has no legitimate interactive use case, so anything it
   touched in that session is suspect by default.
3. **Rotate the credential and check where else it's used.** If this password leaked once (a script,
   a share, a breach dump), it's probably reused or discoverable elsewhere. Fixing just this one
   logon doesn't fix the exposure.
4. **Compare against detection 4's reasoning.** Same underlying idea as the privileged-group-member
   detection — a single event is the whole incident, not a pattern to wait and build confidence on,
   because there's no legitimate version of this specific event happening at all.

## How this detection actually got built (the pivot, worth explaining)

The original plan for this detection was a disabled account attempting to log on — the classic
"offboarded employee, account disabled, still has old credentials sitting somewhere" scenario.
Running that attack surfaced a real, interesting gap: a logon attempt against a disabled account,
run from the domain controller itself, produced the correct client-side Windows error but **zero**
Security log entry — the disabled check appears to happen before any authentication event worth
logging gets generated. Re-running it from WS01 (a separate host, forcing a real network round trip)
still didn't produce a usable event for that scenario in the time I had to dig into it.

Rather than keep burning time chasing an edge case in how Windows audits disabled-account logons,
I pivoted to a technically different but arguably more realistic expression of the same MITRE
technique (T1078, Valid Accounts): a **valid, enabled** account being used in a way it never should
be. That's a stronger detection anyway — most real stale-account abuse in the wild looks exactly
like this (an old, still-active service or shared account), not a disabled one somehow still working.

## Verdict

**True positive (simulated).** Detection fires cleanly and immediately on the behavior that actually
matters for this technique. The disabled-account variant is a genuine open question, noted honestly
here rather than faked or hidden, and is a good candidate for a Phase 3 follow-up once there's time
to dig into Windows' pre-authentication account-state checks properly.
