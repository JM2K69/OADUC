# Password Settings

`Show-OADUCPasswordSettings` (or the **Password Settings** tile of `Start-OADUC`) opens the console
of the **fine-grained password policies** of the domain (password settings objects, PSO), as the
*Active Directory Administrative Center* manages them, for Windows and Samba AD domains, from Windows
or Linux. It comes from the PSO Manager of [HGPM](https://jm2k69.github.io/PSGPOTools/en/features/password-policies/).

```powershell
Show-OADUCPasswordSettings                                   # the domain of the computer
Show-OADUCPasswordSettings -Server dc.hardenbox.labo         # Linux: a Kerberos ticket first (kinit)
Show-OADUCPasswordSettings -Identity adm-t0-amartin          # what applies to an account, and why
```

A PSO replaces, for the users it applies to, the password policy of the domain: minimum length,
history, complexity, ages, lockout. It is an `msDS-PasswordSettings` object of
`CN=Password Settings Container,CN=System` of the domain; Samba AD has the same schema since 4.9
(functional level 2008 or later), so the console reads and writes it over LDAP, the same way on
both. The [generator of the passwords](users-and-computers.md#reset-password) gives an account a
password at least as long as its PSO asks, and **Resultant Password Settings...** in the menu of a
user or a group of the [users and computers](users-and-computers.md#resultant-password-settings)
shows what applies to it.

## Password Settings

The view it opens on: the PSOs **by order of priority** (the lowest precedence first), each with its
settings in short, the number of users and groups it directly applies to, and a padlock when it is
protected from accidental deletion. The **password policy of the domain** shows under the list: it
applies to every account no PSO applies to. The details of the selected PSO: its settings, when it
was changed, and the users and groups it **directly applies to** (`msDS-PSOAppliesTo`), with the
kind and scope of each group.

![Password Settings](../assets/screenshots/13-password-settings.png)

A right-click on the list opens its menu, as in the Administrative Center:

| Menu | Does |
|---|---|
| **New Password Settings...** | creates a PSO in its window (greyed when the account cannot create PSOs) |
| **Properties** (or a double-click) | changes the PSO clicked in its window |
| **Delete** | deletes the PSO clicked once confirmed; one protected from accidental deletion is kept |

**Refresh** (F5) reads the domain again. What a change did, or why it was refused, is said under the
list.

## The window of a PSO

The fields of *Create Password Settings* of the Administrative Center:

![The window of a PSO](../assets/screenshots/14-password-settings-editor.png)

| Field | Stored in | |
|---|---|---|
| Name, Precedence | `cn`, `msDS-PasswordSettingsPrecedence` | of several PSOs, the lowest precedence wins |
| Enforce minimum password length | `msDS-MinimumPasswordLength` | unchecked: 0 |
| Enforce password history | `msDS-PasswordHistoryLength` | unchecked: 0 |
| Password must meet complexity requirements | `msDS-PasswordComplexityEnabled` | |
| Store password using reversible encryption | `msDS-PasswordReversibleEncryptionEnabled` | to be avoided |
| Protect from accidental deletion | the DACL of the PSO | Everyone denied *Delete* and *Delete subtree* on it, *Delete all child objects* on its container |
| Enforce minimum / maximum password age | `msDS-MinimumPasswordAge`, `msDS-MaximumPasswordAge` | unchecked maximum: the password never expires |
| Enforce account lockout policy | `msDS-LockoutThreshold`, `msDS-LockoutObservationWindow`, `msDS-LockoutDuration` | *Until an administrator manually unlocks the account*: no duration |
| Description | `description` | |
| Directly Applies To | `msDS-PSOAppliesTo` | users and groups, searched in the domain |

**OK** checks the settings as the domain controllers do (a precedence of 1 or more, a minimum age
shorter than the maximum age, a reset of the failed attempts no longer than the lockout...), then
writes the PSO; a refusal is said in the window, which stays open. A setting is changed only if the
domain still has the value the console read: a PSO another console changed meanwhile is refused,
**Refresh** then change it again. A duration shown in whole days or minutes keeps its exact value
when it is not changed: opening a PSO and clicking OK changes nothing.

## Resultant Password Settings

Search a user or a group, select it: every PSO that concerns it, by order of priority, how it
reaches the account (**directly**, or **through** which groups, nested ones included), the one that
**applies** and why the others do not.

![Resultant Password Settings](../assets/screenshots/15-password-settings-resultant.png)

Which PSO applies to a user:

1. The PSOs applied **directly** to the user win over those of its groups.
2. Without one, the PSOs applied to its **groups**, nested ones included.
3. Of several, the **lowest precedence** wins; with the same precedence, the smallest `objectGUID`.
4. Without any, the **password policy of the domain** applies.

The groups that pass a PSO on to their members differ between the domain controllers:

| Domain controller | Groups that pass a PSO on |
|---|---|
| Windows | the **global security** groups only (a PSO applied to a domain local or universal group applies to nobody) |
| Samba AD | every **security** group but the built-in ones |

!!! warning "Samba AD and Windows do not apply the same PSO"
    A PSO applied to a **domain local** or **universal** security group applies to its members on
    a **Samba AD** domain, and to **nobody** on a **Windows** domain. Apply the PSOs to users, or
    to **global security groups**: both domain controllers pass them on. The status of each PSO
    says it: **Applies**, **Not applied** (another one comes first, or one applied directly wins),
    **Ignored** (applied through a group that passes no PSO on), as for *Alice Martin* above.

For a user, the domain controller has the last word: the console shows the PSO it applies
(`msDS-ResultantPSO`), and says it when it differs from the order of priority of the PSOs the
account can read. For a group, the view shows the PSO its members get through it, when no closer
PSO concerns them.

## Who may do what, the audit log

By default, only the administrators of the domain read and change the PSOs: another account sees an
empty container, and **New Password Settings** is greyed. A directory read only shows no change; on a
computer in no domain, the console shows the sample domain of OADUC as a demonstration, its changes
kept in memory. An [add-on](../technical/add-ons.md) may refuse a change before it is made.

Each change goes to the [audit log](audit-log.md): `NewPasswordPolicy` (the settings and the
subjects), `SetPasswordPolicy` (what changed, the subjects added and removed), `RemovePasswordPolicy`;
event IDs 1050 to 1052, as HGPM.

## The same, from the command line

| Command | |
|---|---|
| [`Get-OADUCFineGrainedPasswordPolicy`](../reference/commands/get-oaducfinegrainedpasswordpolicy.md) | the PSOs, by order of priority |
| [`Get-OADUCDefaultPasswordPolicy`](../reference/commands/get-oaducdefaultpasswordpolicy.md) | the password policy of the domain |
| [`New-OADUCFineGrainedPasswordPolicy`](../reference/commands/new-oaducfinegrainedpasswordpolicy.md) | creates a PSO, with the settings of the Administrative Center by default |
| [`Set-OADUCFineGrainedPasswordPolicy`](../reference/commands/set-oaducfinegrainedpasswordpolicy.md) | changes, renames, protects a PSO |
| [`Remove-OADUCFineGrainedPasswordPolicy`](../reference/commands/remove-oaducfinegrainedpasswordpolicy.md) | deletes a PSO |
| [`Add-OADUCFineGrainedPasswordPolicySubject`](../reference/commands/add-oaducfinegrainedpasswordpolicysubject.md) | applies a PSO to users and groups |
| [`Remove-OADUCFineGrainedPasswordPolicySubject`](../reference/commands/remove-oaducfinegrainedpasswordpolicysubject.md) | stops applying it |
| [`Get-OADUCResultantPasswordPolicy`](../reference/commands/get-oaducresultantpasswordpolicy.md) | the PSO that applies to a user, and why |

```powershell
$domain = Get-OADUCDirectory -Server dc.hardenbox.labo
New-OADUCFineGrainedPasswordPolicy -Directory $domain -Name 'PSO - Tier 1 Admins' -Precedence 20 -MinPasswordLength 16 -MaxPasswordAge 180.00:00:00 -LockoutThreshold 10 -AppliesTo 'GG-Tier1-Admins'
Get-OADUCResultantPasswordPolicy -Directory $domain -Identity 'adm-t1-bdurand'
```

A duration is a `TimeSpan` (`180.00:00:00` is 180 days); a `MaxPasswordAge` of zero means that the
passwords never expire, a `LockoutDuration` of zero that the account stays locked until an
administrator unlocks it.
