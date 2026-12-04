# Get-OADUCDhcpOption

The options a DHCP server gives its clients: of the server (every scope), of a scope, of a reservation, of a policy.

_L'aide de la commande, telle que `Get-Help Get-OADUCDhcpOption -Full` la donne (en anglais)._

## Syntaxe

```powershell
Get-OADUCDhcpOption [-DhcpServer] <OADUCDhcpServer> [-OptionId <int[]>] [-PolicyName <string>] [-VendorClass <string>] [-UserClass <string>] [<CommonParameters>]
Get-OADUCDhcpOption [-Scope] <OADUCDhcpScope> [-OptionId <int[]>] [-PolicyName <string>] [-VendorClass <string>] [-UserClass <string>] [<CommonParameters>]
Get-OADUCDhcpOption [-Reservation] <OADUCDhcpReservation> [-OptionId <int[]>] [-PolicyName <string>] [-VendorClass <string>] [-UserClass <string>] [<CommonParameters>]
Get-OADUCDhcpOption [-Policy] <OADUCDhcpPolicy> [-OptionId <int[]>] [-PolicyName <string>] [-VendorClass <string>] [-UserClass <string>] [<CommonParameters>]
```

## Description

The options set at one level, by their code: their name as the DHCP console of Windows gives it (Router, DNS Servers, DNS Domain Name...), their type and values. A client gets those of its reservation, then of its scope, then of the server. The lease duration is a property of the scope (Get-OADUCDhcpScope), not an option here. Kea: the option-data of the global configuration, of a subnet, of a reservation. ISC dhcpd: the option statements of dhcpd.conf. All the options of the level are given, those of its policies and of the user and vendor classes (Windows) too, as the DHCP console of Windows lists them: -PolicyName, -VendorClass and -UserClass choose among them ('' for none).

## Paramètres

### -DhcpServer

The options of the server (Get-OADUCDhcpServer).

| Type | Obligatoire | Position | Valeur par défaut | Accepte le pipeline |
|---|---|---|---|---|
| `OADUCDhcpServer` | Oui | 1 | Aucune | Oui |

### -Scope

The options of a scope (Get-OADUCDhcpScope).

| Type | Obligatoire | Position | Valeur par défaut | Accepte le pipeline |
|---|---|---|---|---|
| `OADUCDhcpScope` | Oui | 1 | Aucune | Oui |

### -Reservation

The options of a reservation (Get-OADUCDhcpReservation).

| Type | Obligatoire | Position | Valeur par défaut | Accepte le pipeline |
|---|---|---|---|---|
| `OADUCDhcpReservation` | Oui | 1 | Aucune | Oui |

### -Policy

The options of a policy (Get-OADUCDhcpPolicy).

| Type | Obligatoire | Position | Valeur par défaut | Accepte le pipeline |
|---|---|---|---|---|
| `OADUCDhcpPolicy` | Oui | 1 | Aucune | Oui |

### -OptionId

Only these options, by their code: 3 (Router), 6 (DNS Servers), 15 (DNS Domain Name).

| Type | Obligatoire | Position | Valeur par défaut | Accepte le pipeline |
|---|---|---|---|---|
| `Int32[]` | Non | Nommé | Aucune | Non |

### -PolicyName

Only the options of this policy; '': those given to every client.

| Type | Obligatoire | Position | Valeur par défaut | Accepte le pipeline |
|---|---|---|---|---|
| `String` | Non | Nommé | Aucune | Non |

### -VendorClass

Only the options of this vendor class (Windows); '': the standard options.

| Type | Obligatoire | Position | Valeur par défaut | Accepte le pipeline |
|---|---|---|---|---|
| `String` | Non | Nommé | Aucune | Non |

### -UserClass

Only the options of this user class (Windows); '': those of no user class.

| Type | Obligatoire | Position | Valeur par défaut | Accepte le pipeline |
|---|---|---|---|---|
| `String` | Non | Nommé | Aucune | Non |

## Exemples

### Exemple 1

```powershell
Get-OADUCDhcpServer -ComputerName dhcp1.contoso.com | Get-OADUCDhcpOption
```

### Exemple 2

```powershell
$scope | Get-OADUCDhcpOption -OptionId 3, 6
```

### Exemple 3

```powershell
$scope | Get-OADUCDhcpPolicy -Name Phones | Get-OADUCDhcpOption
```

## Sorties

- `OADUCDhcpOption`

## Voir aussi

- [Set-OADUCDhcpOption](set-oaducdhcpoption.md)
- [Toutes les commandes](../commands.md)
