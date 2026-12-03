# Get-OADUCDhcpScope

The scopes of a DHCP server: the IPv4 networks it gives addresses in.

_L'aide de la commande, telle que `Get-Help Get-OADUCDhcpScope -Full` la donne (en anglais)._

## Syntaxe

```powershell
Get-OADUCDhcpScope [[-ScopeId] <string[]>] -DhcpServer <OADUCDhcpServer> [<CommonParameters>]
```

## Description

The scopes read from the server, by their network: the network and its mask, the name and the description, the state (an inactive scope of Windows gives no address), the range of the addresses it gives and those it excludes, the lease duration. Kea: its subnets (the id of each one, SubnetId), the gaps between their pools as exclusions. ISC dhcpd: the subnets of dhcpd.conf and their ranges.

## Paramètres

### -DhcpServer

The DHCP server (Get-OADUCDhcpServer).

| Type | Obligatoire | Position | Valeur par défaut | Accepte le pipeline |
|---|---|---|---|---|
| `OADUCDhcpServer` | Oui | Nommé | Aucune | Oui |

### -ScopeId

Only these scopes, by their network (192.168.250.0); an error for each one the server does not have.

| Type | Obligatoire | Position | Valeur par défaut | Accepte le pipeline |
|---|---|---|---|---|
| `String[]` | Non | 1 | Aucune | Non |

## Exemples

### Exemple 1

```powershell
Get-OADUCDhcpServer -ComputerName dhcp1.contoso.com | Get-OADUCDhcpScope
```

### Exemple 2

```powershell
Get-OADUCDhcpServer -ComputerName dhcp1.contoso.com | Get-OADUCDhcpScope 192.168.250.0
```

### Exemple 3

```powershell
Get-OADUCDhcpServer | Get-OADUCDhcpScope | Format-Table Server, ScopeId, Name, StartRange, EndRange, State
```

## Sorties

- `OADUCDhcpScope`

## Voir aussi

- [New-OADUCDhcpScope](new-oaducdhcpscope.md)
- [Set-OADUCDhcpScope](set-oaducdhcpscope.md)
- [Toutes les commandes](../commands.md)
