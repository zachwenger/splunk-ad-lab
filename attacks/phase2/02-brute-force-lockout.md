# Attack 2: Brute force against a single account — T1110.001

**Who:** DarkAxle, after the spray came up empty. Instead of trying one password against many
accounts, they narrow in on one account and try several passwords against it. `contractor.acme`
is the pick — contractor/vendor accounts are usually set up fast, less watched, and often kept
around after the contract ends.

**From:** WM-KALI (10.10.10.66).
**Against:** WM-DC01 (10.10.10.10), SMB/NTLM, same as detection 1.
**Tool:** NetExec, one account against a 7-entry password list.

## First, a real finding: lockout wasn't even on

Checking the domain's password policy before running anything (`Check-LockoutPolicy.ps1`) showed
`LockoutThreshold: 0` — account lockout was off. Without it, a brute force just runs forever with
nothing to stop it, and there's no 4740 event for this detection to catch. I set a real policy
(`05-Set-LockoutPolicy.ps1`): 5 bad attempts in a 30-minute window locks the account for 30 minutes.
That's not just lab setup — Wenger Motors genuinely had no lockout control before this.

## Command run

```bash
nxc smb 10.10.10.10 -u contractor.acme -p passwords.txt -d wengermotors.local
```

## Result

```
contractor.acme:Welcome1!      STATUS_LOGON_FAILURE
contractor.acme:Password123!   STATUS_LOGON_FAILURE
contractor.acme:Summer2026!    STATUS_LOGON_FAILURE
contractor.acme:Contractor1!   STATUS_LOGON_FAILURE
contractor.acme:Changeme1!     STATUS_ACCOUNT_LOCKED_OUT
contractor.acme:Spring2026!    STATUS_ACCOUNT_LOCKED_OUT
contractor.acme:Autumn2026!    STATUS_ACCOUNT_LOCKED_OUT
```

4 real bad-password attempts, then the account locked on the 5th (matching the threshold), and the
last 2 just bounced off the lockout instead of testing more guesses. Windows AD logged both sides of
this: the failed-logon burst (4625 x8, counting one earlier stray attempt from detection 1's spray)
and the lockout itself (4740), both against `contractor.acme`, both from `10.10.10.66`.

## Why this attack second

It's the mirror image of detection 1: one account, many passwords, instead of one password, many
accounts. A real SOC needs both shapes covered, since an attacker who gets spray-detected will often
just pivot to this instead.
