# 03-New-WengerOrg.ps1  (runs INSIDE WM-DC01)
# Builds the Wenger Motors org in Active Directory: department OUs, security groups, employees,
# and the two service accounts. Safe to re-run: anything that already exists is skipped.
# The user password is passed in at run time, never stored in the repo.

param(
    [Parameter(Mandatory)][string]$UserPassword
)

$ErrorActionPreference = 'Stop'
Import-Module ActiveDirectory

$domainDN = (Get-ADDomain).DistinguishedName
$upn      = (Get-ADDomain).DNSRoot
$rootOU   = "OU=WengerMotors,$domainDN"
$pw       = ConvertTo-SecureString $UserPassword -AsPlainText -Force

function Ensure-OU($name, $path) {
    if (-not (Get-ADOrganizationalUnit -Filter "Name -eq '$name'" -SearchBase $path -SearchScope OneLevel -ErrorAction SilentlyContinue)) {
        New-ADOrganizationalUnit -Name $name -Path $path -ProtectedFromAccidentalDeletion $true
        "OU   + $name"
    }
}

# --- OUs: one per department, plus homes for service accounts and computers
Ensure-OU 'WengerMotors' $domainDN
foreach ($ou in 'Executive', 'Engineering', 'Sales', 'IT', 'Contractors', 'ServiceAccounts', 'Workstations') {
    Ensure-OU $ou $rootOU
}

# --- groups: access is granted to groups, never to individual users
$groups = @{
    'GG-Executive'   = 'Executive'
    'GG-Engineering' = 'Engineering'
    'GG-Sales'       = 'Sales'
    'GG-IT'          = 'IT'
    'GG-Helpdesk'    = 'IT'
    'GG-Contractors' = 'Contractors'
}
foreach ($g in $groups.Keys) {
    if (-not (Get-ADGroup -Filter "Name -eq '$g'" -ErrorAction SilentlyContinue)) {
        New-ADGroup -Name $g -GroupScope Global -GroupCategory Security -Path "OU=$($groups[$g]),$rootOU"
        "GRP  + $g"
    }
}

# --- employees (from architecture/identity-model.md)
$people = @(
    @{ Sam = 'j.wenger';        First = 'James';   Last = 'Wenger'; Title = 'Chief Executive Officer'; OU = 'Executive';   Group = 'GG-Executive' }
    @{ Sam = 's.chen';          First = 'Sarah';   Last = 'Chen';   Title = 'Chief Financial Officer'; OU = 'Executive';   Group = 'GG-Executive' }
    @{ Sam = 'm.ortiz';         First = 'Miguel';  Last = 'Ortiz';  Title = 'Chief Engineer';          OU = 'Engineering'; Group = 'GG-Engineering' }
    @{ Sam = 'a.patel';         First = 'Anika';   Last = 'Patel';  Title = 'Senior Engineer';         OU = 'Engineering'; Group = 'GG-Engineering' }
    @{ Sam = 'r.kim';           First = 'Ryan';    Last = 'Kim';    Title = 'IT Administrator';        OU = 'IT';          Group = 'GG-IT' }
    @{ Sam = 't.brooks';        First = 'Tyler';   Last = 'Brooks'; Title = 'Sales Representative';    OU = 'Sales';       Group = 'GG-Sales' }
    @{ Sam = 'helpdesk';        First = 'IT';      Last = 'Helpdesk'; Title = 'IT Helpdesk';           OU = 'IT';          Group = 'GG-Helpdesk' }
    @{ Sam = 'intern.summer';   First = 'Summer';  Last = 'Intern'; Title = 'Security Intern';         OU = 'IT';          Group = 'GG-IT' }
    @{ Sam = 'contractor.acme'; First = 'Acme';    Last = 'Contractor'; Title = 'External Contractor'; OU = 'Contractors'; Group = 'GG-Contractors' }
)
foreach ($p in $people) {
    if (-not (Get-ADUser -Filter "SamAccountName -eq '$($p.Sam)'" -ErrorAction SilentlyContinue)) {
        New-ADUser -SamAccountName $p.Sam -UserPrincipalName "$($p.Sam)@$upn" `
            -Name "$($p.First) $($p.Last)" -GivenName $p.First -Surname $p.Last -DisplayName "$($p.First) $($p.Last)" `
            -Title $p.Title -Department $p.OU -Company 'Wenger Motors' `
            -Path "OU=$($p.OU),$rootOU" -AccountPassword $pw -Enabled $true
        "USER + $($p.Sam)  ($($p.Title))"
    }
    Add-ADGroupMember -Identity $p.Group -Members $p.Sam -ErrorAction SilentlyContinue
}

# --- service accounts: no human uses these. Interactive logon gets denied by GPO in the next script.
$svcs = @(
    @{ Sam = 'svc-backup'; Desc = 'Nightly backup job. Non-interactive. Owner: IT.' }
    @{ Sam = 'svc-deploy'; Desc = 'Software deployment job. Non-interactive. Owner: IT.' }
)
foreach ($s in $svcs) {
    if (-not (Get-ADUser -Filter "SamAccountName -eq '$($s.Sam)'" -ErrorAction SilentlyContinue)) {
        New-ADUser -SamAccountName $s.Sam -UserPrincipalName "$($s.Sam)@$upn" -Name $s.Sam `
            -Description $s.Desc -Path "OU=ServiceAccounts,$rootOU" -AccountPassword $pw -Enabled $true `
            -PasswordNeverExpires $true -CannotChangePassword $true
        "SVC  + $($s.Sam)"
    }
}

"`n--- Wenger Motors in AD ---"
Get-ADUser -Filter * -SearchBase $rootOU -Properties Title, Department |
    Sort-Object Department, SamAccountName |
    Format-Table SamAccountName, Name, Title, Department -AutoSize | Out-String -Width 160
