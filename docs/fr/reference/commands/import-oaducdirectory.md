# Import-OADUCDirectory

Reads a domain, its organizational units, containers and objects from a JSON description.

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
domainSid            SID of the domain: the SIDs of the objects given by their rid
description          description of the domain
containers           containers below the domain: [ { name (required), kind
(Container, the default, or Builtin), description, advanced,
objects } ]
organizationalUnits  [ { name (required), description, organizationalUnits, objects } ]
objects              the objects of a container: [ { class (required: user, group,
computer or contact), name (required), description, rid or sid,
advanced, and by class:
user: samAccountName, userPrincipalName, displayName, givenName,
surname, mail, disabled, locked, passwordNeverExpires, memberOf;
group: samAccountName, scope (Global, DomainLocal, Universal),
security (true by default), builtin, mail, managedBy, memberOf;
computer: samAccountName, dnsHostName, operatingSystem,
operatingSystemVersion, disabled, domainController, memberOf,
laps: { kind (Windows, the default, or Legacy), account,
password, updated, expiration (ISO 8601 times), encrypted,
history (the passwords kept before: [ { password, updated } ]) };
contact: displayName, givenName, surname, mail, memberOf } ]
passwordPolicy       the password policy of the domain: { minPasswordLength,
passwordHistoryCount, complexityEnabled,
reversibleEncryptionEnabled, minPasswordAgeDays,
maxPasswordAgeDays, lockoutThreshold, lockoutDurationMinutes,
lockoutObservationWindowMinutes }; those of a new domain by default
passwordPolicies     the fine-grained password policies (PSO): [ { name (required),
precedence (required), id, the settings of passwordPolicy,
description, protectedFromAccidentalDeletion, appliesTo (account
names or distinguished names of users and groups) } ]
lapsSchema           the LAPS the schema has: [ Windows, Legacy ]; none by default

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
