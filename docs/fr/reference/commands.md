# Commandes

Chaque commande a sa page, son aide avec ses paramètres et ses exemples (en anglais) : cliquez sur
son nom. `Get-Help <commande> -Full` donne la même aide dans PowerShell, et `Get-Help <commande> -Online`
ouvre sa page. Les commandes qui écrivent (les objets et les stratégies de mot de passe du domaine,
la configuration du domaine, le partage et les fichiers du journal d'audit, la source d'événements)
acceptent `-WhatIf` et `-Confirm`.

## Le domaine

| Commande | Fait |
|---|---|
| [`Get-OADUCDirectory`](commands/get-oaducdirectory.md) `[-Server] [-Credential] [-UseSsl] [-Port]` | lit le domaine en LDAP, comme le montre Utilisateurs et ordinateurs Active Directory : ses unités d'organisation, ses conteneurs et son domaine intégré (Builtin), les droits du compte, et la configuration du domaine |
| [`Import-OADUCDirectory`](commands/import-oaducdirectory.md) `-Path` | lit un domaine depuis une description JSON (hors ligne, démonstrations, tests) |
| [`Show-OADUCUsersAndComputers`](commands/show-oaducusersandcomputers.md) `[-Server] [-Credential] [-UseSsl] [-Directory] [-Language]` | ouvre la console des utilisateurs et des ordinateurs, comme Utilisateurs et ordinateurs Active Directory : l'arborescence du domaine, les conteneurs et les objets du conteneur sélectionné, les fonctionnalités avancées, Actualiser |
| [`Get-OADUCObject`](commands/get-oaducobject.md) `[-Container] [-Type] [-Advanced] [-Directory] [-Server] [-Credential] [-UseSsl]` | donne les objets d'un conteneur, comme la liste d'Utilisateurs et ordinateurs Active Directory : ses utilisateurs, groupes, ordinateurs, contacts et autres objets, sur un niveau, lus quand la commande s'exécute |
| [`Find-OADUCObject`](commands/find-oaducobject.md) `[[-Name]] [-SearchBase] [-Type] [-Advanced] [-First] [-Directory] [-Server] [-Credential] [-UseSsl]` | recherche les utilisateurs, groupes, ordinateurs et contacts d'un conteneur et en dessous dont le nom commence par le texte, comme Rechercher d'Utilisateurs et ordinateurs Active Directory (résolution de nom ambiguë), les 1000 premiers par défaut |
| [`Get-OADUCObjectProperty`](commands/get-oaducobjectproperty.md) `[-DistinguishedName] [-Advanced] [-Directory] [-Server] [-Credential] [-UseSsl]` | donne les propriétés d'un objet, comme ses pages de propriétés dans Utilisateurs et ordinateurs Active Directory : Général, Compte, Membre de, Membres, Objet... selon son type, et avec `-Advanced` tous ses attributs |

Sans `-Server`, le domaine est lu sur son émulateur PDC, là où la configuration du domaine est
écrite. Sous Linux, prenez d'abord un ticket Kerberos (`kinit`).

```powershell
$Directory = Get-OADUCDirectory -Server dc.hardenbox.labo
$Directory.Domain.Children | Format-Table Name, Kind, DistinguishedName
Get-OADUCObject -Directory $Directory -Container "CN=Users,$($Directory.Domain.DistinguishedName)"
$Directory.GetContainers() | Get-OADUCObject -Directory $Directory -Type Computer | Format-Table Name, OperatingSystem, IsDisabled
```

## Nouveaux objets

Les objets que Nouveau d'Utilisateurs et ordinateurs Active Directory crée, dans un conteneur
(`-Path`, son nom unique), écrits sur le contrôleur de domaine d'où le domaine est lu, puis dans le
journal d'audit ; un add-on peut les refuser. Un nom déjà présent, un nom de compte déjà utilisé, un
caractère qu'un nom de compte ne peut pas contenir sont refusés avant toute écriture.

| Commande | Fait |
|---|---|
| [`New-OADUCUser`](commands/new-oaducuser.md) `-Name -Path [-GivenName] [-Surname] [-DisplayName] [-SamAccountName] [-UserPrincipalName] [-AccountPassword \| -GeneratePassword [-Kind]] [-ChangePasswordAtLogon] [-PasswordNeverExpires] [-Disabled]` `[-Directory] [-Server] [-Credential] [-UseSsl] [-WhatIf] [-Confirm]` | crée un utilisateur : ses noms d'ouverture de session faits de ses noms par défaut, son mot de passe tapé ou généré (donné une fois), activé quand il en a un ; un mot de passe que la stratégie refuse ne laisse rien |
| [`New-OADUCGroup`](commands/new-oaducgroup.md) `-Name -Path [-SamAccountName] [-GroupScope] [-GroupCategory]` `[-Directory] [-Server] [-Credential] [-UseSsl] [-WhatIf] [-Confirm]` | crée un groupe : Global et Sécurité par défaut |
| [`New-OADUCComputer`](commands/new-oaduccomputer.md) `-Name -Path [-SamAccountName]` `[-Directory] [-Server] [-Credential] [-UseSsl] [-WhatIf] [-Confirm]` | crée le compte d'un ordinateur avant qu'il rejoigne le domaine |
| [`New-OADUCContact`](commands/new-oaduccontact.md) `-Name -Path [-GivenName] [-Surname] [-DisplayName] [-EmailAddress]` `[-Directory] [-Server] [-Credential] [-UseSsl] [-WhatIf] [-Confirm]` | crée un contact : une personne sans compte |
| [`New-OADUCOrganizationalUnit`](commands/new-oaducorganizationalunit.md) `-Name -Path [-Description] [-ProtectedFromAccidentalDeletion]` `[-Directory] [-Server] [-Credential] [-UseSsl] [-WhatIf] [-Confirm]` | crée une unité d'organisation, protégée contre la suppression accidentelle par défaut |

```powershell
$users = "OU=Users,OU=Paris,$($Directory.Domain.DistinguishedName)"
New-OADUCUser -Directory $Directory -Path $users -Name 'Zoe Martin' -GivenName Zoe -Surname Martin -SamAccountName zmartin -GeneratePassword -ChangePasswordAtLogon
New-OADUCGroup -Directory $Directory -Path $users -Name 'GL-Paris-Print' -GroupScope DomainLocal
```

## Renommer, déplacer, supprimer

Renommer, Déplacer et Supprimer d'Utilisateurs et ordinateurs Active Directory, pour un objet ou un
conteneur (`-Identity` : un nom unique, un nom de compte ou un nom, ou les objets du pipeline),
écrits sur le contrôleur de domaine d'où le domaine est lu, puis dans le journal d'audit ; un add-on
peut les refuser. Le contrôleur de domaine garde les liens : les groupes suivent un objet renommé ou
déplacé.

