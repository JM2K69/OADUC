# Show-OADUCAuditLog

Cross-platform (Windows/Linux/macOS) graphical audit log: what the consoles and the commands changed in the domain.

_L'aide de la commande, telle que `Get-Help Show-OADUCAuditLog -Full` la donne (en anglais)._

## Syntaxe

```powershell
Show-OADUCAuditLog [-Path <string>] [-Server <string>] [-Credential <pscredential>] [-UseSsl] [-Language <string>] [<CommonParameters>]
Show-OADUCAuditLog -Directory <OADUCDirectory> [-Path <string>] [-Language <string>] [<CommonParameters>]
```

## Description

The audit log of OADUC (Get-OADUCAuditLog) in a window: each change the domain accepted, from a console or a command, newest first, with when, which account, from which computer, on which domain controller, what and on what (a user, a group, a computer, an organizational unit, the configuration).

- Filters: the period (the last 24 hours, 7 days, 30 days, everything), the domain, the
action, a search in every text of a change (account, object, computer, details).
- The details of the selected change: everything the log keeps of it, and what the check
of its line found (verified, altered, another tier, another owner).
- The changes shown exported to a CSV file.

The log is read from Audit.Path of the configuration of the domain (a share the administrators write, the same for every console): the domain is read once the window is shown (-Server, else the domain of the computer); without a domain, or when its configuration sets no folder, the folder Audit of the data of the account. -Path reads another folder. The log is on by default: Audit.Enabled = $false in the configuration of the domain stops it.

Hosted on Avalonia UI under PowerShell 7.4+, as Start-OADUC; the call blocks until the window is closed.

## Paramètres

### -Path

Folder of the audit log, instead of Audit.Path of the configuration of the domain.

| Type | Obligatoire | Position | Valeur par défaut | Accepte le pipeline |
|---|---|---|---|---|
| `String` | Non | Nommé | Aucune | Non |

### -Directory

The domain (Get-OADUCDirectory), already read: its configuration gives the folder of the log.

| Type | Obligatoire | Position | Valeur par défaut | Accepte le pipeline |
|---|---|---|---|---|
| `OADUCDirectory` | Oui | Nommé | Aucune | Non |

### -Server

Domain controller to read the configuration of the domain from: its DNS name. By default, the domain of the computer.

| Type | Obligatoire | Position | Valeur par défaut | Accepte le pipeline |
|---|---|---|---|---|
| `String` | Non | Nommé | Aucune | Non |

### -Credential

Account to read the domain with, instead of the current identity (Kerberos).

| Type | Obligatoire | Position | Valeur par défaut | Accepte le pipeline |
|---|---|---|---|---|
| `PSCredential` | Non | Nommé | Aucune | Non |

### -UseSsl

LDAPS (port 636): the certificate of the server must be trusted by the system.

| Type | Obligatoire | Position | Valeur par défaut | Accepte le pipeline |
|---|---|---|---|---|
| `SwitchParameter` | Non | Nommé | Aucune | Non |

### -Language

Language of the interface: en-US, or a language of Resources/Strings (fr-FR); by default the language of the session, English when the module has no translation for it.

| Type | Obligatoire | Position | Valeur par défaut | Accepte le pipeline |
|---|---|---|---|---|
| `String` | Non | Nommé | `[cultureinfo]::CurrentUICulture.Name` | Non |

## Exemples

### Exemple 1

```powershell
Show-OADUCAuditLog
```

### Exemple 2

```powershell
Show-OADUCAuditLog -Path \\files\oaduc-audit
```

### Exemple 3

```powershell
# Linux, Samba AD: Kerberos ticket first
kinit administrator@HARDENBOX.LABO
Show-OADUCAuditLog -Server dc.hardenbox.labo
```

## Voir aussi

- [Get-OADUCAuditLog](get-oaducauditlog.md)
- [Toutes les commandes](../commands.md)
