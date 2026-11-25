# Get-OADUCDefaultPasswordPolicy

The password policy of the domain: what applies to the accounts no PSO applies to.

_L'aide de la commande, telle que `Get-Help Get-OADUCDefaultPasswordPolicy -Full` la donne (en anglais)._

## Syntaxe

```powershell
Get-OADUCDefaultPasswordPolicy [-Server <string>] [-Credential <pscredential>] [-UseSsl] [<CommonParameters>]
Get-OADUCDefaultPasswordPolicy -Directory <OADUCDirectory> [<CommonParameters>]
```

## Description

The password and lockout settings of the domain object (minPwdLength, pwdHistoryLength, pwdProperties, minPwdAge, maxPwdAge, lockoutThreshold, lockoutDuration, lockOutObservationWindow), which the Default Domain Policy GPO sets. A fine-grained password policy (Get-OADUCFineGrainedPasswordPolicy) replaces them for the users it applies to.

A MaxPasswordAge of zero means that the passwords never expire, a LockoutDuration of zero that a locked out account stays locked until an administrator unlocks it.

## Paramètres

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
Get-OADUCDefaultPasswordPolicy
```

## Sorties

- `OADUC.DefaultPasswordPolicy`

## Voir aussi

- [Get-OADUCFineGrainedPasswordPolicy](get-oaducfinegrainedpasswordpolicy.md)
- [Get-OADUCResultantPasswordPolicy](get-oaducresultantpasswordpolicy.md)
- [Toutes les commandes](../commands.md)
