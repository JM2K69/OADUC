# Référence de la configuration

Chaque réglage, avec sa valeur par défaut, tel que le donne `OADUC/Resources/Configuration.psd1` du
module. La configuration du domaine, `SYSVOL\<domaine>\OADUC\Configuration.psd1` sur le contrôleur de
domaine où le domaine est lu ([SYSVOL](../technical/sysvol.md)), ne contient que ceux qu'elle
change : la même pour toutes les consoles du domaine, écrite par les administrateurs du domaine
seulement. Il n'y a pas de configuration de l'utilisateur. `Get-OADUCConfiguration` montre où elle
est et les valeurs utilisées.

Les deux fichiers sont lus comme des données (`Import-PowerShellDataFile`), jamais exécutés. Une
configuration du domaine illisible, qui contient une valeur fausse ou qui demande une console plus
récente (`Console.MinimumVersion`) est signalée et ignorée : les valeurs par défaut s'appliquent.

## La fenêtre de la configuration { #fenetre-configuration }

La tuile **Configuration** du [lanceur](../features/launcher.md), ou `Show-OADUCConfiguration`,
montre la configuration du domaine : chaque paramètre avec sa valeur, sa valeur par défaut et
l'origine de la valeur (**Défini pour le domaine**, ou **Par défaut**). Le paramètre sélectionné a
sa description et sa valeur dans une case à cocher, une liste de ses valeurs ou un texte :

