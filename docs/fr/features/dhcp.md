# DHCP

`Show-OADUCDhcpManager` (ou la tuile **DHCP** de `Start-OADUC`) ouvre la console des **serveurs
DHCP** du domaine, comme la console *DHCP* de Windows (dhcpmgmt.msc) : leurs étendues, le pool
d'adresses, les baux, les réservations et les options de chacune, pour trois sortes de serveurs,
depuis Windows ou Linux.

```powershell
Show-OADUCDhcpManager                                         # le domaine de l'ordinateur
Show-OADUCDhcpManager -Server dc.hardenbox.labo               # Linux : un ticket Kerberos d'abord (kinit)
Show-OADUCDhcpManager -DhcpServer (Get-OADUCDhcpServer -KeaUri http://kea1:8000/ -KeaCredential (Get-Credential kea-api))
```

## Les serveurs

| Serveur | Lesquels | Comment |
|---|---|---|
| Serveur DHCP de Windows Server | ceux autorisés dans le domaine (`CN=NetServices` de la configuration de la forêt) | son propre RPC ([MS-DHCPM]), avec l'identité de l'utilisateur : `dhcpsapi.dll` sous Windows ; sous Linux le client RPC de Samba (`python3-samba`) avec le ticket Kerberos de l'utilisateur, le port du serveur demandé à son mappeur de points de terminaison (TCP 135), la connexion chiffrée. Ses administrateurs (*Administrateurs DHCP*) le modifient, ses utilisateurs (*Utilisateurs DHCP*) le lisent. |
| Kea | ceux de `Dhcp.Servers` de la [configuration du domaine](../reference/configuration.md#dhcp) | l'API REST de son agent de contrôle : sa configuration lue (`config-get`), un changement vérifié (`config-test`), appliqué (`config-set`) et écrit dans son fichier (`config-write`) ; un changement fait entre-temps par quelqu'un d'autre refusé (l'empreinte de sa configuration). Ses baux avec le hook `lease_cmds`. |
| ISC dhcpd | ceux de `Dhcp.Servers` | ses étendues et options lues dans `dhcpd.conf`, ses baux dans `dhcpd.leases` (sur un partage que les consoles lisent) ; ses réservations ajoutées et supprimées et ses baux libérés par OMAPI (TCP 7911) avec sa clé (HMAC-MD5). `dhcpd.conf` n'est jamais écrit : ses étendues et options se modifient dans le fichier. |

Les secrets ne sont jamais écrits dans la configuration : le mot de passe de l'API de Kea et le
secret de la clé OMAPI sont demandés par la console (**Informations d'identification...** dans le
menu du serveur), gardés pour la session seulement.

## L'arborescence et la liste

L'arborescence : les serveurs, leurs étendues et les **Options de serveur** ; une étendue son **Pool
d'adresses**, ses **Baux d'adresses**, ses **Réservations** (chacune avec ses options) et ses
**Options d'étendue**. Un serveur est lu quand il est sélectionné ; ce qui l'empêche d'être lu est
dit au-dessus de la liste.

![La console DHCP](../assets/screenshots/44-dhcp-console.fr.png)

La liste : ce que contient le nœud sélectionné, ses colonnes celles de son type :

| Nœud | Colonnes |
|---|---|
| Le domaine | les serveurs : leur nom, leur type, leur version, d'où ils sont lus |
| Un serveur | ses étendues : leur nom (`Étendue [10.0.1.0] Paris - Workstations`), leur état (une étendue inactive grisée), leur plage d'adresses, leur description ; et ses options de serveur |
| Une étendue | ses dossiers, et sur la ligne sous son nom son réseau, la durée de ses baux et son état |
| Pool d'adresses | la plage de l'étendue et ses plages d'exclusion |
| Baux d'adresses | l'adresse, le nom, la fin du bail et l'ID unique (l'adresse MAC) de chaque client ; une réservation qu'aucun client ne tient (*Réservation (inactive)*) ; un bail expiré et une adresse refusée (*BAD_ADDRESS*) grisés |
| Réservations | l'adresse, le nom, l'ID unique et la description de chaque réservation |
| Options | les options du serveur, d'une étendue ou d'une réservation : `003 Routeur`, leurs valeurs, leur niveau |