| Commande | Fait |
|---|---|
| [`Rename-OADUCObject`](commands/rename-oaducobject.md) `-Identity -NewName [-PassThru]` `[-Directory] [-Server] [-Credential] [-UseSsl] [-WhatIf] [-Confirm]` | renomme un objet ou un conteneur (son CN ou son OU) |
| [`Move-OADUCObject`](commands/move-oaducobject.md) `-Identity -TargetPath [-PassThru]` `[-Directory] [-Server] [-Credential] [-UseSsl] [-WhatIf] [-Confirm]` | déplace un objet ou un conteneur vers un conteneur de l'arborescence, pas un conteneur sous lui-même |
| [`Remove-OADUCObject`](commands/remove-oaducobject.md) `-Identity [-Recursive]` `[-Directory] [-Server] [-Credential] [-UseSsl] [-WhatIf] [-Confirm]` | supprime un objet ou un conteneur (avec ce qu'il contient : `-Recursive`) ; un objet protégé contre la suppression accidentelle est refusé ; demande confirmation |
| [`Set-OADUCObject`](commands/set-oaducobject.md) `-Identity [-Replace] [-Add] [-Remove] [-Clear] [-ProtectedFromAccidentalDeletion] [-PassThru]` `[-Directory] [-Server] [-Credential] [-UseSsl] [-WhatIf] [-Confirm]` | modifie les attributs d'un objet (valeurs remplacées, ajoutées, retirées, effacées), comme ses propriétés et l'Éditeur d'attributs ; le protège contre la suppression accidentelle, ou plus |

```powershell
Move-OADUCObject -Directory $Directory -Identity amartin -TargetPath "OU=Disabled Objects,$($Directory.Domain.DistinguishedName)"
Set-OADUCObject -Directory $Directory -Identity "OU=Staging,$($Directory.Domain.DistinguishedName)" -ProtectedFromAccidentalDeletion $false
Set-OADUCObject -Directory $Directory -Identity amartin -Replace @{ title = 'Comptable'; department = 'Finance' } -Add @{ otherTelephone = '05 49 00 00 02' } -Clear pager
Remove-OADUCObject -Directory $Directory -Identity "OU=Staging,$($Directory.Domain.DistinguishedName)" -Recursive
```

## Les membres des groupes

Les membres d'un groupe, comme Ajouter à un groupe et les pages Membres et Membre de d'Utilisateurs
et ordinateurs Active Directory les modifient ; les membres (`-Members`) par nom unique, nom de
compte ou nom. Un groupe contient ce que son étendue lui permet : un groupe global des utilisateurs,
des ordinateurs et des groupes globaux ; un groupe universel aussi des groupes globaux et universels ;
un groupe de domaine local tous. Ceux déjà membres, ou plus membres, sont laissés ; un compte n'est
pas retiré de son groupe principal.

| Commande | Fait |
|---|---|
| [`Add-OADUCGroupMember`](commands/add-oaducgroupmember.md) `-Identity -Members [-PassThru]` `[-Directory] [-Server] [-Credential] [-UseSsl] [-WhatIf] [-Confirm]` | ajoute des utilisateurs, groupes, ordinateurs ou contacts à un groupe |
| [`Remove-OADUCGroupMember`](commands/remove-oaducgroupmember.md) `-Identity -Members [-PassThru]` `[-Directory] [-Server] [-Credential] [-UseSsl] [-WhatIf] [-Confirm]` | retire des membres d'un groupe ; demande confirmation |

```powershell
Add-OADUCGroupMember -Directory $Directory -Identity 'GL-Paris-Share-RW' -Members amartin, bdurand
Remove-OADUCGroupMember -Directory $Directory -Identity 'GL-Paris-Share-RW' -Members bdurand -Confirm:$false
```

## Les comptes

Les actions d'Utilisateurs et ordinateurs Active Directory sur un compte, écrites sur le contrôleur
de domaine d'où le domaine est lu, puis dans le journal d'audit ; un add-on peut les refuser.
`-Identity` est un nom unique, un nom de compte (`DOMAINE\nom` aussi), un nom d'utilisateur principal
ou un nom, ou les objets de `Get-OADUCObject` et `Find-OADUCObject`, par le pipeline.

| Commande | Fait |
|---|---|
| [`Disable-OADUCAccount`](commands/disable-oaducaccount.md) `-Identity [-PassThru] [-Directory] [-Server] [-Credential] [-UseSsl] [-WhatIf] [-Confirm]` | désactive un utilisateur ou un ordinateur, comme Désactiver le compte |
| [`Enable-OADUCAccount`](commands/enable-oaducaccount.md) `-Identity [-PassThru] [-Directory] [-Server] [-Credential] [-UseSsl] [-WhatIf] [-Confirm]` | active un utilisateur ou un ordinateur, comme Activer le compte |
| [`Unlock-OADUCAccount`](commands/unlock-oaducaccount.md) `-Identity [-PassThru] [-Directory] [-Server] [-Credential] [-UseSsl] [-WhatIf] [-Confirm]` | déverrouille un utilisateur verrouillé par ses échecs d'ouverture de session |
| [`Set-OADUCAccountPassword`](commands/set-oaducaccountpassword.md) `-Identity -NewPassword \| -Generate [-Kind] [-ChangePasswordAtLogon] [-Unlock] [-PassThru] [-Directory] [-Server] [-Credential] [-UseSsl] [-WhatIf] [-Confirm]` | réinitialise le mot de passe d'un utilisateur, comme Réinitialiser le mot de passe : tapé, ou généré aussi long que sa stratégie (son PSO) le demande et donné une fois ; à changer à la prochaine ouverture de session, le compte déverrouillé |

```powershell
Disable-OADUCAccount -Directory $Directory -Identity amartin
Set-OADUCAccountPassword -Directory $Directory -Identity amartin -Generate -ChangePasswordAtLogon -Unlock
```

## Les mots de passe

| Commande | Fait |
|---|---|
| [`New-OADUCPassword`](commands/new-oaducpassword.md) `[-Kind] [-Length] [-WordCount] [-NoSymbol] [-AccountName] [-Language] [-Count] [-AsSecureString] [-Directory]` | génère un mot de passe de caractères aléatoires ou une phrase de passe de mots (anglais ou français), qui respecte la complexité d'un domaine et la longueur minimale de sa stratégie de mot de passe, sans les noms du compte |
| [`Get-OADUCDefaultPasswordPolicy`](commands/get-oaducdefaultpasswordpolicy.md) `[-Directory] [-Server] [-Credential] [-UseSsl]` | la stratégie de mot de passe du domaine (son objet domaine) : ce qui s'applique aux comptes auxquels aucun PSO ne s'applique |
| [`Get-OADUCResultantPasswordPolicy`](commands/get-oaducresultantpasswordpolicy.md) `-Identity [-Directory] [-Server] [-Credential] [-UseSsl]` | quel PSO s'applique à un utilisateur, et pourquoi pas les autres, comme « Afficher les paramètres de mot de passe résultants » du Centre d'administration Active Directory ; le contrôleur de domaine a le dernier mot (msDS-ResultantPSO) |

Avec `-Identity`, `New-OADUCPassword` donne un mot de passe au moins aussi long que le PSO du compte
le demande : le générateur de la console fait de même pour une réinitialisation ou un nouveau compte.

```powershell
Get-OADUCResultantPasswordPolicy -Directory $Directory -Identity amartin
New-OADUCPassword -Directory $Directory -Identity amartin
```

## Les stratégies de mot de passe affinées

Les objets de paramètres de mot de passe (PSO) du domaine, comme le Centre d'administration Active
Directory les gère : des objets msDS-PasswordSettings de `CN=Password Settings Container,CN=System`,
sur des contrôleurs de domaine Windows comme Samba AD (4.9 et ultérieur). Une modification est écrite
sur le contrôleur de domaine depuis lequel le domaine est lu, puis dans le journal d'audit ; un
add-on peut la refuser. Une valeur n'est modifiée que si le domaine a toujours celle qui a été lue :
un PSO qu'une autre console a modifié entre-temps est refusé. Par défaut, seuls les administrateurs
du domaine lisent et modifient les PSO.

| Commande | Fait |
|---|---|
| [`Show-OADUCPasswordSettings`](commands/show-oaducpasswordsettings.md) `[-Server] [-Credential] [-UseSsl] [-Directory] [-View] [-Identity] [-Language]` | ouvre la console des PSO, comme le Centre d'administration Active Directory : Paramètres de mot de passe (les PSO, Nouveau, Propriétés, Supprimer dans le menu d'un clic droit) et Paramètres de mot de passe résultants |
| [`Get-OADUCFineGrainedPasswordPolicy`](commands/get-oaducfinegrainedpasswordpolicy.md) `[[-Name]] [-Directory] [-Server] [-Credential] [-UseSsl]` | les PSO, par ordre de priorité, avec leurs paramètres et les utilisateurs et groupes auxquels ils s'appliquent directement |
| [`New-OADUCFineGrainedPasswordPolicy`](commands/new-oaducfinegrainedpasswordpolicy.md) `-Name -Precedence [-MinPasswordLength] [-PasswordHistoryCount] [-ComplexityEnabled] [-ReversibleEncryptionEnabled] [-MinPasswordAge] [-MaxPasswordAge] [-LockoutThreshold] [-LockoutDuration] [-LockoutObservationWindow] [-Description] [-ProtectedFromAccidentalDeletion] [-AppliesTo]` `[-Directory] [-Server] [-Credential] [-UseSsl] [-WhatIf] [-Confirm]` | crée un PSO, avec les paramètres du Centre d'administration par défaut (protégé contre la suppression accidentelle) |
| [`Set-OADUCFineGrainedPasswordPolicy`](commands/set-oaducfinegrainedpasswordpolicy.md) `-Name [-NewName] [-Precedence] [-MinPasswordLength] [-PasswordHistoryCount] [-ComplexityEnabled] [-ReversibleEncryptionEnabled] [-MinPasswordAge] [-MaxPasswordAge] [-LockoutThreshold] [-LockoutDuration] [-LockoutObservationWindow] [-Description] [-ProtectedFromAccidentalDeletion]` `[-Directory] [-Server] [-Credential] [-UseSsl] [-WhatIf] [-Confirm]` | modifie, renomme, protège un PSO : seulement les paramètres donnés |
| [`Remove-OADUCFineGrainedPasswordPolicy`](commands/remove-oaducfinegrainedpasswordpolicy.md) `-Name` `[-Directory] [-Server] [-Credential] [-UseSsl] [-WhatIf] [-Confirm]` | supprime un PSO ; un PSO protégé contre la suppression accidentelle est gardé ; demande confirmation |
| [`Add-OADUCFineGrainedPasswordPolicySubject`](commands/add-oaducfinegrainedpasswordpolicysubject.md) `-Name -Subject` `[-Directory] [-Server] [-Credential] [-UseSsl] [-WhatIf] [-Confirm]` | applique un PSO à des utilisateurs et des groupes (S'applique directement à) |
| [`Remove-OADUCFineGrainedPasswordPolicySubject`](commands/remove-oaducfinegrainedpasswordpolicysubject.md) `-Name -Subject` `[-Directory] [-Server] [-Credential] [-UseSsl] [-WhatIf] [-Confirm]` | cesse de l'appliquer |

Une durée est un `TimeSpan` (`180.00:00:00` vaut 180 jours) ; un `MaxPasswordAge` de zéro signifie
que les mots de passe n'expirent jamais, un `LockoutDuration` de zéro que le compte reste verrouillé
jusqu'à ce qu'un administrateur le déverrouille.

```powershell
New-OADUCFineGrainedPasswordPolicy -Directory $Directory -Name 'PSO - Tier 1 Admins' -Precedence 20 -MinPasswordLength 16 -MaxPasswordAge 180.00:00:00 -LockoutThreshold 10 -AppliesTo 'GG-Tier1-Admins'
Set-OADUCFineGrainedPasswordPolicy -Directory $Directory -Name 'PSO - Tier 1 Admins' -MinPasswordLength 18
Add-OADUCFineGrainedPasswordPolicySubject -Directory $Directory -Name 'PSO - Tier 1 Admins' -Subject 'adm-t1-bdurand'
```

## LAPS

Le mot de passe de l'administrateur local des ordinateurs, tel que LAPS le garde dans l'annuaire :
Windows LAPS (`msLAPS-Password`, chiffré dans `msLAPS-EncryptedPassword`) et l'ancien LAPS de
Microsoft (`ms-Mcs-AdmPwd`). Les mots de passe sont des attributs confidentiels : seuls les comptes
qui en ont le droit les lisent, et chaque lecture qui donne un mot de passe va dans le journal
d'audit, jamais le mot de passe. L'expiration d'un ordinateur est lue avec lui (`LapsKind`,
`LapsExpirationTime` de `Get-OADUCObject`).

