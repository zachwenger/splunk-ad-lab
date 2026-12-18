# Disposition — Encoded PowerShell Execution (T1059.001)

**Detection:** `WM-Detect-EncodedPowerShell` ([Sigma](../../detections/sigma/powershell_encoded_command.yml) / [SPL](../../detections/splunk/powershell_encoded_command.spl))
**Attack:** [attacks/phase2/03-encoded-powershell.md](../../attacks/phase2/03-encoded-powershell.md)
**Fired:** 2026-12-17, 16:10 PST — [screenshot](alert-fired.jpg)

## What happened

WM-WS01 shows a `powershell.exe` process (Sysmon EventID 1) launched with `-EncodedCommand`, parent
process also `powershell.exe` (the script wrapper that ran it), user `WENGERMOTORS\Administrator`.
Decoding the base64 shows an `IEX (New-Object Net.WebClient).DownloadString(...)` call targeting
`10.10.10.66:8080` — a classic download-and-execute staging pattern.

## What I'd do as an analyst

1. **Decode first.** `-EncodedCommand` isn't inherently malicious (plenty of legitimate deployment
   tools use it), so the disposition hinges on what's actually inside. Decoding takes one line of
   PowerShell (`[Text.Encoding]::Unicode.GetString([Convert]::FromBase64String($b64))`) — do that
   before escalating or dismissing.
2. **Check the destination.** `10.10.10.66` isn't a known Wenger Motors asset — that alone is enough
   to treat this as malicious, independent of whether the download succeeded.
3. **The failed connection is not a reason to stand down.** A failed callback means the current
   attempt didn't land, not that the account or host is clean. Isolate the host and review what else
   that session did.
4. **Think about what this doesn't catch.** This rule looks for `-enc`/`-EncodedCommand` literally.
   An attacker who knows that would use `-e`, split the flag across variables, or skip encoding
   entirely and just obfuscate the script text. Worth a follow-up detection on PowerShell
   Script Block Logging (4104) content, not just the launch flag — the audit GPO from Phase 1 already
   turns that logging on, so the data exists.

## The real bug chain behind getting this evidence (the long part, worth it)

This detection looked trivial — the Sigma rule from Phase 0 was already written and already
converting cleanly. Running the actual attack revealed it had never been provable, because the data
behind it was broken in a way nothing upstream had caught:

1. **Sysmon logs were unparsed XML.** `index=sysmon host=WM-WS01` returned real events, but zero
   extracted fields — no `EventID`, no `Image`, nothing. The Windows Security log (4625/4740/4688)
   worked fine without the Splunk Add-on for Sysmon, which is why Phase 1 skipped installing it and
   called it a non-issue. That reasoning didn't carry over: Sysmon's own channel uses the
   `XmlWinEventLog:Microsoft-Windows-Sysmon/Operational` sourcetype, raw XML, parsed by nothing
   without either that add-on or custom extraction.
2. **The fix (regex, not a Splunkbase install) worked in isolation but not for real.** A hand-written
   `props.conf` with `EXTRACT-` regex for `EventID`, `Image`, `CommandLine`, etc. parsed the raw XML
   perfectly when tested with `rex` ad hoc — but once deployed as config, the same fields came back
   empty on every real search. `btool` confirmed the config was loaded. The regex was fine. The data
   was right there. Nothing added up.
3. **Root cause: the app wasn't globally visible.** Explicitly forcing the search into the app's own
   context (`-app wm_siem_base`) made it work instantly — proving the regex and the data were never
   the problem. A custom Splunk app's knowledge (including plain `props.conf`, not just UI-created
   objects) isn't automatically visible to every search context unless the app is marked global. The
   real fix was a one-line `metadata/local.meta` (`export = system`), not a bigger rewrite of
   anything already built.

That middle step is the one worth remembering: when a fix tests correctly in isolation but not for
real, the bug is usually in *scope*, not in the logic.

## Verdict

**True positive (simulated).** The attack ran, and once the underlying data pipeline was actually
fixed (not just the Sigma rule), the detection caught it cleanly on the first real try.
