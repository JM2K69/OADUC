# Gestionnaire DNS

`Show-OADUCDnsManager` (ou la tuile **Gestionnaire DNS** de `Start-OADUC`) ouvre la console du
**DNS** du domaine, comme le *Gestionnaire DNS* de Windows (dnsmgmt.msc) : les zones intégrées à
Active Directory et leurs enregistrements, lus et écrits en LDAP, pour les domaines Windows et Samba
AD de la même façon, depuis Windows ou Linux.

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

OADUC écrit seulement l'annuaire, jamais par le RPC du serveur DNS : une modification est servie
aussitôt par Samba AD, et par Windows une fois qu'il a relu l'annuaire. La console, ses fenêtres et
les commandes le disent sur un domaine Windows. Sur le labo Windows, une nouvelle zone a été servie
après 81 secondes, une modification de son SOA après 3 minutes, une zone supprimée n'était plus
servie après 6 minutes ; le serveur DNS de Windows incrémente lui-même le numéro de série d'une zone
quand il la charge.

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

## Enregistrements

Un clic droit donne ce qui peut se faire là où l'on clique, comme dans le Gestionnaire DNS : sur une
zone ou un dossier, dans l'arborescence ou à côté des enregistrements de la liste, **Nouvel hôte (A
ou AAAA)...** (**Nouveau pointeur (PTR)...** dans une zone inversée), **Nouvel alias (CNAME)...**,
**Nouveau serveur de messagerie (MX)...** et **Nouveaux autres enregistrements...** (le type choisi :
NS, PTR, SRV, TXT aussi) ; sur les enregistrements cliqués, **Supprimer** et **Propriétés**.

![Nouvel hôte](../assets/screenshots/34-dns-new-host.fr.png)

La fenêtre d'un enregistrement demande ce que son type exige : le nom sous la zone ou le dossier (le
nom complet affiché à mesure qu'il est tapé ; vide, la zone ou le dossier lui-même), l'adresse d'un
hôte, l'hôte d'un alias, un serveur de messagerie et sa priorité, un service (`_ldap._tcp`) avec sa
priorité, son poids et son port, un texte de plusieurs chaînes (une par ligne), sa durée de vie
(TTL), et **Supprimer cet enregistrement lorsqu'il devient obsolète** (l'enregistrement reçoit un
horodatage, le vieillissement de la zone le supprime une fois obsolète ; sinon il est statique).
**Créer un pointeur d'enregistrement PTR associé** ajoute le pointeur d'un hôte à la zone inversée de
son adresse dans le domaine (la plus précise) ; dans les propriétés, **Mettre à jour
l'enregistrement de pointeur (PTR) associé** le déplace avec l'adresse. Le nom d'un enregistrement ne
change plus une fois créé, comme dans le Gestionnaire DNS.

Un enregistrement est écrit comme le serveur DNS de Windows l'écrit ([MS-DNSP] 2.3.2.2) : une valeur
de `dnsRecord` ajoutée au nœud de son nom (le nœud créé, ou ramené s'il avait été supprimé),
remplacée d'un coup quand il change, retirée quand il est supprimé, le nœud de son dernier
enregistrement marqué supprimé (`dNSTombstoned`, un enregistrement de type 0 avec l'heure de la
suppression) pour que la suppression se réplique. Chaque modification incrémente d'abord le numéro
de série de la zone (son SOA), et l'enregistrement le porte. Un enregistrement que le nœud a déjà est
refusé, de même qu'un alias (CNAME) qui partagerait son nom avec un autre enregistrement, ou un
enregistrement sur un alias ; un enregistrement modifié par quelqu'un d'autre entre-temps aussi
(**Actualiser**). Supprimer demande confirmation, pour un hôte s'il faut supprimer aussi son
pointeur ; la source de nom (SOA) n'est pas supprimée : c'est la zone elle-même, ses **Propriétés**
sont celles de la zone.

## Zones

**Nouvelle zone...** sur le domaine ou sur ses zones de recherche directe ou inversée : une zone
principale stockée dans Active Directory, directe (son nom) ou inversée (son ID réseau,
`10.0.2.0/24`, ou un préfixe IPv6 : son nom affiché), l'étendue de sa réplication (vers les serveurs
DNS de la forêt, du domaine, ou vers tous les contrôleurs de domaine du domaine comme Windows 2000
les gardait), ses mises à jour dynamiques (sécurisées uniquement par défaut). Elle est créée avec sa
source de nom (SOA : le contrôleur de domaine comme serveur principal, `hostmaster.<zone>` comme
responsable, le numéro de série 1) et son serveur de noms (NS).

