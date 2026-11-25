# Set-OADUCAccountPassword

Resets the password of a user, as Reset Password of Active Directory Users and Computers.

_L'aide de la commande, telle que `Get-Help Set-OADUCAccountPassword -Full` la donne (en anglais)._

## Syntaxe

```powershell
Set-OADUCAccountPassword [-Identity] <string> -NewPassword <securestring> [-ChangePasswordAtLogon] [-Unlock] [-PassThru] [-Directory <OADUCDirectory>] [-Server <string>] [-Credential <pscredential>] [-UseSsl] [-WhatIf] [-Confirm] [<CommonParameters>]
Set-OADUCAccountPassword [-Identity] <string> -Generate [-Kind <string>] [-ChangePasswordAtLogon] [-Unlock] [-Directory <OADUCDirectory>] [-Server <string>] [-Credential <pscredential>] [-UseSsl] [-WhatIf] [-Confirm] [<CommonParameters>]
```

## Description

Gives a user a new password: the one of -NewPassword, or one generated (-Generate, as New-OADUCPassword -Identity: at least as long as the policy of the user asks, its PSO else the policy of the domain). With -ChangePasswordAtLogon, the user must change it at its next logon; with -Unlock, its account is unlocked too. The domain controller checks the password against the policy of the user, and refuses it as a whole.

Written to the domain controller the domain is read from, over an encrypted connection (Kerberos signed and sealed, or -UseSsl), then to the audit log, which says that the password was reset, never the password; an add-on may refuse it (BeforeChange).

With -Generate, the password generated is given in the output (Password), once: give it to the user through a channel of your own.

## Paramètres

### -Identity

The user: distinguished name, account name (DOMAIN\name too), user principal name or name; or an object of Get-OADUCObject or Find-OADUCObject, piped.

| Type | Obligatoire | Position | Valeur par défaut | Accepte le pipeline |
|---|---|---|---|---|
| `String` | Oui | 1 | Aucune | Oui |

### -NewPassword

The new password.

| Type | Obligatoire | Position | Valeur par défaut | Accepte le pipeline |
|---|---|---|---|---|
| `SecureString` | Oui | Nommé | Aucune | Non |

### -Generate

A password generated, as New-OADUCPassword -Identity; -Kind Passphrase for a passphrase.

| Type | Obligatoire | Position | Valeur par défaut | Accepte le pipeline |
|---|---|---|---|---|
| `SwitchParameter` | Oui | Nommé | Aucune | Non |

### -Kind

With -Generate: Password or Passphrase (Password.Kind of the configuration by default).

| Type | Obligatoire | Position | Valeur par défaut | Accepte le pipeline |
|---|---|---|---|---|
| `String` | Non | Nommé | Aucune | Non |

### -ChangePasswordAtLogon

The user must change the password at its next logon.

| Type | Obligatoire | Position | Valeur par défaut | Accepte le pipeline |
|---|---|---|---|---|
| `SwitchParameter` | Non | Nommé | Aucune | Non |

### -Unlock

Unlocks the account too.

| Type | Obligatoire | Position | Valeur par défaut | Accepte le pipeline |
|---|---|---|---|---|
| `SwitchParameter` | Non | Nommé | Aucune | Non |

### -PassThru

Gives the user changed (with -NewPassword).

| Type | Obligatoire | Position | Valeur par défaut | Accepte le pipeline |
|---|---|---|---|---|
| `SwitchParameter` | Non | Nommé | Aucune | Non |

### -Directory

The domain (Get-OADUCDirectory, Import-OADUCDirectory), already read.

| Type | Obligatoire | Position | Valeur par défaut | Accepte le pipeline |
|---|---|---|---|---|
| `OADUCDirectory` | Non | Nommé | Aucune | Non |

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
Set-OADUCAccountPassword -Identity amartin -NewPassword (Read-Host -AsSecureString 'New password') -ChangePasswordAtLogon
```

### Exemple 2

```powershell
# A passphrase generated, the account unlocked: the output says it once
Set-OADUCAccountPassword -Identity amartin -Generate -Kind Passphrase -ChangePasswordAtLogon -Unlock
```

## Sorties

- `OADUC.GeneratedPassword
OADUCUser`

## Voir aussi

- [New-OADUCPassword](new-oaducpassword.md)
- [Unlock-OADUCAccount](unlock-oaducaccount.md)
- [Toutes les commandes](../commands.md)
