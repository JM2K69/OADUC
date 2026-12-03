# Set-OADUCDhcpOption

Sets an option a DHCP server gives its clients: of the server, of a scope, of a reservation.

_L'aide de la commande, telle que `Get-Help Set-OADUCDhcpOption -Full` la donne (en anglais)._

## Syntaxe

```powershell
Set-OADUCDhcpOption [-OptionId] <int> [-Value] <string[]> -DhcpServer <OADUCDhcpServer> [-PassThru] [-WhatIf] [-Confirm] [<CommonParameters>]
Set-OADUCDhcpOption [-OptionId] <int> [-Value] <string[]> -Scope <OADUCDhcpScope> [-PassThru] [-WhatIf] [-Confirm] [<CommonParameters>]
Set-OADUCDhcpOption [-OptionId] <int> [-Value] <string[]> -Reservation <OADUCDhcpReservation> [-PassThru] [-WhatIf] [-Confirm] [<CommonParameters>]
```

## Description

The values are checked as the option wants them (addresses for Router or DNS Servers, a number for a number), the change asked to the add-ons of the domain, written to the server and to the audit log. The values given replace those the option had at this level. Windows: the option must be defined on the server (the standard options are). Kea: the options it names (OADUC knows their names), the configuration written (config-write). The lease duration is changed with Set-OADUCDhcpScope -LeaseDuration. ISC dhcpd: its options are those of dhcpd.conf, changed in the file.

## Paramètres

### -DhcpServer

An option of the server, for every scope (Get-OADUCDhcpServer).

| Type | Obligatoire | Position | Valeur par défaut | Accepte le pipeline |
|---|---|---|---|---|
| `OADUCDhcpServer` | Oui | Nommé | Aucune | Oui |

### -Scope

An option of a scope (Get-OADUCDhcpScope).

| Type | Obligatoire | Position | Valeur par défaut | Accepte le pipeline |
|---|---|---|---|---|
| `OADUCDhcpScope` | Oui | Nommé | Aucune | Oui |

### -Reservation

An option of a reservation (Get-OADUCDhcpReservation).

| Type | Obligatoire | Position | Valeur par défaut | Accepte le pipeline |
|---|---|---|---|---|
| `OADUCDhcpReservation` | Oui | Nommé | Aucune | Oui |

### -OptionId

The code of the option: 3 (Router), 6 (DNS Servers), 15 (DNS Domain Name), 42 (NTP Servers)...

| Type | Obligatoire | Position | Valeur par défaut | Accepte le pipeline |
|---|---|---|---|---|
| `Int32` | Oui | 1 | `0` | Non |

### -Value

Its values: several addresses for the options that take a list.

| Type | Obligatoire | Position | Valeur par défaut | Accepte le pipeline |
|---|---|---|---|---|
| `String[]` | Oui | 2 | Aucune | Non |

### -PassThru

Gives the option set.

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
$scope | Set-OADUCDhcpOption -OptionId 6 -Value 10.0.0.10, 10.0.0.11
```

### Exemple 2

```powershell
Get-OADUCDhcpServer -ComputerName dhcp1.contoso.com | Set-OADUCDhcpOption -OptionId 15 -Value corp.contoso.com
```

## Sorties

- `OADUCDhcpOption`

## Voir aussi

- [Remove-OADUCDhcpOption](remove-oaducdhcpoption.md)
- [Toutes les commandes](../commands.md)
