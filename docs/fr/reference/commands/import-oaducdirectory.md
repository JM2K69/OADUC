# Import-OADUCDirectory

Reads a domain, its organizational units and containers from a JSON description.

_L'aide de la commande, telle que `Get-Help Import-OADUCDirectory -Full` la donne (en anglais)._

## Syntaxe

```powershell
Import-OADUCDirectory [-Path] <string> [<CommonParameters>]
```

## Description

The directory is described in a JSON file instead of being read from Active Directory: for the tests, a demonstration of the consoles, a domain not reachable. Its changes stay in memory.

JSON format:
domain               DNS name of the domain (required)
netBiosName          NetBIOS name of the domain (CORP)
description          description of the domain
containers           containers below the domain: [ { name (required), kind
(Container, the default, or Builtin), description, advanced } ]
organizationalUnits  [ { name (required), description, organizationalUnits } ]

A sample is shipped with the module: Samples/Directory.sample.json.

## Paramètres

### -Path

Path of the JSON file.

| Type | Obligatoire | Position | Valeur par défaut | Accepte le pipeline |
|---|---|---|---|---|
| `String` | Oui | 1 | Aucune | Non |

## Exemples

### Exemple 1

```powershell
Import-OADUCDirectory -Path (Join-Path (Split-Path (Get-Module OADUC).Path) 'Samples' 'Directory.sample.json')
```

## Sorties

- `OADUCDirectory`

## Voir aussi

- [Toutes les commandes](../commands.md)
