# Add-OADUCGroupMember

Adds users, groups, computers or contacts to a group, as Add to a group of Active Directory Users and Computers.

_L'aide de la commande, telle que `Get-Help Add-OADUCGroupMember -Full` la donne (en anglais)._

## Syntaxe

```powershell
Add-OADUCGroupMember [-Identity] <string> [-Members] <string[]> [-PassThru] [-Server <string>] [-Credential <pscredential>] [-UseSsl] [-WhatIf] [-Confirm] [<CommonParameters>]
Add-OADUCGroupMember [-Identity] <string> [-Members] <string[]> -Directory <OADUCDirectory> [-PassThru] [-WhatIf] [-Confirm] [<CommonParameters>]
```

## Description

Adds members to a group: those its scope can hold (a global group: users, computers and global groups; a universal group: global and universal groups too; a domain local group: any of them), a group not to itself. Those already members are left as they are. Written to the domain controller the domain is read from, then to the audit log; an add-on may refuse it (BeforeChange).

## Paramètres

### -Identity

The group: distinguished name, account name (DOMAIN\name too) or name; or the groups of Get-OADUCObject or Find-OADUCObject, piped.

| Type | Obligatoire | Position | Valeur par défaut | Accepte le pipeline |
|---|---|---|---|---|
| `String` | Oui | 1 | Aucune | Oui |

### -Members

The members to add: distinguished names, account names or names.

| Type | Obligatoire | Position | Valeur par défaut | Accepte le pipeline |
|---|---|---|---|---|
| `String[]` | Oui | 2 | Aucune | Non |

### -PassThru

Gives the members added.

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
Add-OADUCGroupMember -Identity 'GL-Paris-Share-RW' -Members amartin, bdurand
```

### Exemple 2

```powershell
# Every user of a container in a group
$users = Get-OADUCObject -Directory $domain -Container "OU=Users,OU=Paris,OU=Sites,$($domain.Domain.DistinguishedName)" -Type User
Add-OADUCGroupMember -Directory $domain -Identity 'Paris - All' -Members $users.DistinguishedName
```

## Sorties

- `OADUCObject`

## Voir aussi

- [Remove-OADUCGroupMember](remove-oaducgroupmember.md)
- [Toutes les commandes](../commands.md)