Un double-clic sur un serveur, une étendue, un dossier ou une réservation de la liste l'ouvre ;
**Actualiser** (F5) relit les serveurs, le nœud affiché gardé.

![Les baux d'une étendue](../assets/screenshots/45-dhcp-leases.fr.png)

## Étendues

Un clic droit donne ce qui peut se faire là où l'on clique. Sur un serveur, **Nouvelle étendue...** :
son nom et sa description, sa plage (son réseau d'après l'adresse de début et la longueur du
masque), ses plages d'exclusion (une par ligne), la durée de ses baux, et si elle distribue des
adresses tout de suite. La plage doit être dans le réseau, les exclusions dans la plage ; le réseau
est celui de l'étendue une fois créée.

![Nouvelle étendue](../assets/screenshots/47-dhcp-new-scope.fr.png)

Sur une étendue : **Propriétés** (la même fenêtre, son réseau gardé), **Activer** et **Désactiver**
(une étendue de Windows : une étendue inactive ne distribue pas d'adresse), **Nouvelle
réservation...** et **Supprimer** (l'étendue avec ses réservations, baux et options, après
confirmation). Sur le pool d'adresses, **Nouvelle plage d'exclusion...** : son adresse de début et de
fin (la même adresse pour une seule) ; une plage d'exclusion sélectionnée se supprime, ses adresses
de nouveau distribuées.

## Réservations et baux

**Nouvelle réservation...** sur une étendue ou ses réservations : le nom, l'adresse (dans l'étendue),
l'adresse MAC du client, une description, et sous Windows les clients auxquels elle répond (DHCP,
BOOTP ou les deux). **Ajouter à la réservation** sur un bail en fait une réservation, son adresse, son
nom et son adresse MAC remplis. Sur une réservation : **Configurer les options...**, **Propriétés** et
**Supprimer**. Sur un bail, **Supprimer** : son adresse peut aller à un autre client.

![Un bail devenu réservation](../assets/screenshots/46-dhcp-reservation.fr.png)

## Options

**Configurer les options...** sur les options de serveur, les options d'étendue ou une réservation :
l'option choisie dans la liste des options que les consoles nomment (`003 Routeur`, `006 Serveurs
DNS`, `015 Nom de domaine DNS`, `042 Serveurs NTP`, `066 Nom d'hôte du serveur de démarrage`...), le
type de sa valeur dit (une adresse, un nombre, un texte, un ou plusieurs), ses valeurs une par ligne,
vérifiées comme l'option les veut. L'option d'une réservation prend la place de celle de son
étendue, celle d'une étendue celle du serveur. Sur une option, **Propriétés** et **Supprimer** : les
clients la reçoivent du niveau au-dessus.

![Configurer les options](../assets/screenshots/48-dhcp-options.fr.png)

## Autorisation