Un mot de passe chiffré est déchiffré quand le compte fait partie des lecteurs que nomme la stratégie
de Windows LAPS : sous Windows par le système, sous Linux par OADUC avec la clé que donne le contrôleur
de domaine (le service de distribution des clés de groupe, appelé avec les bindings Python de Samba,
`python3-samba`, et le ticket Kerberos de la session). Seuls les contrôleurs de domaine Windows
servent cette clé : un domaine Samba AD n'a pas de mot de passe chiffré.

| Commande | Fait |
|---|---|
| [`Get-OADUCLapsPassword`](commands/get-oaduclapspassword.md) `-Identity [-AsPlainText] [-IncludeHistory]` `[-Directory] [-Server] [-Credential] [-UseSsl]` | le mot de passe LAPS d'ordinateurs : son compte, quand il a été posé, quand il expire, le mot de passe en SecureString (un texte avec `-AsPlainText`), un mot de passe chiffré déchiffré (ou une erreur qui dit pourquoi il ne l'est pas) ; avec `-IncludeHistory` les mots de passe gardés avant lui aussi (Windows LAPS chiffré) |
| [`Set-OADUCLapsPasswordExpiration`](commands/set-oaduclapspasswordexpiration.md) `-Identity [-WhenEffective] [-PassThru]` `[-Directory] [-Server] [-Credential] [-UseSsl]` `[-WhatIf] [-Confirm]` | quand le mot de passe LAPS d'ordinateurs expire : maintenant par défaut, pour que l'ordinateur en pose un nouveau à son prochain cycle |

```powershell
Get-OADUCLapsPassword -Directory $Directory -Identity PAR-WS-001 -AsPlainText
Set-OADUCLapsPasswordExpiration -Directory $Directory -Identity PAR-WS-001
```

## Les autorisations

