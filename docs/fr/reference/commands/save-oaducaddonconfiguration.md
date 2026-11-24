# Save-OADUCAddOnConfiguration

Writes the settings of an add-on for the domain: AddOns.<name> of the configuration of the domain.

_L'aide de la commande, telle que `Get-Help Save-OADUCAddOnConfiguration -Full` la donne (en anglais)._

## Syntaxe

```powershell
Save-OADUCAddOnConfiguration [-Directory] <OADUCDirectory> [-Name] <string> [-Settings] <hashtable> [-WhatIf] [-Confirm] [<CommonParameters>]
```

## Description

Writes the settings of an add-on of OADUC in the configuration of the domain of -Directory (Configuration.psd1 in SYSVOL\<domain>\OADUC), in AddOns.<Name>: every console of the domain reads them (Get-OADUCAddOnConfiguration). The other settings stay as the domain has them now, those of the other add-ons too: the configuration is read again first, as another console may have changed it.

Only an administrator of the domain writes the configuration. It is written in the audit log, as every configuration saved. $null, or an empty table, removes the settings of the add-on. OADUC keeps the settings as they are: the add-on checks its own before it writes them.

## Paramètres

### -Directory

Directory of the domain (Get-OADUCDirectory), whose configuration is written.

| Type | Obligatoire | Position | Valeur par défaut | Accepte le pipeline |
|---|---|---|---|---|
| `OADUCDirectory` | Oui | 1 | Aucune | Non |

### -Name

The name of the add-on in the configuration: letters and digits (Contoso for OADUC.Contoso).

| Type | Obligatoire | Position | Valeur par défaut | Accepte le pipeline |
|---|---|---|---|---|
| `String` | Oui | 2 | Aucune | Non |

### -Settings

Its settings, a hashtable of values the configuration can hold (texts, numbers, booleans, tables and lists of them); $null removes them.

| Type | Obligatoire | Position | Valeur par défaut | Accepte le pipeline |
|---|---|---|---|---|
| `Hashtable` | Oui | 3 | Aucune | Non |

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
Save-OADUCAddOnConfiguration -Directory (Get-OADUCDirectory) -Name Contoso -Settings @{ Required = $true; Pattern = '^CHG\d{7}$' }
```

### Exemple 2

```powershell
Save-OADUCAddOnConfiguration -Directory (Get-OADUCDirectory) -Name Contoso -Settings $null -WhatIf
```

## Voir aussi

- [Toutes les commandes](../commands.md)
