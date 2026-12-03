# Show-OADUCConfiguration

Opens the window of the configuration of OADUC for the domain: its settings, changed and saved in SYSVOL, on Windows and Linux.

_L'aide de la commande, telle que `Get-Help Show-OADUCConfiguration -Full` la donne (en anglais)._

## Syntaxe

```powershell
Show-OADUCConfiguration [-Server <string>] [-Credential <pscredential>] [-UseSsl] [-Language <string>] [<CommonParameters>]
Show-OADUCConfiguration -Directory <OADUCDirectory> [-Language <string>] [<CommonParameters>]
```

## Description

The configuration of the domain (Configuration.psd1 in SYSVOL\<domain>\OADUC, read by every console of the domain) in a window, as Get-OADUCConfiguration gives it:

- The list: each setting (Audit, Log, Password, View, Console) with its value, its default
and where the value comes from: Set for the domain, or Default.
- The setting selected: its description and its default; its value in a check box, a list
of its values or a text. Add groups... chooses groups of the domain for a setting that
holds names of groups (the groups of the tiers of the audit log, View.HideUnmanagedFor:
the groups whose members see only what they manage).
- Set the value keeps the value once the whole configuration is checked; Use the default
takes the setting out of the configuration of the domain; Save writes it. Closing with
changes not saved asks once more.

Only the administrators of the domain write its configuration; the other accounts see it. The roles of the delegation are not listed (Show-OADUCDelegation defines them) and are kept as they are, as the settings of the add-ons. The consoles open take the configuration saved when they read the domain again (Refresh).

The domain is read before the window opens (-Server, else the domain of the computer, from its PDC emulator); -Directory gives one already read. When the computer is in no domain and no -Server is given, the sample domain of OADUC is shown, as a demonstration: its changes stay in memory.

Hosted on Avalonia UI under PowerShell 7.4+, as Start-OADUC; the call blocks until the window is closed.

## Paramètres

### -Server

Domain controller to read the domain from: its DNS name. By default, the domain of the computer.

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

### -Directory

The domain (Get-OADUCDirectory, Import-OADUCDirectory), already read.

| Type | Obligatoire | Position | Valeur par défaut | Accepte le pipeline |
|---|---|---|---|---|
| `OADUCDirectory` | Oui | Nommé | Aucune | Non |

### -Language

Language of the interface: en-US, or a language of Resources/Strings (fr-FR); by default the language of the session, English when the module has no translation for it.

| Type | Obligatoire | Position | Valeur par défaut | Accepte le pipeline |
|---|---|---|---|---|
| `String` | Non | Nommé | `[cultureinfo]::CurrentUICulture.Name` | Non |

## Exemples

### Exemple 1

```powershell
Show-OADUCConfiguration
```

### Exemple 2

```powershell
# Linux, Samba AD: a Kerberos ticket of an administrator of the domain first
kinit administrator@HARDENBOX.LABO
Show-OADUCConfiguration -Server dc.hardenbox.labo
```

## Voir aussi

- [Get-OADUCConfiguration](get-oaducconfiguration.md)
- [Start-OADUC](start-oaduc.md)
- [Toutes les commandes](../commands.md)