![Les propriétés d'une zone](../assets/screenshots/35-dns-zone-properties.fr.png)

**Propriétés** d'une zone : son type et l'étendue de sa réplication, ses mises à jour dynamiques,
**Nettoyer les enregistrements de ressources obsolètes** et les intervalles de non-actualisation et
d'actualisation de son vieillissement, et sa source de nom (le serveur principal, le responsable, les
intervalles d'actualisation, de nouvelle tentative, d'expiration et la durée de vie minimale : seul
ce qui a changé est écrit, le numéro de série incrémenté) ; ses serveurs de noms sont ses
enregistrements NS. Les autres propriétés de la zone (`dNSProperty`) sont gardées telles quelles.
**Supprimer** une zone la supprime avec ses enregistrements, après confirmation ; la zone du domaine
et `_msdcs` de la forêt sont nécessaires au fonctionnement du domaine : la console les garde, seul
`Remove-OADUCDnsZone -Force` les supprime.

## Sécurité

Les propriétés d'une zone, et celles d'un enregistrement, ont une page **Sécurité**, comme dans le
Gestionnaire DNS : la page des propriétés d'un objet de la console des utilisateurs et ordinateurs
(son propriétaire, son héritage, ses entrées en mots, et le menu d'un clic droit sur la liste :
Ajouter..., Modifier..., Supprimer, Changer le propriétaire..., l'héritage), pour la zone, ou pour le
nœud de l'enregistrement (les autorisations de tous les enregistrements de son nom). Les entrées dont
une zone hérite viennent de sa partition (`DomainDnsZones`, `ForestDnsZones`) : une partition du DNS
n'hérite de rien du domaine. Les commandes des autorisations prennent une zone ou un nœud par son DN :

![La page Sécurité d'une zone](../assets/screenshots/36-dns-zone-security.fr.png)

```powershell
$zone = 'DC=corp.contoso.com,CN=MicrosoftDNS,DC=DomainDnsZones,DC=corp,DC=contoso,DC=com'
Get-OADUCObjectPermission -Identity $zone | Format-Table Principal, Access, AppliesTo, InheritedFrom
Add-OADUCObjectPermission -Identity $zone -Principal 'GG-DNS-Operators' -Rights GenericAll -AppliesTo Descendants -InheritedObjectType dnsNode
```

## Délégation { #delegation }

**Délégation de contrôle...** dans le menu d'une zone, et du domaine (les zones répliquées dans le
domaine : `CN=MicrosoftDNS` de `DomainDnsZones`), ouvre la fenêtre de la délégation de la console des
utilisateurs et ordinateurs avec les seules tâches du DNS, sans les rôles du domaine (ceux de ses
conteneurs) :

| Tâche | Où | Entrées |
|---|---|---|
| Créer, supprimer et gérer les enregistrements de la zone DNS (`ManageDnsRecords`) | une zone | Créer et supprimer des objets `dnsNode` sur la zone, Contrôle total de ses objets `dnsNode` |
| Gérer la zone DNS : ses propriétés et ses enregistrements (`ManageDnsZone`) | une zone | Lecture, Écriture, Créer et supprimer des objets enfants, Supprimer, sur la zone et en dessous (pas ses autorisations) |
| Créer, supprimer et gérer des zones DNS (`ManageDnsZones`) | `CN=MicrosoftDNS` d'une partition | Créer et supprimer des objets `dnsZone`, Contrôle total de ses zones et de leurs nœuds |

![Délégation de contrôle d'une zone](../assets/screenshots/37-dns-delegation.fr.png)

Une tâche du DNS se délègue là où elle agit : les commandes la refusent sur une unité
d'organisation, et une tâche du domaine sur une zone. La console **Délégation et rôles** montre aussi
qui détient quoi sur les zones ([Qui détient quoi](delegation.md#qui-detient-quoi)). Vérifié sur le
labo Samba avec un compte du Tier 1 : refusé pour un enregistrement de la zone de test avant la
délégation ; les enregistrements de la zone délégués, il en ajoute, en modifie et en supprime un (le
serveur DNS y répond), et reste refusé pour les propriétés de la zone. Sur le labo Windows, Windows
lit sur la zone les entrées posées par la tâche.

```powershell
Get-OADUCDnsZone -Name corp.contoso.com | Grant-OADUCDelegation -Principal 'GG-DNS-Operators' -Task ManageDnsRecords
Grant-OADUCDelegation -Identity 'CN=MicrosoftDNS,DC=DomainDnsZones,DC=corp,DC=contoso,DC=com' -Principal 'GG-DNS-Admins' -Task ManageDnsZones
Get-OADUCDelegationTask -Target DnsZone
```

Chaque modification est d'abord soumise aux modules complémentaires, puis écrite dans le journal
d'audit : `AddDnsRecord`, `SetDnsRecord`, `RemoveDnsRecord`, `NewDnsZone`, `SetDnsZone`,
`RemoveDnsZone` (ID d'événement 1161-1166).

## Commandes

| Quoi | Commandes |
|---|---|
| Les zones | [`Get-OADUCDnsZone`](../reference/commands/get-oaducdnszone.md), [`New-OADUCDnsZone`](../reference/commands/new-oaducdnszone.md), [`Set-OADUCDnsZone`](../reference/commands/set-oaducdnszone.md), [`Remove-OADUCDnsZone`](../reference/commands/remove-oaducdnszone.md) |
| Les enregistrements d'une zone | [`Get-OADUCDnsRecord`](../reference/commands/get-oaducdnsrecord.md), [`Add-OADUCDnsRecord`](../reference/commands/add-oaducdnsrecord.md), [`Set-OADUCDnsRecord`](../reference/commands/set-oaducdnsrecord.md), [`Remove-OADUCDnsRecord`](../reference/commands/remove-oaducdnsrecord.md) |

```powershell
Get-OADUCDnsZone | Format-Table Name, Kind, Partition, DynamicUpdate, AgingEnabled
Get-OADUCDnsZone -Name '_msdcs.*' | Get-OADUCDnsRecord -Type SRV | Format-Table HostName, Data

# Un hôte et son pointeur, puis son adresse modifiée, puis supprimé avec son pointeur
Add-OADUCDnsRecord -Zone corp.contoso.com -Name www -Type A -Data 10.0.1.80 -TimeToLive 600 -CreatePtr
Get-OADUCDnsRecord -Zone corp.contoso.com -Name www | Set-OADUCDnsRecord -Data 10.0.1.81 -UpdatePtr
Get-OADUCDnsRecord -Zone corp.contoso.com -Name www | Remove-OADUCDnsRecord -RemovePtr -Confirm:$false

# Un alias, un serveur de messagerie, un emplacement de service, un texte
Add-OADUCDnsRecord -Zone corp.contoso.com -Name intranet -Type CNAME -Data fs01.corp.contoso.com
Add-OADUCDnsRecord -Zone corp.contoso.com -Name '@' -Type MX -Data mail.corp.contoso.com -Preference 10
Add-OADUCDnsRecord -Zone corp.contoso.com -Name _sip._tcp -Type SRV -Data sip.corp.contoso.com -Port 5060
Add-OADUCDnsRecord -Zone corp.contoso.com -Name '@' -Type TXT -Data 'v=spf1 mx -all'

# Une zone inversée, son vieillissement, puis supprimée
New-OADUCDnsZone -NetworkId 10.0.2.0/24
Set-OADUCDnsZone -Zone 2.0.10.in-addr.arpa -AgingEnabled $true -NoRefreshInterval 168 -RefreshInterval 168
Remove-OADUCDnsZone -Zone 2.0.10.in-addr.arpa -Confirm:$false
```
