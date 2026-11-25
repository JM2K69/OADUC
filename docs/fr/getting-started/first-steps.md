# Premiers pas

## Commencer par le lanceur

```powershell
Import-Module OADUC
Start-OADUC
```

[Le lanceur](../features/launcher.md) a une tuile pour chaque console d'OADUC : **Utilisateurs et
ordinateurs**, **Paramètres de mot de passe** et le **Journal d'audit**. Un clic ouvre la console sur le domaine de l'ordinateur, dans la langue choisie dans sa liste. Chaque
console est aussi une commande, qui prend les paramètres que la tuile ne donne pas, comme
ci-dessous.

À la première ouverture d'une fenêtre, OADUC télécharge et installe le runtime Avalonia de
l'ordinateur, une fois ([installation](installation.md#le-runtime-avalonia)).

![Le lanceur](../assets/screenshots/01-launcher.fr.png)

## Langue et thème

La liste en haut du lanceur (**English**, **Français**) change aussitôt la langue du lanceur, et
celle des consoles ouvertes ensuite ; **Mode sombre** / **Mode clair** change le thème de toutes
les fenêtres d'OADUC. Les deux sont gardés pour la fois suivante.

```powershell
Start-OADUC -Language fr-FR              # le lanceur et ses consoles en français
Show-OADUCAuditLog -Language fr-FR       # une console seule, en français
```

Sans `-Language`, le lanceur démarre sur la langue choisie la dernière fois, sinon sur la langue de
la session, en anglais quand OADUC n'en a pas de traduction.

## Les utilisateurs et les ordinateurs

La tuile **Utilisateurs et ordinateurs**, ou sa commande, ouvre la console du domaine, comme
Utilisateurs et ordinateurs Active Directory : l'arborescence du domaine, les objets d'un conteneur,
la recherche, les propriétés d'un objet, et les actions dans le menu d'un clic droit : Nouveau,
Réinitialiser le mot de passe, Déplacer, Supprimer, Renommer, Ajouter à un groupe...

```powershell
Show-OADUCUsersAndComputers                              # le domaine de l'ordinateur
Show-OADUCUsersAndComputers -Server dc.hardenbox.labo    # Linux : d'abord un ticket Kerberos (kinit)
```

![La console des utilisateurs et des ordinateurs](../assets/screenshots/05-users-computers.fr.png)

Sur un ordinateur hors domaine, elle affiche le domaine d'exemple d'OADUC, en démonstration : ses
modifications restent en mémoire. Voir [Utilisateurs et ordinateurs](../features/users-and-computers.md).

La tuile **Paramètres de mot de passe** (`Show-OADUCPasswordSettings`) ouvre les stratégies de mot de
passe affinées (PSO) du domaine, comme le Centre d'administration Active Directory : voir
[Paramètres de mot de passe](../features/password-settings.md).

## Le journal d'audit

La tuile **Journal d'audit**, ou sa commande, montre ce que les consoles et les commandes ont
modifié dans le domaine : qui, quand, depuis quel ordinateur, sur quel objet.

```powershell
Show-OADUCAuditLog                                       # le domaine de l'ordinateur
Show-OADUCAuditLog -Server dc.hardenbox.labo             # Linux : d'abord un ticket Kerberos (kinit)
Show-OADUCAuditLog -Path \\fichiers.hardenbox.labo\ad-audit
```