- **Ajouter des groupes...** choisit des groupes du domaine pour un paramètre qui contient des noms
  de groupes (les tiers du journal d'audit, `View.HideUnmanagedFor`), ajoutés aux noms déjà là ;
- **Définir la valeur** garde la valeur, une fois toute la configuration vérifiée : une valeur
  fausse est signalée sous la liste, pas gardée ;
- **Valeur par défaut** retire le paramètre de la configuration du domaine ;
- **Enregistrer** écrit le fichier dans SYSVOL. Fermer avec des modifications non enregistrées
  demande une fois de plus.

Seuls les administrateurs du domaine l'enregistrent ; les autres comptes la voient. Les rôles
(`Delegation.Roles`, définis par la console [Délégation et rôles](../features/delegation.md)) et
les paramètres des modules complémentaires ne sont pas listés, et sont gardés tels quels. Les
consoles ouvertes prennent la configuration enregistrée quand elles relisent le domaine
(**Actualiser**).

![La configuration du domaine](../assets/screenshots/43-configuration.fr.png)

## Audit

Le [journal d'audit](../features/audit-log.md) : chaque modification que les consoles et les
commandes font dans le domaine, une ligne, ajoutée seulement et chaînée à la précédente.

| Réglage | Par défaut | |
|---|---|---|
| `Audit.Enabled` | `$true` | les modifications sont écrites dans le journal d'audit ; `$false` : elles ne le sont pas (les modifications sont toujours faites) |
| `Audit.Path` | vide | le journal d'audit central, le même pour toutes les consoles : un partage d'un serveur de fichiers (`\\serveur\ad-audit`), pas SYSVOL, préparé par `Initialize-OADUCAuditShare` ; vide : le dossier `Audit` des données du compte (`%LOCALAPPDATA%\OADUC\Audit`, `~/.local/share/OADUC/Audit`), que seule sa console voit |
| `Audit.Tiers.Tier1` | vide | groupes du Tier 1, séparés par des virgules : ils écrivent dans le dossier `Tier1` du journal central et lisent les modifications de leur tier |
| `Audit.Tiers.Tier2` | vide | groupes du Tier 2 : le dossier `Tier2` |
| `Audit.Readers` | vide | groupes qui lisent tous les tiers sans écrire (auditeurs) |
| `Audit.TierReaders.Tier1`, `Audit.TierReaders.Tier2` | vide | groupes qui lisent le dossier d'un tier seulement, sans écrire, jamais celui du Tier 0 : un auditeur d'un tier, le compte d'un service qui ne doit pas lire le Tier 0 |
| `Audit.Purgers` | vide | groupes qui lancent la rétention (`Invoke-OADUCAuditRetention`) : ils lisent tous les tiers, suppriment les fichiers des anciens mois et écrivent les archives, sans être administrateurs du domaine (le groupe d'un gMSA) |
| `Audit.RetentionMonths` | `13` | mois que garde le journal central : `Invoke-OADUCAuditRetention` archive les plus anciens dans `Archive`, puis supprime leurs fichiers ; `0` garde tout |

Le Tier 0, ce sont les administrateurs du domaine (Admins du domaine, Administrateurs de
l'entreprise, Administrateurs) : ils écrivent dans le dossier `Tier0` et lisent tous les tiers. Un
compte d'aucun tier écrit dans `Unassigned`. `Audit.Path` est un chemin complet : un partage
(`\\serveur\partage`, `//serveur/partage` aussi sous Linux) ou un dossier de l'ordinateur. Le
partage du journal d'audit de HGPM peut servir : OADUC y écrit ses propres fichiers
(`...-oaduc.jsonl`).

Les groupes sont des noms du domaine (`sAMAccountName`, avec ou sans `DOMAINE\`), ou des SID (avec
ou sans `*`) ; un [compte bien connu](well-known-accounts.md) que le domaine nomme dans une autre
langue est trouvé par son RID. Un nom ne contient aucun de `" ; | = + * ? < >`. Un nom inconnu du
domaine arrête `Initialize-OADUCAuditShare`, plutôt que d'oublier un rôle dans les droits ; pour le
tier d'un compte, il est ignoré avec un avertissement.

## Log

| Réglage | Par défaut | |
|---|---|---|
| `Log.Level` | `Warning` | ce que garde le journal technique de chaque console (`%LOCALAPPDATA%\OADUC\Logs`, `~/.local/share/OADUC/Logs`, un fichier `oaduc-<aaaa-MM-jj>.log` par jour) : `Error`, `Warning`, `Information` (les commandes qui échouent), `Verbose` (chaque commande) |
| `Log.RetentionDays` | `30` | jours pendant lesquels les fichiers du journal technique sont gardés ; `0` les garde |
| `Log.SystemLog` | `$true` | les modifications du journal d'audit et les erreurs envoyées au journal du système, pour un SIEM : le journal des événements Windows (Application, source OADUC, enregistrée par `Register-OADUCEventSource`) ou syslog/journald (étiquette `oaduc`) |

## Console

| Réglage | Par défaut | |
|---|---|---|
| `Console.MinimumVersion` | vide | version d'OADUC dont une console a besoin au minimum (`0.2.0`) : une console plus ancienne n'utilise pas la configuration du domaine, les valeurs par défaut s'appliquent ; vide : toutes les versions |

Un réglage qu'une console ne connaît pas (ajouté par une version plus récente d'OADUC) est ignoré
avec un avertissement, les autres sont utilisés, et il est gardé quand la configuration est écrite
de nouveau. Mettez d'abord toutes les consoles à jour, puis réglez `Console.MinimumVersion`.

## View

| Réglage | Par défaut | |
|---|---|---|
| `View.ShowUnmanaged` | `$true` | chaque compte voit tout le domaine, comme Utilisateurs et ordinateurs Active Directory : ce qu'il ne gère pas (ses délégations) est grisé, en lecture seule ; `$false` : il ne voit que ce qu'il gère |
| `View.HideUnmanagedFor` | vide | groupes dont les membres ne voient que ce qu'ils gèrent, le reste du domaine masqué, même quand les autres comptes le voient grisé (tiers 1, les groupes auxquels les rôles sont délégués), séparés par des virgules |

La console des utilisateurs et des ordinateurs les lit pour un compte qui n'est pas administrateur
du domaine : ce qu'il gère est lu dans les autorisations (voir
[Ce que le compte gère](../features/users-and-computers.md#ce-que-le-compte-gere)). Le contrôleur
de domaine refuse de toute façon ce que le compte ne peut pas modifier. Un compte qui voit le reste
grisé peut le masquer lui-même, avec **Ce que je gère** dans l'en-tête de la console ; pour un
membre d'un groupe de `View.HideUnmanagedFor`, ou chaque compte avec `View.ShowUnmanaged = $false`,
il est enfoncé et ne peut pas être relâché. Les groupes sont des noms du domaine, comme ceux du
journal d'audit ; un groupe que le domaine ne connaît pas est ignoré. Un administrateur du domaine
voit toujours tout.

```powershell
View = @{
    HideUnmanagedFor = 'AD-Tier1-Admins, GG-Paris-Helpdesk'
}
```

## Password

Les mots de passe qu'OADUC génère : `New-OADUCPassword`, ainsi que la réinitialisation d'un mot de
passe et les nouveaux comptes de la console. Chacun respecte la complexité d'un domaine et a au
moins la longueur minimale de sa stratégie de mot de passe, quels que soient ces paramètres.

| Paramètre | Défaut | |
|---|---|---|
| `Password.Kind` | `Password` | ce qui est généré : `Password`, des caractères aléatoires, ou `Passphrase`, des mots de la langue de l'interface (anglais ou français) avec une majuscule, séparés par des tirets, suivis d'un chiffre |
| `Password.Length` | `16` | caractères d'un mot de passe, de 8 à 256 ; la longueur minimale du domaine quand elle est plus grande |
| `Password.Words` | `6` | mots d'une phrase de passe, de 3 à 20, chacun pris dans une liste de 2048 (11 bits par mot) |
| `Password.Symbols` | `$true` | un mot de passe contient des symboles (`!#%&*+-=?@_`), pas seulement des lettres et des chiffres |
| `Password.ExcludeAmbiguous` | `$true` | les caractères qui se ressemblent sont exclus : `0` et `O`, `1`, `l` et `I` |

## Delegation

| Réglage | Par défaut | |
|---|---|---|
| `Delegation.Roles` | `@()` | les rôles du domaine : une table pour chacun, son `Name`, sa `Description`, ses `Tasks` (les noms de `Get-OADUCDelegationTask`) et ses `Permissions` (comme `Add-OADUCObjectPermission` les décrit, sans `principal` : le compte est celui auquel le rôle est attribué) |

La console [Délégation et rôles](../features/delegation.md) et `New-`, `Set-` et
`Remove-OADUCDelegationRole` les écrivent (un administrateur du domaine), les autres réglages tels
qu'ils sont ; `Grant-OADUCDelegation -Role` les attribue. Un rôle a un nom qu'aucun autre rôle n'a,
une tâche ou une autorisation au moins.

```powershell
Delegation = @{
    Roles = @(
        @{ Name = 'Support'; Description = 'Mots de passe et déverrouillage'; Tasks = @('ResetUserPasswords', 'UnlockUsers')
           Permissions = @(@{ rights = 'ReadProperty', 'WriteProperty'; objectType = 'telephoneNumber'; appliesTo = 'Descendants'; inheritedObjectType = 'user' }) }
        @{ Name = 'Techniciens postes'; Tasks = @('ManageComputers', 'ReadLapsPasswords', 'ExpireLapsPasswords') }
    )
}
```

## Dhcp

| Paramètre | Par défaut | |
|---|---|---|
| `Dhcp.Servers` | `@()` | les serveurs DHCP Kea et ISC dhcpd du domaine, une table pour chacun : son `Name` (affiché par les consoles) et son `Kind`, `Kea` (son `Uri`, l'adresse de l'API REST de son agent de contrôle, et son `UserName` quand l'API en demande un) ou `Isc` (son `Host` et son `Port` pour OMAPI, 7911 par défaut, le `KeyName` de sa clé OMAPI, le `ConfigurationPath` de son `dhcpd.conf` et le `LeasesPath` de son `dhcpd.leases`, sur un partage que les consoles lisent) |

Les serveurs DHCP de Windows n'y sont pas : ce sont ceux autorisés dans le domaine. Les secrets n'y
sont jamais : la console du [DHCP](../features/dhcp.md) demande le mot de passe de l'API de Kea et le
secret de la clé OMAPI, `Get-OADUCDhcpServer` les prend (`-KeaCredential`, `-OmapiKey`), gardés pour
la session seulement ; un paramètre qu'OADUC ne connaît pas est refusé. `Register-OADUCDhcpServer` et
`Unregister-OADUCDhcpServer` les écrivent (un administrateur du domaine), les autres paramètres tels
qu'ils sont.

```powershell
Dhcp = @{
    Servers = @(
        @{ Name = 'Kea Lyon'; Kind = 'Kea'; Uri = 'http://kea1.corp.contoso.com:8000/'; UserName = 'kea-api' }
        @{ Name = 'ISC Lille'; Kind = 'Isc'; Host = 'isc1.corp.contoso.com'; KeyName = 'omapi_key'
           ConfigurationPath = '\\isc1\dhcp\dhcpd.conf'; LeasesPath = '\\isc1\dhcp\dhcpd.leases' }
    )
}
```

## AddOns

Les réglages des [add-ons](../technical/add-ons.md) pour le domaine : une table par add-on, nommée
d'après lui sans `OADUC.` (`Contoso` pour `OADUC.Contoso`), en lettres et chiffres. OADUC les garde
tels quels et chaque add-on vérifie les siens : `Get-OADUCAddOnConfiguration` les lit,
`Save-OADUCAddOnConfiguration` les écrit (un administrateur du domaine), les autres réglages tels
quels.

```powershell
AddOns = @{
    Contoso = @{ Ticket = $true }
}
```

## Exemple

```powershell
# \\dc.hardenbox.labo\SYSVOL\hardenbox.labo\OADUC\Configuration.psd1
@{
    Audit = @{
        Path = '\\files.hardenbox.labo\ad-audit'
        Tiers = @{
            Tier1 = 'AD-Tier1-Admins'
            Tier2 = 'AD-Tier2-Helpdesk, AD-Tier2-Workstations'
        }
        Readers = 'AD-Auditors'
        RetentionMonths = 24
    }
    Log = @{
        Level = 'Information'
    }
}
```
