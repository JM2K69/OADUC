# Add-ons

An add-on is a module installed beside OADUC that adds to it. OADUC never needs one: an add-on
that is missing, or that cannot be loaded, leaves the consoles as they are.

They are called add-ons, as in HGPM, the module OADUC is derived from.

## What makes a module an add-on

- Its name is `OADUC.<name>` (`OADUC.Contoso`).
- Its manifest tags it `OADUCAddOn` (`PrivateData.PSData.Tags`).
- It requires OADUC (`RequiredModules`): the version that has the hooks it uses, or later. How it
  requires it says how both are updated (see [Versions](#versions)).
- When it is imported, it registers itself with
  [`Register-OADUCAddOn`](../reference/commands/register-oaducaddon.md), with the **contract** of
  the add-on points it was built for, and its hooks.

```powershell
# OADUC.Contoso.psd1
@{
    RootModule      = 'OADUC.Contoso.psm1'
    ModuleVersion   = '1.0.0'
    RequiredModules = @(@{ ModuleName = 'OADUC'; ModuleVersion = '0.1.0' })
    PrivateData     = @{ PSData = @{ Tags = @('OADUCAddOn') } }
}
```

```powershell
# OADUC.Contoso.psm1: its version is read in its manifest
Register-OADUCAddOn -Name 'OADUC.Contoso' -Contract 1 -Edition 'Contoso' -WindowLogo {
    param($Kind)
    Join-Path $PSScriptRoot "$Kind.png"
}
```

## How OADUC loads them

OADUC looks for the add-ons installed (`Get-Module -ListAvailable OADUC.*`, the newest version of
each one tagged `OADUCAddOn`) the first time something needs them: a window (its logo), the status
bar, a change of the domain, a line of the audit log. It does so in each process, as each console
of `Start-OADUC` runs in its own, and imports them in the session.

| State | Why | What the consoles do |
|---|---|---|
| Loaded | it registered itself with the contract of this OADUC | they call its hooks, and show its version |
| Refused | built for another contract, or for another version of OADUC than the one loaded (see [Versions](#versions)): never imported | they open without it |
| Failed | it cannot be imported (an error), or did not register | they open without it |

An add-on left out is said in the technical log and in the **About** of the launcher, with the
reason why. `OADUC_NO_ADDON=1` loads none (the tests set it).

The first contract, that of OADUC 0.1.0, is **1**. It changes when a hook changes or goes away,
so that an add-on built for it would not work: an add-on built for another contract is refused
with a message that says which package to install, never with an error inside a console. A hook
**added** keeps the contract: the add-ons built before it work as they did, and one that uses it
requires the version of OADUC that has it.

## The hooks of the contract 1

Each hook is a scriptblock, called in a try: an error, or nothing returned, leaves what OADUC does
as it is (an error is said in the technical log).

| Hook | Called with | Returns | Where |
|---|---|---|---|
| `WindowLogo` | `Icon` or `Header` | the path of an image | `Icon`: the icon of every window (title bar, task bar); `Header`: the image of the header of the windows, shown in 44 x 44 |
| `BeforeChange` | the directory of the domain | nothing; **an error refuses the change** | before each change of the domain made through its directory: the configuration of the domain, and the changes of the [users and computers](../features/users-and-computers.md) (new objects, accounts and passwords, rename, move, delete, the protection, the members of the groups), and the fine-grained password policies |
| `AuditEntry` | the line of the audit log, before it is written | nothing: it adds to `$Entry.Details` | each line of the [audit log](../features/audit-log.md), and of the log of the system |

`WindowLogo` is asked once per kind in a process. A path that is not a file keeps the logo of
OADUC. With several add-ons, the first that gives a file is used.

### A value before each change

An add-on can refuse a change without a value it asks for (`BeforeChange`), and write that value
in each line of the audit log (`AuditEntry`): a ticket of change, for instance.

```powershell
Register-OADUCAddOn -Name 'OADUC.Contoso' -Contract 1 -BeforeChange {
    param($Directory)
    if (-not $env:CONTOSO_TICKET) { throw 'Type the ticket of the change first.' }
} -AuditEntry {
    param($Entry)
    $Entry.Details['Ticket'] = $env:CONTOSO_TICKET
}
```

`BeforeChange` is called for the domain only, not for a directory in memory (a sample, a file
read). Unlike the other hooks, its error is the refusal: nothing is written, its message is the
one the account reads, and the technical log says which add-on refused. `AuditEntry` gets the line
as a dictionary (`Format`, `Time`, `Domain`, `Account`, `Action`, `Target`, `Details`...): it adds
what it knows of the change to `$Entry.Details`, a copy, not the table of the caller. The log of
the system gets the line it completed. An add-on that fails leaves the line as it was.

A console can run its long operations in a worker: a runspace of its own, with its own import of
OADUC and of the add-ons ([the user interface](user-interface.md#long-operations-in-the-background)).
A change made there asks the add-ons of the worker. A value the add-on keeps for the process (an
environment variable of the process) is seen by both; a variable of its module is not.

### Settings for the domain

An add-on keeps its settings for the domain in the configuration of the domain, `AddOns.<name>`
([configuration](../reference/configuration.md)): every console of the domain reads them, only an
administrator of the domain writes them.
[`Get-OADUCAddOnConfiguration -Name Contoso`](../reference/commands/get-oaducaddonconfiguration.md)
gives a copy of them (`-Directory`: those of its domain), and
[`Save-OADUCAddOnConfiguration -Directory $Directory -Name Contoso -Settings @{ ... }`](../reference/commands/save-oaducaddonconfiguration.md)
writes them (`$null` removes them), the other settings as the domain has them, in the audit log as
every configuration saved. OADUC keeps them as they are: the add-on checks its own.

```powershell
Register-OADUCAddOn -Name 'OADUC.Contoso' -Contract 1 -BeforeChange {
    param($Directory)
    $Settings = Get-OADUCAddOnConfiguration -Name Contoso -Directory $Directory
    if ($Settings.Required -and -not $env:CONTOSO_TICKET) { throw 'Type the ticket of the change first.' }
}
```

### The language of the interface

An add-on gives its texts in the language of the console:
[`Get-OADUCInterfaceLanguage`](../reference/commands/get-oaducinterfacelanguage.md) gives it
(`en-US`, `fr-FR`), and `-ListAvailable` the languages OADUC has. The message of the error of
`BeforeChange` is shown as the add-on writes it. Outside a console, the commands stay in English,
as those of PowerShell.

```powershell
$Texts = @{ 'en-US' = 'Type the ticket of the change first.'; 'fr-FR' = "Saisissez d'abord le ticket du changement." }
$Text = $Texts[(Get-OADUCInterfaceLanguage)]
if (-not $Text) { $Text = $Texts['en-US'] }
```

These three commands and `Register-OADUCAddOn` are the API of the add-ons, besides their hooks
and the commands of OADUC: an add-on that follows the PowerShell Gallery uses only them, never the
inside of the module, so that an update of OADUC leaves it working.

## Versions

An add-on never stops the updates of OADUC. How its manifest requires OADUC says how both are
updated:

| Its manifest requires | The add-on | The updates |
|---|---|---|
| a minimum version: `@{ ModuleName = 'OADUC'; ModuleVersion = '0.1.0' }` | follows the PowerShell Gallery, as OADUC | OADUC offers those of the Gallery, and its command updates the add-ons installed from the Gallery with it: `Update-PSResource -Name OADUC, OADUC.Contoso` |
| one version only: `@{ ModuleName = 'OADUC'; RequiredVersion = '0.1.0' }` | comes in a package that brings that OADUC, tested with it | OADUC is updated with the package of the add-on: the consoles never offer the Gallery |

An add-on published on the PowerShell Gallery requires a **minimum** version: the first version of
OADUC that has the hooks it uses. A hook added keeps the contract, so the versions of OADUC after
it keep the add-on working. `MaximumVersion` is honoured too, for an add-on that knows the version
of OADUC it no longer takes.

An add-on that comes in a package requires **one** version of OADUC. Its own version is that of
OADUC with a fourth number of its own: `OADUC.Contoso` `0.1.0.1` is made for OADUC `0.1.0`, and a
new version of OADUC brings a new package of the add-on.

An add-on that does not take the OADUC loaded is refused **before** it is imported, with the reason
in the technical log and in the **About** of the launcher:

- one version only, another than the one loaded: install the package of the add-on made for it;
- a minimum version newer than the one loaded: update OADUC;
- a maximum version older than the one loaded: update the add-on.

Imported, such an add-on would make PowerShell load the OADUC it requires beside the one of the
session, as `Update-PSResource` keeps the versions before beside the new one: two OADUC in one
session.

With add-ons loaded, OADUC shows their versions beside its own (`OADUC 0.1.0 + Contoso 1.0.0`): in the
**About** of the launcher and in the version of the status bar. Its import names the add-ons
installed. [`Test-OADUCUpdate`](../reference/commands/test-oaducupdate.md) gives the add-ons that
follow the Gallery in `AddOns`, each with its version installed and the latest one, and the add-on
whose package brings OADUC in `Package`.
