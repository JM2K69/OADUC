# Get-OADUCDhcpPolicy

Gets the policies of a DHCP server or of a scope.

_L'aide de la commande, telle que `Get-Help Get-OADUCDhcpPolicy -Full` la donne (en anglais)._

## Syntaxe

```powershell
Get-OADUCDhcpPolicy [-DhcpServer] <OADUCDhcpServer> [-Name <string[]>] [<CommonParameters>]
Get-OADUCDhcpPolicy [-Scope] <OADUCDhcpScope> [-Name <string[]>] [<CommonParameters>]
```

## Description

As the Policies of the DHCP console of Windows show them: the clients the conditions of a policy choose (their vendor or user class, MAC address, client identifier, name, relay agent) get its options, and in a scope the addresses of its ranges. By their processing order. Kea: its client classes, as policies; ISC dhcpd: its classes of dhcpd.conf, read only.

## Paramètres

### -DhcpServer

The policies of the server, for every scope (Get-OADUCDhcpServer).

| Type | Obligatoire | Position | Valeur par défaut | Accepte le pipeline |
|---|---|---|---|---|
| `OADUCDhcpServer` | Oui | 1 | Aucune | Oui |

### -Scope

The policies of a scope (Get-OADUCDhcpScope).

| Type | Obligatoire | Position | Valeur par défaut | Accepte le pipeline |
|---|---|---|---|---|
| `OADUCDhcpScope` | Oui | 1 | Aucune | Oui |

### -Name

Only the policies of these names (wildcards accepted).

| Type | Obligatoire | Position | Valeur par défaut | Accepte le pipeline |
|---|---|---|---|---|
| `String[]` | Non | Nommé | Aucune | Non |

## Exemples

### Exemple 1

```powershell
Get-OADUCDhcpServer -ComputerName dhcp1.contoso.com | Get-OADUCDhcpPolicy
```

### Exemple 2

```powershell
$scope | Get-OADUCDhcpPolicy -Name Phones | Get-OADUCDhcpOption
```

## Sorties

- `OADUCDhcpPolicy`

## Voir aussi

- [New-OADUCDhcpPolicy](new-oaducdhcppolicy.md)
- [Toutes les commandes](../commands.md)
