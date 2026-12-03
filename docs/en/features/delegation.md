# Delegation and Roles

`Show-OADUCDelegation` (or the **Delegation and Roles** tile of `Start-OADUC`) opens the console of
the **delegation of control** of the domain, its role-based access: the **roles** of the domain, who
holds them and where, the tasks delegated, and the **drift** of what was granted. For Windows and
Samba AD domains, from Windows or Linux.

```powershell
Show-OADUCDelegation                                         # the domain of the computer
Show-OADUCDelegation -Server dc.hardenbox.labo               # Linux: a Kerberos ticket first (kinit)
Show-OADUCDelegation -View Assignments                       # opens on Who holds what
```

A **role** is tasks of the Delegation of Control Wizard and permissions of its own under a name
(Helpdesk: reset the passwords and unlock the users, read and write their phone numbers). It is
defined once for the domain, in its configuration (`Delegation.Roles` of
[`Configuration.psd1`](../reference/configuration.md#delegation), the same for every console), then
granted to users or groups on organizational units or containers. Granting a role sets on the
container the entries of its tasks and permissions for the account, as
[Delegate Control](users-and-computers.md#delegate-control) does for a task: nothing else marks it.
Which roles the containers give is read back from their entries: a role whose entries are all there
is **granted**; one with some of them only is **partial**.

## Roles

The view it opens on: the roles of the domain, each with its tasks and permissions in short and how
often it is granted (and how many of them are partial). The details of the selected role: its
description, its tasks, its own permissions (in words, as the [Security](users-and-computers.md#security)
page says them), and the accounts that **hold** it, on which container, granted or partial.

![Roles](../assets/screenshots/24-delegation-roles.png)

A right-click on the list opens its menu:

| Menu | For | Does |
|---|---|---|
| **New role...** | an administrator of the domain | a role defined in the window of a role |
| **Add the predefined roles** | an administrator of the domain, while some are missing | the predefined roles of OADUC the domain has not yet, named in the language of the interface |
| **Edit role...** (or a double-click) | an administrator of the domain | the role clicked changed in its window |
| **Delete role** | an administrator of the domain | the role deleted once confirmed; the containers it was granted on keep its entries |
| **Delegate this role...** | an account that may change the domain | the organizational unit or container chosen in the tree of the domain, then the window Delegation of Control with the role checked: the users or groups to give it to |

The roles are written to the configuration of the domain in SYSVOL, which only its administrators
change; the other accounts see them, and delegate them where they may change the permissions.

### The predefined roles { #predefined-roles }

A domain starts with no role. **Add the predefined roles** (or `New-OADUCDelegationRole -Predefined`)
writes those of OADUC it has not yet, by their name; once added, they are roles as the others,
changed or deleted as the domain needs:

| Role | Tasks and permissions |
|---|---|
| **Helpdesk** | reset the passwords of the users, unlock them, read their information |
| **Account managers** | create, delete and manage the user accounts, reset their passwords, unlock them |
| **Group managers** | create, delete and manage the groups, change their members |
| **Group members** | change the members of the groups |
| **Workstation technicians** | create and manage the computers, read and expire their LAPS passwords |
| **LAPS readers** | read the LAPS passwords of the computers (left out when the schema has no LAPS) |
| **Readers** | read all the information of the users and inetOrgPerson accounts |
| **Group Policy links** | manage the Group Policy links, Resultant Set of Policy (Planning and Logging) |
| **Phone book** | read and write the phone number, the mobile and the office of the users |

They are named in the language of the interface (Support, Gestion des comptes... in French).

## The window of a role

Its name, its description, the tasks it gives (those of the wizard of Windows, Unlock user accounts,
Create, delete, and manage computer accounts, and those of LAPS), and its own permissions: a
right-click on their list adds, edits or removes one in the window of an entry, without its account
(the account is the one the role is granted to). OK checks the role (a name, not another role's; a
task or a permission at least), then writes the roles of the domain.

![The window of a role](../assets/screenshots/26-delegation-role-editor.png)

The roles can be granted from the window **Delegation of Control** of the
[users and computers](users-and-computers.md#delegate-control) too: they are listed above the tasks,
and an administrator of the domain creates, changes and deletes them there by a right-click.

## Who holds what

Each role and each task the containers of the domain give: the container, the account, the role or
the task, and its state: **Granted**, or **Partial** and how many of its entries are missing. A task
of a role granted to the same account on the same container is said by the role. The text typed
above the list filters it by account, container, role or task. The tasks of the DNS the zones and the
containers of the zones give are listed too, their folder a path of the DNS
(`corp.contoso.com/DomainDnsZones/MicrosoftDNS/corp.contoso.com`; [DNS](dns.md#delegation)).

![Who holds what](../assets/screenshots/25-delegation-assignments.png)

On a Windows Server domain: the computers of `CN=Computers` write their own LAPS password (the task
for SELF, granted by OADUC), and the administrators of each tier manage the Group Policy links of
their organizational unit.

![Who holds what on a Windows domain](../assets/screenshots/29-delegation-assignments-windows.png)

A partial role is the **drift** from the role: it was changed since it was granted (a task added), or
an entry was removed by hand. The entries are read, not a history: a container that delegates by the
wizard some tasks of a role, and not the others, shows the role partial too. The shields of the
[users and computers](users-and-computers.md) say these tasks instead: where a role is partial only
by tasks granted in full there (Manage Group Policy links delegated to a Tier 1 by the wizard, the
predefined role Group Policy links defined), the shield is green and names the tasks; this console
still shows the role partial, its drift.

When roles share entries, the entries of an account on a container are said by the role that explains
them best: a role within a wider role granted there (Helpdesk within Account managers) is not listed
apart; of partial roles, only the one with the most entries there, or as many but fewer missing.

A right-click on a row opens its menu, for a container whose permissions the account may change
(Modify permissions):

| Menu | Does |
|---|---|
| **Grant the missing entries again** | for a partial role or task: the entries it lacks set on the container (the others are left) |
| **Take back...** | once confirmed, the entries of the role or task for the account removed from the container |
| **Delegate Control...** | the window Delegation of Control of the container of the row (anywhere else: of a container chosen in the tree) |

For an account that is not an administrator of the domain, the rows of the containers it does not
manage are greyed, without these actions, as in the
[users and computers](users-and-computers.md#who-may-do-what). Each change is written to the domain
controller the domain is read from, asked first to the add-ons, then written to the audit log
(`AddPermission`, `RemovePermission`). **Refresh** (F5) reads the domain again, and its configuration
with it.

## Commands

| What | Commands |
|---|---|
| The roles | [`Get-OADUCDelegationRole`](../reference/commands/get-oaducdelegationrole.md), [`New-OADUCDelegationRole`](../reference/commands/new-oaducdelegationrole.md), [`Set-OADUCDelegationRole`](../reference/commands/set-oaducdelegationrole.md), [`Remove-OADUCDelegationRole`](../reference/commands/remove-oaducdelegationrole.md) |
| Grant, take back | [`Grant-OADUCDelegation -Role`](../reference/commands/grant-oaducdelegation.md), [`Revoke-OADUCDelegation -Role`](../reference/commands/revoke-oaducdelegation.md) |
| Who holds what | [`Get-OADUCRoleAssignment`](../reference/commands/get-oaducroleassignment.md) (the roles), [`Get-OADUCDelegation`](../reference/commands/get-oaducdelegation.md) (the tasks of a container) |

```powershell
New-OADUCDelegationRole -Name 'Helpdesk' -Description 'Passwords and unlocking' -Task ResetUserPasswords, UnlockUsers `
    -Permission @{ rights = 'ReadProperty', 'WriteProperty'; objectType = 'telephoneNumber'; appliesTo = 'Descendants'; inheritedObjectType = 'user' }
Grant-OADUCDelegation -Identity 'OU=Users,OU=Lyon,OU=Sites,DC=corp,DC=contoso,DC=com' -Principal 'GG-Lyon-Helpdesk' -Role 'Helpdesk'
Get-OADUCRoleAssignment -Role 'Helpdesk' | Where-Object State -EQ 'Partial'    # the drift
New-OADUCDelegationRole -Predefined -PassThru | Format-Table Name, Description    # the predefined roles
```
