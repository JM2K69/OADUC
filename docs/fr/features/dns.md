# Gestionnaire DNS

`Show-OADUCDnsManager` (ou la tuile **Gestionnaire DNS** de `Start-OADUC`) ouvre la console du
**DNS** du domaine, comme le *Gestionnaire DNS* de Windows (dnsmgmt.msc) : les zones intégrées à
Active Directory et leurs enregistrements, lus en LDAP, pour les domaines Windows et Samba AD de la
même façon, depuis Windows ou Linux.

```powershell
Show-OADUCDnsManager                                          # le domaine de l'ordinateur
Show-OADUCDnsManager -Server dc.hardenbox.labo -Zone hardenbox.labo   # Linux : un ticket Kerberos d'abord (kinit)
```

Une zone intégrée à Active Directory est un objet `dnsZone` de l'annuaire, à l'un de trois
endroits : la partition d'application **DomainDnsZones** (répliquée vers tous les serveurs DNS du
domaine), **ForestDnsZones** (de la forêt : `_msdcs` y est), ou `CN=MicrosoftDNS,CN=System` du
domaine (tous les contrôleurs de domaine du domaine, comme Windows 2000 les gardait). Chaque
enregistrement est une valeur de l'attribut `dnsRecord` d'un objet `dnsNode` de la zone, ses
propriétés celles de `dNSProperty` ([MS-DNSP]). Le serveur DNS des contrôleurs de domaine les sert
depuis là : celui de Samba AD lit l'annuaire à chaque requête ; celui de Windows le relit
régulièrement, toutes les 3 minutes par défaut.

## L'arborescence et la liste

L'arborescence : le domaine, ses **zones de recherche directe** et **zones de recherche inversée**,
et les dossiers d'une zone, lus quand la zone est sélectionnée. Un enregistrement dont le nom a
plusieurs étiquettes (`_ldap._tcp.Default-First-Site-Name._sites`) apparaît, comme dans le
Gestionnaire DNS, dans des dossiers en partant de la droite (`_sites`, `Default-First-Site-Name`,
`_tcp`) sous sa première étiquette (`_ldap`) ; un nom qui en a d'autres en dessous est un dossier,
ses propres enregistrements y apparaissent *(identique au dossier parent)*. Une zone inverse a aussi
ses dossiers : les enregistrements de `101.1` de `0.10.in-addr.arpa` sont dans le dossier `1`.

![Le Gestionnaire DNS](../assets/screenshots/30-dns-manager.fr.png)

La liste : les zones du domaine ou d'un groupe (leur type, vers quels serveurs elles sont
répliquées), ou les dossiers et enregistrements d'une zone ou d'un dossier :

| Colonne | |
|---|---|
| Nom | la première étiquette de l'enregistrement, ou *(identique au dossier parent)* |
| Type | Source de nom (SOA), Serveur de noms (NS), Hôte (A), Hôte IPv6 (AAAA), Alias (CNAME), Serveur de messagerie (MX), Emplacement du service (SRV), Pointeur (PTR), Texte (TXT) |
| Données | comme les montre le Gestionnaire DNS : `10.0.0.10`, `fs01.corp.contoso.com.`, `[10] mail.contoso.com.`, `[0][100][389] dc01.corp.contoso.com.`, `[214], dc01.corp.contoso.com., hostmaster.corp.contoso.com.` (le numéro de série de la zone, son serveur principal, sa boîte aux lettres) |
| Horodateur | la dernière fois que l'ordinateur qui a inscrit l'enregistrement l'a actualisé (le vieillissement de la zone), ou *statique* |

La ligne sous le nom d'une zone indique son type, vers quels serveurs DNS elle est répliquée, ses
mises à jour dynamiques (aucune, non sécurisées et sécurisées, sécurisées uniquement) et le
vieillissement de ses enregistrements (les intervalles de non-actualisation et d'actualisation). Un
double-clic sur une zone ou un dossier de la liste l'ouvre ; **Actualiser** (F5) relit le domaine,
la zone et le dossier affichés gardés.

![Un dossier de la zone de la forêt](../assets/screenshots/31-dns-manager-folder.fr.png)

La même chose sur les domaines des labos : un domaine Windows Server, lu depuis l'un de ses membres
(ses `DomainDnsZones` et `ForestDnsZones` sont des dossiers : leurs contrôleurs de domaine sont en
dessous), et un domaine Samba AD, lu depuis Linux avec un ticket Kerberos.

![Le Gestionnaire DNS sur un domaine Windows](../assets/screenshots/32-dns-manager-windows.fr.png)

![Le Gestionnaire DNS sur un domaine Samba AD](../assets/screenshots/33-dns-manager-samba.fr.png)

## Commandes

| Quoi | Commandes |
|---|---|
| Les zones | [`Get-OADUCDnsZone`](../reference/commands/get-oaducdnszone.md) |
| Les enregistrements d'une zone | [`Get-OADUCDnsRecord`](../reference/commands/get-oaducdnsrecord.md) |

```powershell
Get-OADUCDnsZone | Format-Table Name, Kind, Partition, DynamicUpdate, AgingEnabled
Get-OADUCDnsZone -Name '_msdcs.*' | Get-OADUCDnsRecord -Type SRV | Format-Table HostName, Data
```
