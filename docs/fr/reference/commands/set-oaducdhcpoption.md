# Set-OADUCDhcpOption

Sets an option a DHCP server gives its clients: of the server, of a scope, of a reservation, of a policy; for the clients of a user or vendor class (Windows).

_L'aide de la commande, telle que `Get-Help Set-OADUCDhcpOption -Full` la donne (en anglais)._

## Syntaxe

```powershell
Set-OADUCDhcpOption [-OptionId] <int> [-Value] <string[]> -DhcpServer <OADUCDhcpServer> [-VendorClass <string>] [-UserClass <string>] [-PassThru] [-WhatIf] [-Confirm] [<CommonParameters>]
Set-OADUCDhcpOption [-OptionId] <int> [-Value] <string[]> -Scope <OADUCDhcpScope> [-VendorClass <string>] [-UserClass <string>] [-PassThru] [-WhatIf] [-Confirm] [<CommonParameters>]
Set-OADUCDhcpOption [-OptionId] <int> [-Value] <string[]> -Reservation <OADUCDhcpReservation> [-VendorClass <string>] [-UserClass <string>] [-PassThru] [-WhatIf] [-Confirm] [<CommonParameters>]
Set-OADUCDhcpOption [-OptionId] <int> [-Value] <string[]> -Policy <OADUCDhcpPolicy> [-VendorClass <string>] [-UserClass <string>] [-PassThru] [-WhatIf] [-Confirm] [<CommonParameters>]
```

## Description

The values are checked as the server defines the option (addresses for Router or DNS Servers, a number for a number, true or false, bytes in hexadecimal, the fields of a record), the change asked to the add-ons of the domain, written to the server and to the audit log. The values given replace those the option had there. Windows: the option must be defined on the server (the standard options are; Add-OADUCDhcpOptionDefinition defines others). Kea: the configuration written (config-write); the options of a policy are those of its client class. The lease duration is changed with Set-OADUCDhcpScope -LeaseDuration, that of a policy with Set-OADUCDhcpPolicy -LeaseDuration. ISC dhcpd: its options are those of dhcpd.conf, changed in the file.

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

### -Policy

An option of a policy, given to the clients its conditions choose (Get-OADUCDhcpPolicy).

| Type | Obligatoire | Position | Valeur par défaut | Accepte le pipeline |
|---|---|---|---|---|
| `OADUCDhcpPolicy` | Oui | Nommé | Aucune | Oui |

### -OptionId

The code of the option: 3 (Router), 6 (DNS Servers), 15 (DNS Domain Name), 42 (NTP Servers)...

| Type | Obligatoire | Position | Valeur par défaut | Accepte le pipeline |
|---|---|---|---|---|
| `Int32` | Oui | 1 | `0` | Non |

### -Value

Its values: several addresses for the options that take a list; the fields of a record separated by commas.

| Type | Obligatoire | Position | Valeur par défaut | Accepte le pipeline |
|---|---|---|---|---|
| `String[]` | Oui | 2 | Aucune | Non |

### -VendorClass

Windows: an option of this vendor class (Microsoft Windows 2000 Options...), given to its clients.

| Type | Obligatoire | Position | Valeur par défaut | Accepte le pipeline |
|---|---|---|---|---|
| `String` | Non | Nommé | Aucune | Non |

### -UserClass

Windows: given only to the clients of this user class.

| Type | Obligatoire | Position | Valeur par défaut | Accepte le pipeline |
|---|---|---|---|---|
| `String` | Non | Nommé | Aucune | Non |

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

### Exemple 3

```powershell
$scope | Get-OADUCDhcpPolicy -Name Phones | Set-OADUCDhcpOption -OptionId 66 -Value tftp.contoso.com
```

### Exemple 4

```powershell
$server | Set-OADUCDhcpOption -OptionId 1 -Value 1 -VendorClass 'Microsoft Windows 2000 Options'
```

## Sorties

- `OADUCDhcpOption`

## Voir aussi

- [Remove-OADUCDhcpOption](remove-oaducdhcpoption.md)
- [Toutes les commandes](../commands.md)
