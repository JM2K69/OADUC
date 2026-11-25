# Set-OADUCObject

Changes an object or a container: its protection from accidental deletion.

_L'aide de la commande, telle que `Get-Help Set-OADUCObject -Full` la donne (en anglais)._

## Syntaxe

```powershell
Set-OADUCObject [-Identity] <string> -ProtectedFromAccidentalDeletion <bool> [-PassThru] [-Server <string>] [-Credential <pscredential>] [-UseSsl] [-WhatIf] [-Confirm] [<CommonParameters>]
Set-OADUCObject [-Identity] <string> -ProtectedFromAccidentalDeletion <bool> -Directory <OADUCDirectory> [-PassThru] [-WhatIf] [-Confirm] [<CommonParameters>]
```

## Description

Protects an object or a container from accidental deletion, or no longer, as "Protect object from accidental deletion" of its properties in Active Directory Users and Computers: an explicit ACE denies Everyone to delete it (and the objects of its container). Written to the domain controller the domain is read from, then to the audit log; an add-on may refuse it (BeforeChange).

## Paramètres

### -Identity

The object: distinguished name, account name (DOMAIN\name too), user principal name or name; or the objects of Get-OADUCObject or Find-OADUCObject, piped.

| Type | Obligatoire | Position | Valeur par défaut | Accepte le pipeline |
|---|---|---|---|---|
| `String` | Oui | 1 | Aucune | Oui |

### -ProtectedFromAccidentalDeletion

$true: protected from accidental deletion; $false: no longer.

| Type | Obligatoire | Position | Valeur par défaut | Accepte le pipeline |
|---|---|---|---|---|
| `Boolean` | Oui | Nommé | Aucune | Non |

### -PassThru

Gives the object changed.

| Type | Obligatoire | Position | Valeur par défaut | Accepte le pipeline |
|---|---|---|---|---|
| `SwitchParameter` | Non | Nommé | Aucune | Non |

### -Directory

The domain (Get-OADUCDirectory, Import-OADUCDirectory), already read.

| Type | Obligatoire | Position | Valeur par défaut | Accepte le pipeline |
|---|---|---|---|---|
| `OADUCDirectory` | Oui | Nommé | Aucune | Non |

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

### -WhatIf

| Type | Obligatoire | Position | Valeur par défaut | Accepte le pipeline |
|---|---|---|---|---|
| `SwitchParameter` | Non | Nommé | Aucune | Non |

### -Confirm

| Type | Obligatoire | Position | Valeur par défaut | Accepte le pipeline |
|---|---|---|---|---|
| `SwitchParameter` | Non | Nommé | Aucune | Non |

## Exemples

### Exemple 1

```powershell
Set-OADUCObject -Identity "OU=Staging,$($domain.Domain.DistinguishedName)" -ProtectedFromAccidentalDeletion $false
```

## Sorties

- `OADUCObject
OADUCContainer`

## Voir aussi

- [Remove-OADUCObject](remove-oaducobject.md)
- [Toutes les commandes](../commands.md)
