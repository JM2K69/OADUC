# DNS Manager

`Show-OADUCDnsManager` (or the **DNS Manager** tile of `Start-OADUC`) opens the console of the
**DNS** of the domain, as the *DNS Manager* of Windows (dnsmgmt.msc): the zones integrated in Active
Directory and their records, read over LDAP, for Windows and Samba AD domains alike, from Windows or
Linux.

```powershell
Show-OADUCDnsManager                                          # the domain of the computer
Show-OADUCDnsManager -Server dc.hardenbox.labo -Zone hardenbox.labo   # Linux: a Kerberos ticket first (kinit)
```

A zone integrated in Active Directory is a `dnsZone` object of the directory, in one of three
places: the application partition **DomainDnsZones** (replicated to every DNS server of the domain),
**ForestDnsZones** (of the forest: `_msdcs` is there), or `CN=MicrosoftDNS,CN=System` of the domain
(every domain controller of the domain, as Windows 2000 kept them). Each record is a value of the
attribute `dnsRecord` of a `dnsNode` object of the zone, its properties those of `dNSProperty`
([MS-DNSP]). The DNS server of the domain controllers serves them from there: the one of Samba AD
reads the directory at each query; the one of Windows reads it again regularly, every 3 minutes by
default.

## The tree and the list

The tree: the domain, its **Forward Lookup Zones** and **Reverse Lookup Zones**, and the folders of
a zone, read when the zone is selected. A record whose name has several labels
(`_ldap._tcp.Default-First-Site-Name._sites`) shows, as in the DNS Manager, in folders from the
right (`_sites`, `Default-First-Site-Name`, `_tcp`) under its first label (`_ldap`); a name that has
others below it is a folder, its own records in it as *(same as parent folder)*. A reverse zone has
its folders too: the records of `101.1` of `0.10.in-addr.arpa` are in the folder `1`.

![The DNS Manager](../assets/screenshots/30-dns-manager.png)

The list: the zones of the domain or of a group (their type, to which servers they are replicated),
or the folders and records of a zone or of a folder:

| Column | |
|---|---|
| Name | the first label of the record, or *(same as parent folder)* |
| Type | Start of Authority (SOA), Name Server (NS), Host (A), IPv6 Host (AAAA), Alias (CNAME), Mail Exchanger (MX), Service Location (SRV), Pointer (PTR), Text (TXT) |
| Data | as the DNS Manager shows it: `10.0.0.10`, `fs01.corp.contoso.com.`, `[10] mail.contoso.com.`, `[0][100][389] dc01.corp.contoso.com.`, `[214], dc01.corp.contoso.com., hostmaster.corp.contoso.com.` (the serial of the zone, its primary server, its mailbox) |
| Timestamp | when the computer that registered the record last refreshed it (the aging of the zone), or *static* |

The line under the name of a zone says its type, to which DNS servers it is replicated, its dynamic
updates (none, nonsecure and secure, secure only) and the aging of its records (the no-refresh and
refresh intervals). A double-click on a zone or a folder of the list opens it; **Refresh** (F5)
reads the domain again, the zone and the folder shown kept.

![A folder of the zone of the forest](../assets/screenshots/31-dns-manager-folder.png)

The same on the domains of the labs: a Windows Server domain, read from one of its members (its
`DomainDnsZones` and `ForestDnsZones` are folders: their domain controllers are below them), and a
Samba AD domain, read from Linux with a Kerberos ticket.

![The DNS Manager on a Windows domain](../assets/screenshots/32-dns-manager-windows.png)

![The DNS Manager on a Samba AD domain](../assets/screenshots/33-dns-manager-samba.png)

## Commands

| What | Commands |
|---|---|
| The zones | [`Get-OADUCDnsZone`](../reference/commands/get-oaducdnszone.md) |
| The records of a zone | [`Get-OADUCDnsRecord`](../reference/commands/get-oaducdnsrecord.md) |

```powershell
Get-OADUCDnsZone | Format-Table Name, Kind, Partition, DynamicUpdate, AgingEnabled
Get-OADUCDnsZone -Name '_msdcs.*' | Get-OADUCDnsRecord -Type SRV | Format-Table HostName, Data
```