Un serveur DHCP de Windows distribue des adresses dans un domaine une fois autorisé dans son Active
Directory : une entrée de `dhcpServers` de `CN=DhcpRoot` et son objet `dHCPClass`, dans
`CN=NetServices,CN=Services` de la configuration de la forêt, que seuls les administrateurs de la
forêt (*Administrateurs de l'entreprise*) écrivent. **Autoriser un serveur DHCP...** sur le domaine
demande son nom DNS et son adresse ; **Annuler l'autorisation** sur un serveur de Windows le retire,
après confirmation.

Chaque changement est d'abord demandé aux add-ons du domaine, puis écrit dans son journal d'audit :
`NewDhcpScope`, `SetDhcpScope`, `RemoveDhcpScope`, `AddDhcpReservation`, `SetDhcpReservation`,
`RemoveDhcpReservation`, `RemoveDhcpLease`, `SetDhcpOption`, `RemoveDhcpOption`,
`AuthorizeDhcpServer`, `UnauthorizeDhcpServer` (ID d'événement 1171-1181). Un serveur hors d'un
domaine (`-DhcpServer`) n'a pas de journal d'audit : ses changements sont écrits dans le journal
d'OADUC seulement.

## Commandes

| Quoi | Commandes |
|---|---|
| Les serveurs | [`Get-OADUCDhcpServer`](../reference/commands/get-oaducdhcpserver.md), [`Register-OADUCDhcpServer`](../reference/commands/register-oaducdhcpserver.md), [`Unregister-OADUCDhcpServer`](../reference/commands/unregister-oaducdhcpserver.md) |
| L'autorisation | [`Get-OADUCDhcpAuthorizedServer`](../reference/commands/get-oaducdhcpauthorizedserver.md), [`Add-OADUCDhcpAuthorizedServer`](../reference/commands/add-oaducdhcpauthorizedserver.md), [`Remove-OADUCDhcpAuthorizedServer`](../reference/commands/remove-oaducdhcpauthorizedserver.md) |
| Les étendues | [`Get-OADUCDhcpScope`](../reference/commands/get-oaducdhcpscope.md), [`New-OADUCDhcpScope`](../reference/commands/new-oaducdhcpscope.md), [`Set-OADUCDhcpScope`](../reference/commands/set-oaducdhcpscope.md), [`Remove-OADUCDhcpScope`](../reference/commands/remove-oaducdhcpscope.md) |
| Les réservations et les baux | [`Get-OADUCDhcpReservation`](../reference/commands/get-oaducdhcpreservation.md), [`Add-OADUCDhcpReservation`](../reference/commands/add-oaducdhcpreservation.md), [`Set-OADUCDhcpReservation`](../reference/commands/set-oaducdhcpreservation.md), [`Remove-OADUCDhcpReservation`](../reference/commands/remove-oaducdhcpreservation.md), [`Get-OADUCDhcpLease`](../reference/commands/get-oaducdhcplease.md), [`Remove-OADUCDhcpLease`](../reference/commands/remove-oaducdhcplease.md) |
| Les options | [`Get-OADUCDhcpOption`](../reference/commands/get-oaducdhcpoption.md), [`Set-OADUCDhcpOption`](../reference/commands/set-oaducdhcpoption.md), [`Remove-OADUCDhcpOption`](../reference/commands/remove-oaducdhcpoption.md) |

```powershell
# Les étendues des serveurs DHCP du domaine
Get-OADUCDhcpServer | Get-OADUCDhcpScope | Format-Table ScopeId, Name, State, StartRange, EndRange

# Une étendue, son routeur, puis les baux de ses imprimantes devenus réservations
$dhcp = Get-OADUCDhcpServer -ComputerName dhcp1.corp.contoso.com
$scope = $dhcp | New-OADUCDhcpScope -ScopeId 10.0.4.0 -PrefixLength 24 -StartRange 10.0.4.50 -EndRange 10.0.4.250 -Name 'Lyon - Workstations'
$scope | Set-OADUCDhcpOption -OptionId 3 -Value 10.0.4.1
$scope | Get-OADUCDhcpLease | Where-Object HostName -Like 'lyo-prn-*' | Add-OADUCDhcpReservation

# Kea et ISC dhcpd dans la configuration du domaine, sans leurs secrets
Register-OADUCDhcpServer -Name 'Kea Lyon' -KeaUri http://kea1.corp.contoso.com:8000/ -UserName kea-api
Register-OADUCDhcpServer -Name 'ISC Lille' -OmapiHost isc1.corp.contoso.com -KeyName omapi_key -ConfigurationPath '\\isc1\dhcp\dhcpd.conf' -LeasesPath '\\isc1\dhcp\dhcpd.leases'
```
