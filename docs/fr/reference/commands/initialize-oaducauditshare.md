# Initialize-OADUCAuditShare

Prepares the share of the central audit log: a folder per tier, the permissions of the roles.

_L'aide de la commande, telle que `Get-Help Initialize-OADUCAuditShare -Full` la donne (en anglais)._

## Syntaxe

```powershell
Initialize-OADUCAuditShare [-Path <string>] [-Server <string>] [-Credential <pscredential>] [-WhatIf] [-Confirm] [<CommonParameters>]
Initialize-OADUCAuditShare -Directory <OADUCLdapDirectory> [-Path <string>] [-WhatIf] [-Confirm] [<CommonParameters>]
```

## Description

The audit log of a domain is central on a share of a file server (Audit.Path of the configuration of the domain), not in SYSVOL, which is copied to every domain controller. Initialize-OADUCAuditShare makes its folders and adds their permissions to those already there (protected: nothing inherited from the share; the same entry is not doubled), from the roles of the configuration of the domain:

- Tier0: Domain Admins;
- Tier1, Tier2: the groups of Audit.Tiers.Tier1 and Audit.Tiers.Tier2;
- Unassigned: a user of the domain in no tier (Domain Users);
- Archive: the archives of the old months (Invoke-OADUCAuditRetention);
- the readers (Audit.Readers, the auditors) and Tier 0 read every folder;
- the readers of a tier (Audit.TierReaders.Tier1, Audit.TierReaders.Tier2: an auditor of a
tier, the account of a service that must not read Tier 0) read the folder of their tier
only, without writing;
- the accounts of a tier create their own file in the folder of their tier, append to it,
and read the files of their tier, not those of the other tiers; the files already there
are made append-only too;
- the purgers (Audit.Purgers, the group of a gMSA) read every folder, delete the files of
the old months and write the archives, without being administrators of the domain;
nobody else but the administrators deletes a file or changes its permissions;
- SYSTEM, Administrators and Domain Admins have full control.

Run it once by an account that can change the permissions of the share (an administrator of the file server), and again when the groups of the tiers change: the permissions of the new groups are added, the files kept; those of a group taken out of the configuration stay, to remove by hand. The share itself is made first, with share permissions that let the accounts of the domain change files: the NTFS or NT permissions written here decide. The share of the audit log of HGPM can be used: its folders are the same, its permissions stay (Initialize-PSGPOAuditShare adds its own the same way), OADUC writes files of its own, and each retention archives its own files only. On Linux: smbclient's Python bindings (python3-samba) and a Kerberos ticket.

## Paramètres

### -Path

The share: \\server\share (//server/share on Linux too), or a folder in it. Audit.Path of the configuration of the domain by default.

| Type | Obligatoire | Position | Valeur par défaut | Accepte le pipeline |
|---|---|---|---|---|
| `String` | Non | Nommé | Aucune | Non |

### -Directory

The domain (Get-OADUCDirectory), already read: its configuration gives the groups.

| Type | Obligatoire | Position | Valeur par défaut | Accepte le pipeline |
|---|---|---|---|---|
| `OADUCLdapDirectory` | Oui | Nommé | Aucune | Non |

### -Server

Domain controller to read the domain from. By default, the domain of the computer.

| Type | Obligatoire | Position | Valeur par défaut | Accepte le pipeline |
|---|---|---|---|---|
| `String` | Non | Nommé | Aucune | Non |

### -Credential

Account to read the domain with, instead of the current identity.

| Type | Obligatoire | Position | Valeur par défaut | Accepte le pipeline |
|---|---|---|---|---|
| `PSCredential` | Non | Nommé | Aucune | Non |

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
Initialize-OADUCAuditShare -Path \\files\ad-audit -WhatIf
```

### Exemple 2

```powershell
# Linux, Samba AD
kinit administrator@HARDENBOX.LABO
Initialize-OADUCAuditShare -Path //files.hardenbox.labo/ad-audit -Server dc.hardenbox.labo
```

## Sorties

- `OADUC.AuditShareFolder`

## Voir aussi

- [Get-OADUCAuditLog](get-oaducauditlog.md)
- [Toutes les commandes](../commands.md)