![Le journal d'audit](../assets/screenshots/03-audit-log.fr.png)

La fenêtre lit le domaine une fois affichée, et le dossier du journal dans sa configuration
(`Audit.Path`) : un partage pour toutes les consoles du domaine. Sans lui, le journal est celui de
votre compte seulement, dans votre dossier de données. Voir [le journal
d'audit](../features/audit-log.md) pour le mettre sur un partage.

## Lire le domaine { #lire-le-domaine }

`Get-OADUCDirectory` lit le domaine comme Utilisateurs et ordinateurs Active Directory le montre :
le domaine, ses unités d'organisation, ses conteneurs (`CN=Users`, `CN=Computers`...) et son
domaine intégré (Builtin), avec les droits du compte. Il fonctionne avec les contrôleurs de domaine
Windows et Samba, depuis Windows et Linux.

```powershell
# Linux : d'abord un ticket Kerberos
kinit administrator@HARDENBOX.LABO

$domain = Get-OADUCDirectory -Server dc.hardenbox.labo
$domain | Select-Object DomainName, NetBiosName, Server, ServerType, Account, IsDomainAdministrator, AuditTier
$domain.GetContainers() | Select-Object Name, Kind, DistinguishedName
$domain.FindContainer('CN=Users,DC=hardenbox,DC=labo').CanCreate('user')   # le compte peut-il y créer un utilisateur ?
```

Sans `-Server`, OADUC lit le domaine sur son émulateur PDC, trouvé par l'ordinateur lui-même quand
c'est un contrôleur de domaine, sinon par le domaine de l'ordinateur (Windows, ou `smb.conf` /
`krb5.conf` sous Linux). Donnez le contrôleur de domaine par son nom DNS quand il ne peut pas :
Kerberos demande le nom, pas l'adresse IP.

- `-Credential` le lit avec un autre compte ; sous Linux, avec `-UseSsl` (LDAPS) : un mot de passe
  n'est jamais envoyé en LDAP en clair.
- Les conteneurs montrés seulement dans l'affichage avancé (`CN=System` et ce qu'il contient) ne
  sont pas lus.
- Les objets d'un conteneur sont lus quand on les demande, conteneur par conteneur, jamais tout le
  domaine d'un coup : `Get-OADUCObject` (plus bas).

## Les objets d'un conteneur { #les-objets-dun-conteneur }

`Get-OADUCObject` donne les objets d'un conteneur, comme la liste d'Utilisateurs et ordinateurs
Active Directory les montre, par nom : ses utilisateurs, groupes, ordinateurs (les comptes de
service administrés aussi), contacts et autres objets, sur un niveau. Les conteneurs du conteneur
ne sont pas des objets : l'arborescence du domaine les a, et ils peuvent être passés à la commande
dans le pipeline.

```powershell
Get-OADUCObject -Directory $domain -Container "CN=Users,$($domain.Domain.DistinguishedName)"
Get-OADUCObject -Directory $domain -Container "OU=Domain Controllers,$($domain.Domain.DistinguishedName)" -Type Computer |
    Format-Table Name, DnsHostName, OperatingSystem, IsDomainController
$domain.GetContainers() | Get-OADUCObject -Directory $domain -Type User | Where-Object IsDisabled
```

`Find-OADUCObject` recherche les objets d'un conteneur et de ceux en dessous (le domaine par
défaut) dont le nom, le nom complet, le prénom, le nom de famille ou le compte commence par le texte,
comme Rechercher d'Utilisateurs et ordinateurs Active Directory ; « Alice Martin » trouve le prénom
et le nom de famille ensemble. Les 1000 premiers par défaut (`-First 0` : tous).

```powershell
Find-OADUCObject -Directory $domain -Name 'martin'
Find-OADUCObject -Directory $domain -Name 'adm' -Type Group | Format-Table Name, Scope, DistinguishedName
```