Qui peut faire quoi sur un objet, comme l'onglet Sécurité d'Utilisateurs et ordinateurs Active
Directory le montre (Paramètres de sécurité avancés) : son propriétaire, s'il hérite des
autorisations de son conteneur, et chaque entrée de sa DACL en mots. Les noms des classes,
attributs, jeux de propriétés, droits étendus et écritures validées sont lus une fois dans le schéma
et les droits étendus de la forêt, comme Utilisateurs et ordinateurs Active Directory les nomme ;
une entrée héritée indique le conteneur d'où elle vient.

Les modifications sont celles des Paramètres de sécurité avancés : une entrée posée sur l'objet
(celles qui refusent d'abord, le contrôleur de domaine recalculant celles dont ses descendants
héritent), un autre propriétaire, l'héritage des autorisations de son conteneur désactivé ou
réactivé. Chacune est d'abord soumise aux add-ons, puis écrite dans le journal d'audit (ID
d'événement 1151-1154), l'entrée en SDDL.

| Commande | Fait |
|---|---|
| [`Get-OADUCObjectSecurity`](commands/get-oaducobjectsecurity.md) `-Identity` `[-Directory] [-Server] [-Credential] [-UseSsl]` | les autorisations d'objets : leur propriétaire, s'ils héritent, leurs entrées (`Permissions`) : le compte, Autoriser ou Refuser, l'accès (Contrôle total, Lecture, Réinitialiser le mot de passe, Créer des objets Utilisateur...), ce à quoi elle s'applique, d'où vient une entrée héritée |
| [`Get-OADUCObjectPermission`](commands/get-oaducobjectpermission.md) `-Identity [-Principal] [-Explicit]` `[-Directory] [-Server] [-Credential] [-UseSsl]` | les entrées des autorisations d'objets : celles de certains comptes (`-Principal`, caractères génériques), celles posées sur l'objet lui-même (`-Explicit`) |
| [`Add-OADUCObjectPermission`](commands/add-oaducobjectpermission.md) `-Identity -Principal -Rights [-Type] [-ObjectType] [-AppliesTo] [-InheritedObjectType] [-PassThru]` `[-Directory] [-Server] [-Credential] [-UseSsl]` `[-WhatIf] [-Confirm]` | une entrée posée sur des objets : un compte autorisé ou refusé des droits, pour une classe, un attribut, un jeu de propriétés, un droit étendu ou une écriture validée, sur l'objet, ses descendants ou ceux d'une classe |
| [`Remove-OADUCObjectPermission`](commands/remove-oaducobjectpermission.md) `-InputObject` ou `-Identity -Principal [-Rights] [-Type] [-ObjectType] [-AppliesTo] [-InheritedObjectType]` `[-Directory] [-Server] [-Credential] [-UseSsl]` `[-WhatIf] [-Confirm]` | des entrées posées sur des objets supprimées : celles passées par `Get-OADUCObjectPermission`, ou celles d'un compte qui correspondent ; jamais une entrée héritée |
| [`Set-OADUCObjectOwner`](commands/set-oaducobjectowner.md) `-Identity -Owner [-PassThru]` `[-Directory] [-Server] [-Credential] [-UseSsl]` `[-WhatIf] [-Confirm]` | un autre propriétaire pour des objets |
| [`Disable-OADUCObjectInheritance`](commands/disable-oaducobjectinheritance.md) `-Identity [-KeepInherited]` `[-Directory] [-Server] [-Credential] [-UseSsl]` `[-WhatIf] [-Confirm]` | les autorisations de leur conteneur ne s'appliquent plus à des objets : celles dont ils héritent gardées comme les leurs (`-KeepInherited`) ou supprimées |
| [`Enable-OADUCObjectInheritance`](commands/enable-oaducobjectinheritance.md) `-Identity` `[-Directory] [-Server] [-Credential] [-UseSsl]` `[-WhatIf] [-Confirm]` | les autorisations de leur conteneur s'appliquent de nouveau à des objets |

```powershell
(Get-OADUCObjectSecurity -Directory $Directory -Identity 'OU=Users,OU=Paris,OU=Sites,DC=corp,DC=contoso,DC=com').Permissions |
    Format-Table Type, Principal, Access, AppliesTo, InheritedFrom
Get-OADUCObjectPermission -Directory $Directory -Identity amartin -Principal 'GG-Paris-Helpdesk'
Add-OADUCObjectPermission -Directory $Directory -Identity 'OU=Users,OU=Lyon,OU=Sites,DC=corp,DC=contoso,DC=com' -Principal 'GG-Paris-Helpdesk' `
    -Rights ControlAccess -ObjectType 'Reset Password' -AppliesTo Descendants -InheritedObjectType user
Get-OADUCObjectPermission -Directory $Directory -Identity 'OU=Users,OU=Lyon,OU=Sites,DC=corp,DC=contoso,DC=com' -Principal 'GG-Paris-Helpdesk' -Explicit |
    Remove-OADUCObjectPermission -Directory $Directory -WhatIf
```

## La délégation de contrôle

Le contrôle d'un conteneur délégué à des utilisateurs ou groupes pour des tâches courantes, comme
l'Assistant Délégation de contrôle d'Utilisateurs et ordinateurs Active Directory : chaque tâche
pose sur le conteneur les entrées que pose l'assistant de Windows ; les tâches de LAPS celles des
attributs de LAPS que le schéma a.

| Commande | Fait |
|---|---|
| [`Get-OADUCDelegationTask`](commands/get-oaducdelegationtask.md) | les tâches : leur nom pour les commandes, leur texte, si elles sont de LAPS ou pour SELF |
| [`Grant-OADUCDelegation`](commands/grant-oaducdelegation.md) `-Identity -Principal [-Task] [-Role] [-PassThru]` `[-Directory] [-Server] [-Credential] [-UseSsl]` `[-WhatIf] [-Confirm]` | le contrôle de conteneurs délégué à des comptes pour des tâches ou des rôles |
| [`Revoke-OADUCDelegation`](commands/revoke-oaducdelegation.md) `-Identity -Principal [-Task] [-Role]` `[-Directory] [-Server] [-Credential] [-UseSsl]` `[-WhatIf] [-Confirm]` | les entrées de tâches ou de rôles reprises à des comptes |
| [`Get-OADUCDelegation`](commands/get-oaducdelegation.md) `-Identity [-Principal]` `[-Directory] [-Server] [-Credential] [-UseSsl]` | les tâches qu'un conteneur délègue, et à qui : accordées, ou partielles |
| [`Show-OADUCDelegation`](commands/show-oaducdelegation.md) `[-Server] [-Credential] [-UseSsl] [-Directory] [-View] [-Language]` | ouvre la console de la délégation : les rôles du domaine (Nouveau rôle, Modifier le rôle, Supprimer le rôle, Déléguer ce rôle) et qui détient quoi (Attribuer de nouveau les entrées manquantes, Retirer, Délégation de contrôle) |

```powershell
Grant-OADUCDelegation -Directory $Directory -Identity 'OU=Users,OU=Lyon,OU=Sites,DC=corp,DC=contoso,DC=com' -Principal 'GG-Paris-Helpdesk' -Task ResetUserPasswords, UnlockUsers
Get-OADUCDelegation -Directory $Directory -Identity 'OU=Users,OU=Lyon,OU=Sites,DC=corp,DC=contoso,DC=com'
```

### Les rôles

Un rôle, ce sont des tâches de l'assistant et des autorisations propres sous un nom, défini une fois
pour le domaine dans sa configuration (`Delegation.Roles`, la même pour chaque console), puis
attribué à des comptes sur des conteneurs. Les rôles que donnent les conteneurs sont relus dans
leurs entrées : un rôle dont toutes les entrées sont là est attribué ; un rôle dont une partie
seulement est là est partiel, c'est la dérive par rapport au rôle (modifié depuis qu'il a été
attribué, ou une entrée supprimée à la main).

| Commande | Fait |
|---|---|
| [`Get-OADUCDelegationRole`](commands/get-oaducdelegationrole.md) `[-Name]` `[-Directory] [-Server] [-Credential] [-UseSsl]` | les rôles du domaine : leur nom, leur description, leurs tâches et leurs autorisations propres |
| [`New-OADUCDelegationRole`](commands/new-oaducdelegationrole.md) `-Name [-Description] [-Task] [-Permission] [-PassThru]` `[-Directory] [-Server] [-Credential] [-UseSsl]` `[-WhatIf] [-Confirm]` | un rôle défini dans la configuration du domaine |
| [`Set-OADUCDelegationRole`](commands/set-oaducdelegationrole.md) `-Name [-NewName] [-Description] [-Task] [-Permission] [-PassThru]` `[-Directory] [-Server] [-Credential] [-UseSsl]` `[-WhatIf] [-Confirm]` | un rôle modifié ou renommé |
| [`Remove-OADUCDelegationRole`](commands/remove-oaducdelegationrole.md) `-Name` `[-Directory] [-Server] [-Credential] [-UseSsl]` `[-WhatIf] [-Confirm]` | un rôle supprimé de la configuration ; les conteneurs gardent ses entrées |
| [`Get-OADUCRoleAssignment`](commands/get-oaducroleassignment.md) `[-Role] [-Principal] [-SearchBase]` `[-Directory] [-Server] [-Credential] [-UseSsl]` | qui détient quel rôle, sur quel conteneur : attribué, ou partiel et combien d'entrées manquent |

```powershell
New-OADUCDelegationRole -Name 'Support' -Description 'Mots de passe et déverrouillage' -Task ResetUserPasswords, UnlockUsers
Grant-OADUCDelegation -Identity 'OU=Users,OU=Lyon,OU=Sites,DC=corp,DC=contoso,DC=com' -Principal 'GG-Lyon-Helpdesk' -Role 'Support'
Get-OADUCRoleAssignment | Where-Object State -EQ 'Partial'
```

## DNS

Les zones intégrées à Active Directory et leurs enregistrements, lus en LDAP pour les domaines
Windows et Samba AD de la même façon : les zones des partitions DomainDnsZones et ForestDnsZones et
de `CN=MicrosoftDNS,CN=System`, les valeurs de `dnsRecord` de leurs nœuds ([MS-DNSP]). Écrits en LDAP
comme le serveur DNS les écrit : le numéro de série de la zone incrémenté à chaque changement, le nœud
d'un dernier enregistrement supprimé marqué supprimé (tombstone). Le serveur DNS de Samba AD répond
aussitôt ; celui de Windows quand il relit l'annuaire (toutes les 3 minutes par défaut) : un
avertissement le dit.

| Commande | Fait |
|---|---|
| [`Get-OADUCDnsZone`](commands/get-oaducdnszone.md) `[-Name] [-All]` `[-Directory] [-Server] [-Credential] [-UseSsl]` | les zones : directes et inverses, où elles sont, leur type, leurs mises à jour dynamiques, le vieillissement de leurs enregistrements ; les indications de racine et les points d'approbation avec `-All` |
| [`Get-OADUCDnsRecord`](commands/get-oaducdnsrecord.md) `-Zone [-Name] [-Type]` `[-Directory] [-Server] [-Credential] [-UseSsl]` | les enregistrements d'une zone : leur nom, leur type, leurs données comme les montre la console DNS, leur TTL, leur horodatage (aucun : statique) |
| [`Add-OADUCDnsRecord`](commands/add-oaducdnsrecord.md) `-Zone -Name -Type -Data [-Preference] [-Priority] [-Weight] [-Port] [-TimeToLive] [-AgeRecord] [-CreatePtr] [-PassThru]` `[-Directory] [-Server] [-Credential] [-UseSsl]` | ajoute un enregistrement : hôte (A, AAAA) et son pointeur, alias (CNAME), serveur de messagerie (MX), emplacement de service (SRV), texte (TXT), pointeur (PTR), serveur de noms (NS) ; un enregistrement déjà là, ou un alias qui partagerait son nom, refusé |
| [`Set-OADUCDnsRecord`](commands/set-oaducdnsrecord.md) `-Record [-Data] [-Preference] [-Priority] [-Weight] [-Port] [-TimeToLive] [-AgeRecord] [-UpdatePtr] [-PassThru]` `[-Directory] [-Server] [-Credential] [-UseSsl]` | modifie un enregistrement d'un coup : seul ce qui est donné change ; le pointeur d'un hôte suit son adresse |
| [`Remove-OADUCDnsRecord`](commands/remove-oaducdnsrecord.md) `-Record [-RemovePtr]` `[-Directory] [-Server] [-Credential] [-UseSsl]` | supprime un enregistrement, et le pointeur d'un hôte |
| [`New-OADUCDnsZone`](commands/new-oaducdnszone.md) `[-Name] [-NetworkId] [-Partition] [-DynamicUpdate] [-PrimaryServer] [-PassThru]` `[-Directory] [-Server] [-Credential] [-UseSsl]` | crée une zone principale intégrée à Active Directory, directe ou inverse (par son réseau), avec son SOA et son NS |
| [`Set-OADUCDnsZone`](commands/set-oaducdnszone.md) `-Zone [-DynamicUpdate] [-AgingEnabled] [-NoRefreshInterval] [-RefreshInterval] [-PrimaryServer] [-ResponsiblePerson] [-Refresh] [-Retry] [-Expire] [-MinimumTimeToLive] [-PassThru]` `[-Directory] [-Server] [-Credential] [-UseSsl]` | modifie les propriétés d'une zone : ses mises à jour dynamiques, le vieillissement de ses enregistrements, son SOA |
| [`Remove-OADUCDnsZone`](commands/remove-oaducdnszone.md) `-Zone [-Force]` `[-Directory] [-Server] [-Credential] [-UseSsl]` | supprime une zone avec ses enregistrements ; la zone du domaine et `_msdcs` seulement avec `-Force` |
| [`Show-OADUCDnsManager`](commands/show-oaducdnsmanager.md) `[-Server] [-Credential] [-UseSsl] [-Directory] [-Zone] [-Language]` | ouvre la console du DNS, comme le Gestionnaire DNS : l'arborescence des zones et de leurs dossiers, les enregistrements du nœud sélectionné |

```powershell
Get-OADUCDnsZone | Format-Table Name, Kind, Partition, DynamicUpdate, AgingEnabled
Get-OADUCDnsRecord -Zone corp.contoso.com -Type A, AAAA | Format-Table HostName, Data, TimeStamp
Add-OADUCDnsRecord -Zone corp.contoso.com -Name www -Type A -Data 10.0.1.80 -CreatePtr
Get-OADUCDnsRecord -Zone corp.contoso.com -Name www | Set-OADUCDnsRecord -Data 10.0.1.81 -UpdatePtr
New-OADUCDnsZone -NetworkId 10.0.2.0/24
Set-OADUCDnsZone -Zone corp.contoso.com -AgingEnabled $true -NoRefreshInterval 168 -RefreshInterval 168
```

## DHCP

Les serveurs DHCP du domaine et de son réseau, comme la console DHCP de Windows les montre : leurs
étendues, la plage et les exclusions de chacune, ses réservations, ses baux, et les options du
serveur, d'une étendue, d'une réservation. Trois serveurs : le serveur DHCP de Windows Server par son
propre RPC ([MS-DHCPM] : dhcpsapi.dll sous Windows, le client RPC de Samba sous Linux, avec
l'identité de l'utilisateur), Kea par l'API REST de son agent de contrôle, ISC dhcpd par OMAPI et ses
fichiers (ses étendues et options lues dans `dhcpd.conf`, jamais écrit). Les serveurs Windows sont
ceux autorisés dans le domaine ; Kea et ISC dhcpd ceux que sa configuration nomme (`Dhcp.Servers`),
sans leurs secrets. Chaque changement est demandé aux add-ons du domaine et écrit dans son journal
d'audit.

| Commande | Fait |
|---|---|
| [`Get-OADUCDhcpServer`](commands/get-oaducdhcpserver.md) `[-Name] [-ComputerName] [-KeaUri] [-KeaCredential] [-OmapiHost] [-OmapiPort] [-OmapiKey] [-ConfigurationPath] [-LeasesPath]` `[-Domain] [-Directory] [-Credential] [-UseSsl]` | les serveurs DHCP du domaine, ou un serveur par son adresse : Windows Server, Kea, ISC dhcpd |
| [`Get-OADUCDhcpScope`](commands/get-oaducdhcpscope.md) `-DhcpServer [-ScopeId]` | les étendues d'un serveur : réseau, masque, nom, état, plage, exclusions, durée du bail |
| [`New-OADUCDhcpScope`](commands/new-oaducdhcpscope.md) `-DhcpServer -ScopeId -SubnetMask -PrefixLength -StartRange -EndRange [-Name] [-Description] [-Exclusion] [-LeaseDuration] [-Inactive]` | crée une étendue, vérifiée d'abord (sa plage dans son réseau, ses exclusions dans sa plage) |
| [`Set-OADUCDhcpScope`](commands/set-oaducdhcpscope.md) `-Scope [-Name] [-Description] [-State] [-StartRange] [-EndRange] [-Exclusion] [-LeaseDuration] [-PassThru]` | modifie une étendue : seul ce qui est donné change ; son réseau et son masque restent |
| [`Remove-OADUCDhcpScope`](commands/remove-oaducdhcpscope.md) `-Scope` | supprime une étendue avec ses réservations, baux et options |
| [`Get-OADUCDhcpReservation`](commands/get-oaducdhcpreservation.md) `-Scope [-IPAddress]` | les réservations d'une étendue : adresse, adresse MAC, nom, description |
| [`Add-OADUCDhcpReservation`](commands/add-oaducdhcpreservation.md) `-Scope -IPAddress -ClientId -Lease [-Name] [-Description] [-Type]` | réserve une adresse pour un client, ou fait d'un bail une réservation |
| [`Set-OADUCDhcpReservation`](commands/set-oaducdhcpreservation.md) `-Reservation [-IPAddress] [-ClientId] [-Name] [-Description] [-Type] [-PassThru]` | modifie une réservation |
| [`Remove-OADUCDhcpReservation`](commands/remove-oaducdhcpreservation.md) `-Reservation` | supprime une réservation |
| [`Get-OADUCDhcpLease`](commands/get-oaducdhcplease.md) `-Scope [-State]` | les baux d'une étendue : adresse, client, état, fin ; les réservations qu'aucun client ne tient |
| [`Remove-OADUCDhcpLease`](commands/remove-oaducdhcplease.md) `-Lease` | supprime un bail : son adresse peut aller à un autre client |
| [`Get-OADUCDhcpOption`](commands/get-oaducdhcpoption.md) `-DhcpServer -Scope -Reservation -Policy [-OptionId] [-PolicyName] [-VendorClass] [-UserClass]` | les options du serveur, d'une étendue, d'une réservation ou d'une stratégie ; celles d'une classe utilisateur ou fournisseur (Windows) |
| [`Set-OADUCDhcpOption`](commands/set-oaducdhcpoption.md) `-DhcpServer -Scope -Reservation -Policy -OptionId -Value [-VendorClass] [-UserClass] [-PassThru]` | définit une option, ses valeurs vérifiées comme sa définition les veut ; d'une stratégie, d'une classe utilisateur ou fournisseur (Windows) |
| [`Remove-OADUCDhcpOption`](commands/remove-oaducdhcpoption.md) `-Option` | supprime une option : les clients la reçoivent du niveau au-dessus |
| [`Get-OADUCDhcpOptionDefinition`](commands/get-oaducdhcpoptiondefinition.md) `-DhcpServer [-OptionId] [-VendorClass] [-Custom]` | les définitions des options d'un serveur : les standard, celles de son administrateur, celles de ses classes fournisseur |
| [`Add-OADUCDhcpOptionDefinition`](commands/add-oaducdhcpoptiondefinition.md) `-DhcpServer -OptionId -Name -Type [-Multiple] [-Description] [-VendorClass] [-RecordType] [-DefaultValue] [-PassThru]` | définit une option, comme Définir les options prédéfinies de la console DHCP de Windows ou `option-def` de Kea |
| [`Set-OADUCDhcpOptionDefinition`](commands/set-oaducdhcpoptiondefinition.md) `-Definition [-Name] [-Description] [-DefaultValue] [-PassThru]` | modifie le nom, la description et la valeur par défaut d'une définition ; son code et son type restent |
| [`Remove-OADUCDhcpOptionDefinition`](commands/remove-oaducdhcpoptiondefinition.md) `-Definition` | supprime la définition d'une option avec ses valeurs ; pas celle d'une option standard |
| [`Get-OADUCDhcpClass`](commands/get-oaducdhcpclass.md) `-DhcpServer [-Name] [-Type]` | les classes utilisateur et fournisseur d'un serveur DHCP de Windows |
| [`Add-OADUCDhcpClass`](commands/add-oaducdhcpclass.md) `-DhcpServer -Name -Type [-Data] [-DataHex] [-Description] [-PassThru]` | ajoute une classe utilisateur ou fournisseur : ce que ses clients envoient (option 77, option 60) |
| [`Set-OADUCDhcpClass`](commands/set-oaducdhcpclass.md) `-Class [-Description] [-Data] [-DataHex] [-PassThru]` | modifie la description et les données d'une classe |
| [`Remove-OADUCDhcpClass`](commands/remove-oaducdhcpclass.md) `-Class` | supprime une classe, pas une que nomme une stratégie |
| [`Get-OADUCDhcpPolicy`](commands/get-oaducdhcppolicy.md) `-DhcpServer -Scope [-Name]` | les stratégies d'un serveur ou d'une étendue par leur rang ; les classes de clients de Kea, les classes d'ISC dhcpd |
| [`New-OADUCDhcpPolicy`](commands/new-oaducdhcppolicy.md) `-DhcpServer -Scope -Name [-Condition] [-VendorClass] [-UserClass] [-MacAddress] [-ClientId] [-Fqdn] [-RelayAgent] [-CircuitId] [-RemoteId] [-SubscriberId] [-Description] [-Disabled] [-ProcessingOrder] [-Range] [-LeaseDuration] [-PassThru]` | crée une stratégie : ses conditions, ses plages dans son étendue, sa durée de bail |
| [`Set-OADUCDhcpPolicy`](commands/set-oaducdhcppolicy.md) `-Policy [-NewName] [-Description] [-Enabled] [-ProcessingOrder] [-Condition] [-VendorClass] [-UserClass] [-MacAddress] [-ClientId] [-Fqdn] [-RelayAgent] [-CircuitId] [-RemoteId] [-SubscriberId] [-Range] [-LeaseDuration] [-PassThru]` | modifie une stratégie : une condition donnée remplace celle de son type |
| [`Remove-OADUCDhcpPolicy`](commands/remove-oaducdhcppolicy.md) `-Policy` | supprime une stratégie avec ses options |
| [`Get-OADUCDhcpAuthorizedServer`](commands/get-oaducdhcpauthorizedserver.md) `[-DnsName]` `[-Directory] [-Server] [-Credential] [-UseSsl]` | les serveurs DHCP autorisés dans le domaine (`CN=NetServices` de la configuration de la forêt) |
| [`Add-OADUCDhcpAuthorizedServer`](commands/add-oaducdhcpauthorizedserver.md) `-DnsName -IPAddress [-PassThru]` `[-Directory] [-Server] [-Credential] [-UseSsl]` | autorise un serveur DHCP, comme `Add-DhcpServerInDC` |
| [`Remove-OADUCDhcpAuthorizedServer`](commands/remove-oaducdhcpauthorizedserver.md) `-AuthorizedServer [-DnsName] [-IPAddress]` `[-Directory] [-Server] [-Credential] [-UseSsl]` | retire l'autorisation d'un serveur DHCP |
| [`Register-OADUCDhcpServer`](commands/register-oaducdhcpserver.md) `-Name -KeaUri [-UserName] -OmapiHost [-OmapiPort] [-KeyName] -ConfigurationPath [-LeasesPath]` `[-Directory] [-Server] [-Credential] [-UseSsl]` | ajoute un serveur Kea ou ISC dhcpd à la configuration du domaine, pour chaque console |
| [`Unregister-OADUCDhcpServer`](commands/unregister-oaducdhcpserver.md) `-Name` `[-Directory] [-Server] [-Credential] [-UseSsl]` | l'en retire |
| [`Show-OADUCDhcpManager`](commands/show-oaducdhcpmanager.md) `[-Server] [-Credential] [-UseSsl] [-Directory] [-DhcpServer] [-Language]` | ouvre la console du DHCP, comme la console DHCP de Windows : l'arborescence des serveurs, de leurs étendues et de leurs dossiers, ce que contient le nœud sélectionné |

```powershell
$dhcp = Get-OADUCDhcpServer -ComputerName dhcp1.corp.contoso.com
$scope = $dhcp | New-OADUCDhcpScope -ScopeId 10.0.4.0 -PrefixLength 24 -StartRange 10.0.4.50 -EndRange 10.0.4.250 -Name 'Lyon - Postes'
$scope | Set-OADUCDhcpOption -OptionId 3 -Value 10.0.4.1
$scope | Get-OADUCDhcpLease | Where-Object HostName -Like 'lyo-prn-*' | Add-OADUCDhcpReservation
Get-OADUCDhcpServer -KeaUri http://kea01.corp.contoso.com:8000/ -KeaCredential (Get-Credential kea-api) | Get-OADUCDhcpScope
```

## La configuration

| Commande | Fait |
|---|---|
| [`Get-OADUCConfiguration`](commands/get-oaducconfiguration.md) `[-Directory] [-Server]` | la configuration utilisée, et d'où elle vient : les valeurs par défaut du module, avec la configuration du domaine par-dessus |
| [`Show-OADUCConfiguration`](commands/show-oaducconfiguration.md) `[-Server] [-Credential] [-UseSsl] [-Directory] [-Language]` | ouvre la fenêtre de la configuration du domaine : chaque paramètre, sa valeur et sa valeur par défaut, modifiés et enregistrés dans SYSVOL par un administrateur du domaine |

Sans `-Directory` ni `-Server`, la configuration du dernier domaine lu. Chaque réglage est dans la
[référence de la configuration](configuration.md).

```powershell
(Get-OADUCConfiguration -Server dc.hardenbox.labo).DomainPath
```

## Le journal d'audit

| Commande | Fait |
|---|---|
| [`Get-OADUCAuditLog`](commands/get-oaducauditlog.md) `[-Path] [-Domain] [-Name] [-Action] [-Account] [-After] [-Before]` | ce que les consoles et les commandes ont modifié dans le domaine, le plus récent d'abord, chaque ligne vérifiée |
| [`Show-OADUCAuditLog`](commands/show-oaducauditlog.md) `[-Path] [-Directory \| -Server [-Credential] [-UseSsl]] [-Language]` | ouvre le journal d'audit dans une fenêtre : filtré par période, domaine, action et une recherche, les détails d'une modification, les modifications affichées exportées en CSV |
| [`Initialize-OADUCAuditShare`](commands/initialize-oaducauditshare.md) `[-Path] [-Directory \| -Server [-Credential]]` | prépare le partage du journal d'audit central : un dossier par tier, les droits des rôles |
| [`Import-OADUCAuditLog`](commands/import-oaducauditlog.md) `-Path [-Destination] [-Remove] [-Directory \| -Server [-Credential]]` | déplace le journal d'une console dans le journal central, chaque modification dans le dossier du tier de son compte |
| [`Invoke-OADUCAuditRetention`](commands/invoke-oaducauditretention.md) `[-Path] [-RetentionMonths] [-Directory \| -Server]` | archive les mois du journal d'audit plus anciens que sa rétention, puis supprime leurs fichiers |

`-Directory` (venant de `Get-OADUCDirectory`) ou `-Server` donne le domaine, dont la configuration
donne le dossier du journal (`Audit.Path`), ses tiers et sa rétention ; sans eux, le domaine de
l'ordinateur est lu. Le partage du journal d'audit de HGPM peut servir : OADUC y écrit ses propres
fichiers (`...-oaduc.jsonl`). Les actions sont celles du
[journal d'audit](../features/audit-log.md#les-modifications).

```powershell
$Directory = Get-OADUCDirectory -Server dc.hardenbox.labo
Initialize-OADUCAuditShare -Directory $Directory -Path \\files\ad-audit -WhatIf
Get-OADUCAuditLog -Path \\files\ad-audit -After (Get-Date).AddDays(-7) | Format-Table Time, Account, Action, Target
```

## L'interface

| Commande | Fait |
|---|---|
| [`Start-OADUC`](commands/start-oaduc.md) `[-Language]` | ouvre le lanceur : une tuile par console d'OADUC : les utilisateurs et les ordinateurs, les paramètres de mot de passe, le journal d'audit |
| [`Get-OADUCInterfaceLanguage`](commands/get-oaducinterfacelanguage.md) `[-ListAvailable]` | la langue de l'interface des consoles (`en-US`, `fr-FR`), pour les textes d'un add-on |

## Les add-ons

| Commande | Fait |
|---|---|
| [`Register-OADUCAddOn`](commands/register-oaducaddon.md) `-Name -Contract [-Version] [-Edition] [-WindowLogo] [-BeforeChange] [-AuditEntry]` | pour un add-on ([add-ons](../technical/add-ons.md)) : l'enregistre quand il est importé, avec ses points d'accroche |
| [`Get-OADUCAddOnConfiguration`](commands/get-oaducaddonconfiguration.md) `-Name [-Directory]` | pour un add-on : une copie de ses réglages pour le domaine (`AddOns.<nom>`) |
| [`Save-OADUCAddOnConfiguration`](commands/save-oaducaddonconfiguration.md) `-Directory -Name -Settings` | pour un add-on : écrit ses réglages pour le domaine, les autres tels quels (un administrateur du domaine) |

```powershell
# Dans le module de l'add-on (OADUC.Contoso.psm1) : un ticket exigé avant chaque modification.
Register-OADUCAddOn -Name 'OADUC.Contoso' -Contract 1 -BeforeChange {
    param($Directory)
    if (-not $env:CONTOSO_TICKET) { throw 'Type the ticket of the change first.' }
}
```

## Les mises à jour et le journal du système

| Commande | Fait |
|---|---|
| [`Test-OADUCUpdate`](commands/test-oaducupdate.md) `[-Prerelease] [-Quiet] [-Repository]` | dit si une version plus récente d'OADUC, ou de ses add-ons, est sur la PowerShell Gallery, et la commande qui l'installe |
| [`Register-OADUCEventSource`](commands/register-oaduceventsource.md) | enregistre la source d'événements OADUC du journal des événements Windows, une fois par ordinateur, en administrateur ; sous Linux les événements vont à syslog/journald, sans rien à enregistrer |

## Ce qu'elles renvoient

| Type | Venant de | Propriétés principales |
|---|---|---|
| `OADUCDirectory` | `Import-OADUCDirectory` | `DomainName`, `NetBiosName`, `Domain`, `Source`, `IsReadOnly`, `Account`, `IsDomainAdministrator`, `AuditTier` |
| `OADUCLdapDirectory` | `Get-OADUCDirectory` | celles de `OADUCDirectory`, et `Server`, `ServerType`, `ServerVersion`, `PdcEmulator` |
| `OADUCContainer` | `.Domain`, `.Children` | `Name`, `DistinguishedName`, `Kind`, `Description`, `IsAdvanced`, `CreatableClasses`, `Children`, `Parent` |
| `OADUCObject` | `Get-OADUCObject`, `.GetObjects()` | `Name`, `DistinguishedName`, `ObjectClass`, `Description`, `ObjectGuid`, `ObjectSid`, `WhenCreated`, `WhenChanged`, `IsAdvanced` |
| `OADUCUser` | `Get-OADUCObject` | celles de `OADUCObject`, et `SamAccountName`, `UserPrincipalName`, `DisplayName`, `GivenName`, `Surname`, `Mail`, `IsDisabled`, `PasswordNeverExpires`, `LockoutTime`, `LastLogon`, `PasswordLastSet`, `AccountExpires`, `MemberOf` |
| `OADUCGroup` | `Get-OADUCObject` | celles de `OADUCObject`, et `SamAccountName`, `Scope` (`DomainLocal`, `Global`, `Universal`), `IsSecurity`, `IsBuiltin`, `Mail`, `ManagedBy`, `MemberOf` |
| `OADUCComputer` | `Get-OADUCObject` | celles de `OADUCObject`, et `SamAccountName`, `DnsHostName`, `OperatingSystem`, `OperatingSystemVersion`, `IsDisabled`, `IsDomainController`, `IsReadOnlyDomainController`, `LastLogon`, `MemberOf` |
| `OADUCContact` | `Get-OADUCObject` | celles de `OADUCObject`, et `DisplayName`, `GivenName`, `Surname`, `Mail`, `MemberOf` |
| `OADUC.AuditEntry` | `Get-OADUCAuditLog` | `Time`, `Domain`, `Server`, `Account`, `Computer`, `Action`, `Target`, `ObjectClass`, `ObjectName`, `Tier`, `Details`, `Check` |
| `OADUC.AuditShareFolder` | `Initialize-OADUCAuditShare` | `Path`, `Writers`, `Readers`, `Sddl` |
| `OADUC.AuditImport` | `Import-OADUCAuditLog` | `File`, `Tier`, `Account`, `Computer`, `Changes` |
| `OADUC.AuditRetention` | `Invoke-OADUCAuditRetention` | `Month`, `Files`, `Archive` |
| `OADUC.AddOn` | `Register-OADUCAddOn` | `Name`, `Edition`, `Version`, `Contract`, `State`, `Reason`, `Path` |
| `OADUC.Update` | `Test-OADUCUpdate` | `Name`, `InstalledVersion`, `LatestVersion`, `UpdateAvailable`, `Published`, `UpdateCommand`, `AddOns`, `Package` |
| `OADUC.EventSource` | `Register-OADUCEventSource` | `Source`, `Log`, `Created` |
| `OADUCDnsZone` | `Get-OADUCDnsZone` | `Name`, `DistinguishedName`, `Partition` (`Domain`, `Forest`, `Legacy`), `Kind` (`Forward`, `Reverse`, `RootHints`, `TrustAnchors`), `ZoneType`, `DynamicUpdate`, `AgingEnabled`, `NoRefreshInterval`, `RefreshInterval`, `ScavengingServers` |
| `OADUCDnsRecord` | `Get-OADUCDnsRecord` | `Zone`, `Name`, `HostName`, `Type`, `Data`, `TimeToLive`, `TimeStamp`, `Address`, `Target`, `Preference`, `Priority`, `Weight`, `Port`, `Text`, et pour le SOA `SerialNumber`, `PrimaryServer`, `ResponsiblePerson`, `Refresh`, `Retry`, `Expire`, `MinimumTimeToLive` |
| `OADUCDelegationRole` | `Get-OADUCDelegationRole` | `Name`, `Description`, `Tasks`, `Permissions` |
| `OADUCRoleAssignment` | `Get-OADUCRoleAssignment`, `Grant-OADUCDelegation -Role -PassThru` | `Role`, `Principal`, `Sid`, `DistinguishedName`, `State` (`Granted`, `Partial`), `Missing` |
| `PSCustomObject` | `Get-OADUCConfiguration` | `DefaultPath`, `Domain`, `DomainPath`, `DomainFileExists`, `Problem`, `Configuration` |
