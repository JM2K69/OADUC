# Security policy

OADUC manages the objects of a domain: its users, groups and computers, their permissions, as its
versions add them. It writes the configuration of the domain in SYSVOL, and the audit log of the
changes. A flaw in it can let an account do in a domain what the domain does not let it do, so
security reports are handled first.

## Reporting a vulnerability

Do not open a public issue. Report it privately, through
[a security advisory of the repository](https://github.com/JM2K69/OADUC/security/advisories/new)
(GitHub > Security > Report a vulnerability), with:

- what an attacker can do, with which account and which rights to start with;
- the steps to reproduce it, on Samba AD or Windows AD;
- the version of the module (`Get-Module OADUC -ListAvailable`) or the commit.

## What happens then

| When | What |
|---|---|
| within 7 days | an answer: the report is received, and whether it is confirmed |
| as soon as it is fixed, 90 days at most after the report | a new version on the PowerShell Gallery, the advisory published on GitHub (with a CVE when the flaw deserves one), and a **Security** section in `CHANGELOG.md` |
| then | the vulnerable versions are unlisted on the Gallery (`Install-PSResource` does not offer them anymore) |

The reporter is credited in the advisory and the changelog unless they ask not to be. If a fix
needs longer than 90 days, the advisory says so, with what to do meanwhile; it is agreed with the
reporter first.

## Supported versions

OADUC is now part of [HGPM](https://github.com/JM2K69/PSGPOTools): the security fixes are made there, and
OADUC 0.1.1 is its last version. Install HGPM (`Install-PSResource -Name HGPM`), and report a flaw to it.

Until then, only the latest version of OADUC got security fixes, the one published on the
[PowerShell Gallery](https://www.powershellgallery.com/packages/OADUC) (built from `main`). Update before reporting, and keep every console of a domain on the same version
(`Console.MinimumVersion` in the configuration of the domain: an older console leaves the
configuration of the domain out).

## What the console relies on

The [technical documentation](https://jm2k69.github.io/OADUC/en/technical/architecture/) says how
OADUC reaches the domain ([LDAP](https://jm2k69.github.io/OADUC/en/technical/ldap/),
[SYSVOL](https://jm2k69.github.io/OADUC/en/technical/sysvol/)) and reads the permissions of its
objects ([security descriptors](https://jm2k69.github.io/OADUC/en/technical/security-descriptors/)).
In short:

- **The domain decides**: the rights the console shows are those the domain computes for the
  account (`allowedChildClassesEffective`, `tokenGroups`), and the domain controller refuses what
  the account may not do. A way around that is a vulnerability.
- **The central configuration** (`SYSVOL\<domain>\OADUC\Configuration.psd1`) is read as data,
  never run. Whoever can write it decides the tiers of the audit log and where the log is: give that
  right to Tier 0 only (SYSVOL gives it to the administrators of the domain). A configuration that
  cannot be used is reported and left out: the defaults apply.
- **The audit log** is append-only on its share (`Initialize-OADUCAuditShare`), its lines chained
  and checked when read; the log of the system (for a SIEM) gets each change first. A group of the
  configuration the domain does not know stops the preparation of the share, rather than miss a
  role in its permissions.
- **The Avalonia runtime** is downloaded from nuget.org (or an internal feed) on the first opening,
  each package checked against the SHA-512 pinned in `Resources/AvaloniaPackages.json`, and each
  file against its pinned SHA-256 each time the console loads it.
- **The releases**: the module published is the one the tests ran, built reproducibly; each release
  lists the SHA-256 of its files (`SHA256SUMS`), attested by GitHub
  (`gh attestation verify <file> --repo JM2K69/OADUC`).
- **Authentication**: LDAP is signed and sealed (Kerberos or NTLM on Windows, Kerberos on Linux),
  or over LDAPS; a password is never sent over plain LDAP. On Linux, SMB uses Kerberos, and requires
  signing for the share of the audit log.
