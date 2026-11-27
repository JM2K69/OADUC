# Get-OADUCRoleAssignment

Who holds which role of the delegation of control, and where: granted, or partial.

_L'aide de la commande, telle que `Get-Help Get-OADUCRoleAssignment -Full` la donne (en anglais)._

## Syntaxe

```powershell
Get-OADUCRoleAssignment [-Role <string[]>] [-Principal <string[]>] [-SearchBase <string>] [-Server <string>] [-Credential <pscredential>] [-UseSsl] [<CommonParameters>]
Get-OADUCRoleAssignment -Directory <OADUCDirectory> [-Role <string[]>] [-Principal <string[]>] [-SearchBase <string>] [<CommonParameters>]
```

## Description

The containers of the domain (or those below -SearchBase) are read: for each account their own entries are set for, each role of the configuration of the domain (Get-OADUCDelegationRole) whose entries are all there (State Granted), or some of them (State Partial, Missing: how many are not): the drift of a container from a role, a role changed since it was granted, an entry removed by hand. Their permissions are read in one search for the containers of a same container.

## Paramètres

### -Role

Only these roles, by their name (wildcards).

| Type | Obligatoire | Position | Valeur par défaut | Accepte le pipeline |
|---|---|---|---|---|
| `String[]` | Non | Nommé | Aucune | Non |

### -Principal

Only the roles of these accounts: their name as the results give it (wildcards), their account name or their SID.

| Type | Obligatoire | Position | Valeur par défaut | Accepte le pipeline |
|---|---|---|---|---|
| `String[]` | Non | Nommé | Aucune | Non |

### -SearchBase

The container to read and those below it: its distinguished name or name. The domain by default.

| Type | Obligatoire | Position | Valeur par défaut | Accepte le pipeline |
|---|---|---|---|---|
| `String` | Non | Nommé | Aucune | Non |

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

## Exemples

### Exemple 1

```powershell
Get-OADUCRoleAssignment | Format-Table Role, Principal, DistinguishedName, State
```

### Exemple 2

```powershell
# The drift: the roles no longer whole
Get-OADUCRoleAssignment -Role 'Helpdesk*' | Where-Object State -EQ 'Partial'
```

## Sorties

- `OADUCRoleAssignment`

## Voir aussi

- [Get-OADUCDelegationRole](get-oaducdelegationrole.md)
- [Toutes les commandes](../commands.md)
