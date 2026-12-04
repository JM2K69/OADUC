# DHCP

`Show-OADUCDhcpManager` (or the **DHCP** tile of `Start-OADUC`) opens the console of the **DHCP
servers** of the domain, as the *DHCP* console of Windows (dhcpmgmt.msc): their scopes, the address
pool, the leases, the reservations and the options of each one, for three kinds of servers, from
Windows or Linux.

```powershell
Show-OADUCDhcpManager                                         # the domain of the computer
Show-OADUCDhcpManager -Server dc.hardenbox.labo               # Linux: a Kerberos ticket first (kinit)
Show-OADUCDhcpManager -DhcpServer (Get-OADUCDhcpServer -KeaUri http://kea1:8000/ -KeaCredential (Get-Credential kea-api))
```

## The servers

| Server | Which ones | How |
|---|---|---|
| DHCP server of Windows Server | those authorized in the domain (`CN=NetServices` of the configuration of the forest) | its own RPC ([MS-DHCPM]), with the identity of the user: `dhcpsapi.dll` on Windows; on Linux the RPC client of Samba (`python3-samba`) with the Kerberos ticket of the user, the port of the server asked to its endpoint mapper (TCP 135), the connection sealed. Its administrators (*DHCP Administrators*) change it, its users (*DHCP Users*) read it. |
| Kea | those of `Dhcp.Servers` of the [configuration of the domain](../reference/configuration.md#dhcp) | the REST API of its control agent: its configuration read (`config-get`), a change checked (`config-test`), applied (`config-set`) and written to its file (`config-write`); a change made meanwhile by someone else refused (the hash of its configuration). Its leases with the hook `lease_cmds`. |
| ISC dhcpd | those of `Dhcp.Servers` | its scopes and options read in `dhcpd.conf`, its leases in `dhcpd.leases` (on a share the consoles read); its reservations added and deleted and its leases freed over OMAPI (TCP 7911) with its key (HMAC-MD5). `dhcpd.conf` is never written: its scopes and options are changed in the file. |

The secrets are never written to the configuration: the password of the API of Kea and the secret
of the key of OMAPI are asked by the console (**Credentials...** in the menu of the server), kept for
the session only.

## The tree and the list

The tree: the servers, their scopes and **Server Options**; a scope its **Address Pool**, **Address
Leases**, **Reservations** (each with its options) and **Scope Options**. A server is read when it is
selected; what it cannot be read for is said above the list.

![The DHCP console](../assets/screenshots/44-dhcp-console.png)

The list: what the node selected holds, its columns those of its kind:

| Node | Columns |
|---|---|
| The domain | the servers: their name, kind, version, where they are read from |
| A server | its scopes: their name (`Scope [10.0.1.0] Paris - Workstations`), state (an inactive scope greyed), address range, description; and its server options |
| A scope | its folders, and on the line under its name its network, its lease duration and its state |
| Address Pool | the range of the scope and its exclusion ranges |
| Address Leases | the address, name, end of the lease and unique ID (the MAC address) of each client; a reservation no client holds (*Reservation (inactive)*); an expired lease and a declined address (*BAD_ADDRESS*) greyed |
| Reservations | the address, name, unique ID and description of each reservation |
| Options | the options of the server, of a scope or of a reservation: `003 Router`, their values, their level |

A double-click on a server, a scope, a folder or a reservation of the list opens it; **Refresh** (F5)
reads the servers again, the node shown kept.

![The leases of a scope](../assets/screenshots/45-dhcp-leases.png)

## Scopes

A right-click gives what can be done where it is clicked. On a server, **New Scope...**: its name and
description, its range (its network from the start address and the length of the mask), its
exclusion ranges (one a line), its lease duration, and whether it gives addresses at once. The range
must be within the network, the exclusions within the range; the network is the one of the scope
once made.

![New Scope](../assets/screenshots/47-dhcp-new-scope.png)

On a scope: **Properties** (the same window, its network kept), **Activate** and **Deactivate** (a
scope of Windows: an inactive scope gives no address), **New Reservation...** and **Delete** (the
scope with its reservations, leases and options, once confirmed). On the address pool, **New
Exclusion Range...**: its start and end address (the same address for one); an exclusion range
selected is deleted, its addresses given again.

## Reservations and leases

**New Reservation...** on a scope or its reservations: the name, the address (within the scope), the
MAC address of the client, a description, and on Windows the clients it answers (DHCP, BOOTP or
both). **Add to Reservation** on a lease makes it a reservation, its address, name and MAC address
filled in. On a reservation: **Configure Options...**, **Properties** and **Delete**. On a lease,
**Delete**: its address may go to another client.

![A lease made a reservation](../assets/screenshots/46-dhcp-reservation.png)

## Options

**Configure Options...** on the server options, the scope options or a reservation: the option chosen
in the list of the options the consoles name (`003 Router`, `006 DNS Servers`, `015 DNS Domain Name`,
`042 NTP Servers`, `066 Boot Server Host Name`...), the type of its value said (an address, a number,
a text, one or more), its values one a line, checked as the option wants them. The option of a
reservation takes the place of the one of its scope, the one of a scope the one of the server. On an
option, **Properties** and **Delete**: the clients get it from the level above.

![Configure Options](../assets/screenshots/48-dhcp-options.png)

## Authorization

A DHCP server of Windows gives addresses in a domain once authorized in its Active Directory: an
entry of `dhcpServers` of `CN=DhcpRoot` and its `dHCPClass` object, in `CN=NetServices,CN=Services`
of the configuration of the forest, which only the administrators of the forest (*Enterprise
Admins*) write. **Authorize a DHCP Server...** on the domain asks its DNS name and its address;
**Unauthorize** on a server of Windows takes it out, once confirmed.

Each change is asked first to the add-ons of the domain, then written to its audit log:
`NewDhcpScope`, `SetDhcpScope`, `RemoveDhcpScope`, `AddDhcpReservation`, `SetDhcpReservation`,
`RemoveDhcpReservation`, `RemoveDhcpLease`, `SetDhcpOption`, `RemoveDhcpOption`,
`AuthorizeDhcpServer`, `UnauthorizeDhcpServer` (event IDs 1171-1181). A server outside a domain
(`-DhcpServer`) has no audit log: its changes are written to the log of OADUC only.

## Commands

| What | Commands |
|---|---|
| The servers | [`Get-OADUCDhcpServer`](../reference/commands/get-oaducdhcpserver.md), [`Register-OADUCDhcpServer`](../reference/commands/register-oaducdhcpserver.md), [`Unregister-OADUCDhcpServer`](../reference/commands/unregister-oaducdhcpserver.md) |
| The authorization | [`Get-OADUCDhcpAuthorizedServer`](../reference/commands/get-oaducdhcpauthorizedserver.md), [`Add-OADUCDhcpAuthorizedServer`](../reference/commands/add-oaducdhcpauthorizedserver.md), [`Remove-OADUCDhcpAuthorizedServer`](../reference/commands/remove-oaducdhcpauthorizedserver.md) |
| The scopes | [`Get-OADUCDhcpScope`](../reference/commands/get-oaducdhcpscope.md), [`New-OADUCDhcpScope`](../reference/commands/new-oaducdhcpscope.md), [`Set-OADUCDhcpScope`](../reference/commands/set-oaducdhcpscope.md), [`Remove-OADUCDhcpScope`](../reference/commands/remove-oaducdhcpscope.md) |
| The reservations and leases | [`Get-OADUCDhcpReservation`](../reference/commands/get-oaducdhcpreservation.md), [`Add-OADUCDhcpReservation`](../reference/commands/add-oaducdhcpreservation.md), [`Set-OADUCDhcpReservation`](../reference/commands/set-oaducdhcpreservation.md), [`Remove-OADUCDhcpReservation`](../reference/commands/remove-oaducdhcpreservation.md), [`Get-OADUCDhcpLease`](../reference/commands/get-oaducdhcplease.md), [`Remove-OADUCDhcpLease`](../reference/commands/remove-oaducdhcplease.md) |
| The options | [`Get-OADUCDhcpOption`](../reference/commands/get-oaducdhcpoption.md), [`Set-OADUCDhcpOption`](../reference/commands/set-oaducdhcpoption.md), [`Remove-OADUCDhcpOption`](../reference/commands/remove-oaducdhcpoption.md) |

```powershell
# The scopes of the DHCP servers of the domain
Get-OADUCDhcpServer | Get-OADUCDhcpScope | Format-Table ScopeId, Name, State, StartRange, EndRange

# A scope, its router, then the leases of its printers made reservations
$dhcp = Get-OADUCDhcpServer -ComputerName dhcp1.corp.contoso.com
$scope = $dhcp | New-OADUCDhcpScope -ScopeId 10.0.4.0 -PrefixLength 24 -StartRange 10.0.4.50 -EndRange 10.0.4.250 -Name 'Lyon - Workstations'
$scope | Set-OADUCDhcpOption -OptionId 3 -Value 10.0.4.1
$scope | Get-OADUCDhcpLease | Where-Object HostName -Like 'lyo-prn-*' | Add-OADUCDhcpReservation

# Kea and ISC dhcpd in the configuration of the domain, without their secrets
Register-OADUCDhcpServer -Name 'Kea Lyon' -KeaUri http://kea1.corp.contoso.com:8000/ -UserName kea-api
Register-OADUCDhcpServer -Name 'ISC Lille' -OmapiHost isc1.corp.contoso.com -KeyName omapi_key -ConfigurationPath '\\isc1\dhcp\dhcpd.conf' -LeasesPath '\\isc1\dhcp\dhcpd.leases'
```
