# Get-OADUCInterfaceLanguage

Gives the language of the interface of the consoles: en-US, or that of a translation of OADUC (fr-FR).

_L'aide de la commande, telle que `Get-Help Get-OADUCInterfaceLanguage -Full` la donne (en anglais)._

## Syntaxe

```powershell
Get-OADUCInterfaceLanguage [-ListAvailable] [<CommonParameters>]
```

## Description

A console shows its texts in the language it was given (-Language), by default the language of the session, when OADUC has a translation for it, in English otherwise. An add-on gives its texts in that language: the message of the error of BeforeChange, which the console shows.

Outside a console, the commands, their messages and their errors stay in English, as those of PowerShell: en-US, unless a console of this process set another language.

-ListAvailable gives the languages OADUC has: en-US, and one per translation.

## Paramètres

### -ListAvailable

Gives the languages OADUC has, instead of the one in use.

| Type | Obligatoire | Position | Valeur par défaut | Accepte le pipeline |
|---|---|---|---|---|
| `SwitchParameter` | Non | Nommé | Aucune | Non |

## Exemples

### Exemple 1

```powershell
Get-OADUCInterfaceLanguage
```

### Exemple 2

```powershell
# In a hook of an add-on: its text in the language of the console.
$Texts = @{ 'en-US' = 'The account has no manager.'; 'fr-FR' = 'Le compte n''a pas de responsable.' }
$Text = $Texts[(Get-OADUCInterfaceLanguage)]
if (-not $Text) { $Text = $Texts['en-US'] }
```

### Exemple 3

```powershell
Get-OADUCInterfaceLanguage -ListAvailable
```

## Sorties

- `System.String`

## Voir aussi

- [Toutes les commandes](../commands.md)
