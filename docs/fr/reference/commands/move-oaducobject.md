# Move-OADUCObject

Moves an object or a container to another container, as Move of Active Directory Users and Computers.

_L'aide de la commande, telle que `Get-Help Move-OADUCObject -Full` la donne (en anglais)._

## Syntaxe

```powershell
Move-OADUCObject [-Identity] <string> [-TargetPath] <string> [-PassThru] [-Server <string>] [-Credential <pscredential>] [-UseSsl] [-WhatIf] [-Confirm] [<CommonParameters>]
Move-OADUCObject [-Identity] <string> [-TargetPath] <string> -Directory <OADUCDirectory> [-PassThru] [-WhatIf] [-Confirm] [<CommonParameters>]
```

## Description

Moves an object (a user, a group, a computer, a contact) or a container (an organizational unit, with what it holds) to a container of the tree of the domain: its distinguished name changes, the domain controller keeps the links (the groups follow). A container is not moved below itself. Written to the domain controller the domain is read from, then to the audit log; an add-on may refuse it (BeforeChange).

## Paramètres

### -Identity

The object: distinguished name, account name (DOMAIN\name too), user principal name or name; or the objects of Get-OADUCObject or Find-OADUCObject, piped.

| Type | Obligatoire | Position | Valeur par défaut | Accepte le pipeline |
|---|---|---|---|---|
| `String` | Oui | 1 | Aucune | Oui |

### -TargetPath

The distinguished name of the container to move it to.

| Type | Obligatoire | Position | Valeur par défaut | Accepte le pipeline |
|---|---|---|---|---|
| `String` | Oui | 2 | Aucune | Non |

### -PassThru

Gives the object moved.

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
Move-OADUCObject -Identity amartin -TargetPath "OU=Disabled Objects,$($domain.Domain.DistinguishedName)"
```

### Exemple 2

```powershell
# The computers of CN=Computers to the workstations of Paris
Get-OADUCObject -Directory $domain -Container "CN=Computers,$($domain.Domain.DistinguishedName)" -Type Computer |
    Move-OADUCObject -Directory $domain -TargetPath "OU=Workstations,OU=Paris,OU=Sites,$($domain.Domain.DistinguishedName)"
```

## Sorties

- `OADUCObject
OADUCContainer`

## Voir aussi

- [Rename-OADUCObject](rename-oaducobject.md)
- [Toutes les commandes](../commands.md)