`Get-OADUCObjectProperty` lit tous les attributs d'un objet et donne ses pages, comme les
propriétés d'Utilisateurs et ordinateurs Active Directory les montrent selon son type : Général,
Compte (ses noms d'ouverture de session et ses options), Membre de (son groupe principal compris),
les Membres d'un groupe, Objet... `-Advanced` ajoute la page Attributs : tous les attributs et leurs
valeurs. Dans la console, un double-clic sur un objet, ou **Propriétés** dans le menu de la liste,
les ouvre dans une fenêtre, ses pages listées à gauche. Les noms des pages et des champs sont ceux
de l'aide, en anglais, en PowerShell.

```powershell
$sheet = Get-OADUCObjectProperty -Directory $domain -DistinguishedName "CN=Administrator,CN=Users,$($domain.Domain.DistinguishedName)"
$sheet.Pages.Name
$sheet.GetPage('Account').Fields | Format-Table Label, Value, Checked
$sheet.GetPage('Member Of').Items | Format-Table Name, Folder, IsPrimary
```

`New-OADUCPassword` génère un mot de passe de caractères aléatoires, ou une phrase de passe de mots
anglais ou français (`-Kind Passphrase`), tirés par le générateur aléatoire cryptographique. Chacun
respecte la complexité d'un domaine ; avec `-Directory`, il est au moins aussi long que la stratégie
de mot de passe du domaine le demande, et avec `-AccountName` il ne contient aucune partie des noms
du compte. Les valeurs par défaut sont les paramètres `Password.*` de la
[configuration](../reference/configuration.md#password).

```powershell
New-OADUCPassword
New-OADUCPassword -Kind Passphrase -Language fr-FR
New-OADUCPassword -Directory $domain -AccountName 'amartin', 'Alice Martin' -Count 5
# Aussi long que la stratégie de mot de passe affinée (PSO) du compte le demande
New-OADUCPassword -Directory $domain -Identity 'adm-t0-amartin'
Get-OADUCResultantPasswordPolicy -Directory $domain -Identity 'adm-t0-amartin'
```

Les actions sur un compte modifient le domaine : `Disable-OADUCAccount`, `Enable-OADUCAccount`,
`Unlock-OADUCAccount`, `Set-OADUCAccountPassword` (tapé, ou `-Generate` : donné une fois). Chacune
accepte `-WhatIf` et va dans le [journal d'audit](../features/audit-log.md). Dans la console, elles
sont dans le menu de la liste (clic droit sur un compte).

```powershell
Disable-OADUCAccount -Directory $domain -Identity amartin -WhatIf
Set-OADUCAccountPassword -Directory $domain -Identity amartin -Generate -ChangePasswordAtLogon
```

Chaque objet dit ce qu'il est (`ObjectClass`) et ce dont la liste a besoin : un utilisateur son
compte (`SamAccountName`, `UserPrincipalName`), s'il est désactivé ou verrouillé (`IsDisabled`,
`LockoutTime`), sa dernière connexion (`LastLogon`, jusqu'à deux semaines de retard) ; un groupe son
étendue et son type (`Scope`, `IsSecurity`) ; un ordinateur son système et s'il est contrôleur de
domaine. Les objets gardés pour l'affichage avancé viennent avec `-Advanced`.

Sans domaine, `Import-OADUCDirectory` en lit un dans un fichier JSON, ses modifications gardées en
mémoire : un exemple est livré avec le module.

```powershell
Import-OADUCDirectory -Path (Join-Path (Split-Path (Get-Module OADUC).Path) 'Samples' 'Directory.sample.json')
```

## La configuration du domaine

Lire le domaine lit aussi sa configuration d'OADUC : `Configuration.psd1` dans
`SYSVOL\<domaine>\OADUC`, la même pour toutes les consoles du domaine, écrite par ses
administrateurs seulement. Elle ne contient que les paramètres qu'elle change ; les autres gardent
les valeurs par défaut du module. `Get-OADUCConfiguration` dit où elle est, si elle existe, et les
valeurs utilisées.

```powershell
Get-OADUCConfiguration -Server dc.hardenbox.labo
Get-OADUCConfiguration -Directory $domain | Select-Object -ExpandProperty Configuration
```

Voir [la configuration](../reference/configuration.md).

## En ligne de commande

Tout ce que font les fenêtres est aussi une commande, pour les scripts et les tâches planifiées :

```powershell
$domain = Get-OADUCDirectory -Server dc.hardenbox.labo
Get-OADUCAuditLog -After (Get-Date).AddDays(-7) | Format-Table Time, Account, Action, Target, Check
Invoke-OADUCAuditRetention -Directory $domain -WhatIf
```

Voir [les commandes](../reference/commands.md).
