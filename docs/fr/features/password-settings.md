# Paramètres de mot de passe

`Show-OADUCPasswordSettings` (ou la tuile **Paramètres de mot de passe** de `Start-OADUC`) ouvre la
console des **stratégies de mot de passe affinées** du domaine (objets de paramètres de mot de passe,
PSO), comme le *Centre d'administration Active Directory* les gère, pour les domaines Windows et
Samba AD, depuis Windows ou Linux. Elle vient du PSO Manager de
[HGPM](https://jm2k69.github.io/PSGPOTools/fr/features/password-policies/).

```powershell
Show-OADUCPasswordSettings                                   # le domaine de l'ordinateur
Show-OADUCPasswordSettings -Server dc.hardenbox.labo         # Linux : d'abord un ticket Kerberos (kinit)
Show-OADUCPasswordSettings -Identity adm-t0-amartin          # ce qui s'applique à un compte, et pourquoi
```

Un PSO remplace, pour les utilisateurs auxquels il s'applique, la stratégie de mot de passe du
domaine : longueur minimale, historique, complexité, anciennetés, verrouillage. C'est un objet
`msDS-PasswordSettings` de `CN=Password Settings Container,CN=System` du domaine ; Samba AD a le même
schéma depuis la 4.9 (niveau fonctionnel 2008 ou plus), si bien que la console le lit et l'écrit en
LDAP, de la même façon sur les deux. Le [générateur de mots de passe](users-and-computers.md#reinitialiser-le-mot-de-passe)
donne à un compte un mot de passe au moins aussi long que son PSO le demande, et **Paramètres de mot
de passe résultants...** dans le menu d'un utilisateur ou d'un groupe des
[utilisateurs et ordinateurs](users-and-computers.md#parametres-de-mot-de-passe-resultants) affiche ce
qui s'applique à lui.

## Paramètres de mot de passe

La vue sur laquelle elle s'ouvre : les PSO **par ordre de priorité** (la plus petite priorité
d'abord), chacun avec ses paramètres en bref, le nombre d'utilisateurs et de groupes auxquels il
s'applique directement, et un cadenas quand il est protégé contre la suppression accidentelle. La
**stratégie de mot de passe du domaine** s'affiche sous la liste : elle s'applique à chaque compte
auquel aucun PSO ne s'applique. Les détails du PSO sélectionné : ses paramètres, sa date de
modification, et les utilisateurs et groupes auxquels il **s'applique directement**
(`msDS-PSOAppliesTo`), avec le type et l'étendue de chaque groupe.

![Paramètres de mot de passe](../assets/screenshots/13-password-settings.fr.png)

Un clic droit sur la liste ouvre son menu, comme dans le Centre d'administration :

| Menu | Fait |
|---|---|
| **Nouveaux paramètres de mot de passe...** | crée un PSO dans sa fenêtre (grisé quand le compte ne peut pas créer de PSO) |
| **Propriétés** (ou un double-clic) | modifie le PSO cliqué dans sa fenêtre |
| **Supprimer** | supprime le PSO cliqué après confirmation ; un PSO protégé contre la suppression accidentelle est gardé |

**Actualiser** (F5) relit le domaine. Ce qu'une modification a fait, ou pourquoi elle a été refusée,
est dit sous la liste.

## La fenêtre d'un PSO

Les champs de *Créer des paramètres de mot de passe* du Centre d'administration :

![La fenêtre d'un PSO](../assets/screenshots/14-password-settings-editor.fr.png)

| Champ | Stocké dans | |
|---|---|---|
| Nom, Priorité | `cn`, `msDS-PasswordSettingsPrecedence` | entre plusieurs PSO, la plus petite priorité l'emporte |
| Appliquer la longueur minimale du mot de passe | `msDS-MinimumPasswordLength` | décoché : 0 |
| Appliquer l'historique des mots de passe | `msDS-PasswordHistoryLength` | décoché : 0 |
| Le mot de passe doit respecter des exigences de complexité | `msDS-PasswordComplexityEnabled` | |
| Enregistrer le mot de passe en utilisant un chiffrement réversible | `msDS-PasswordReversibleEncryptionEnabled` | à éviter |
| Protéger contre la suppression accidentelle | la DACL du PSO | Tout le monde se voit refuser *Supprimer* et *Supprimer l'arborescence* sur lui, *Supprimer tous les objets enfants* sur son conteneur |
| Appliquer l'ancienneté minimale / maximale du mot de passe | `msDS-MinimumPasswordAge`, `msDS-MaximumPasswordAge` | maximale décochée : le mot de passe n'expire jamais |
| Appliquer la stratégie de verrouillage de compte | `msDS-LockoutThreshold`, `msDS-LockoutObservationWindow`, `msDS-LockoutDuration` | *Jusqu'à ce qu'un administrateur déverrouille manuellement le compte* : pas de durée |
| Description | `description` | |
| S'applique directement à | `msDS-PSOAppliesTo` | des utilisateurs et des groupes, recherchés dans le domaine |

**OK** vérifie les paramètres comme le font les contrôleurs de domaine (une priorité de 1 ou plus,
une ancienneté minimale plus courte que la maximale, une réinitialisation des échecs qui ne dépasse
pas le verrouillage...), puis écrit le PSO ; un refus est dit dans la fenêtre, qui reste ouverte. Un
paramètre n'est modifié que si le domaine a toujours la valeur lue par la console : un PSO qu'une
autre console a modifié entre-temps est refusé, **Actualiser** puis le modifier à nouveau. Une durée
affichée en jours ou en minutes entiers garde sa valeur exacte quand elle n'est pas modifiée : ouvrir
un PSO et cliquer sur OK ne change rien.

## Paramètres de mot de passe résultants

Recherchez un utilisateur ou un groupe, sélectionnez-le : chaque PSO qui le concerne, par ordre de
priorité, la façon dont il atteint le compte (**directement**, ou **par** quels groupes, imbriqués
compris), celui qui **s'applique** et pourquoi pas les autres.

![Paramètres de mot de passe résultants](../assets/screenshots/15-password-settings-resultant.fr.png)

Quel PSO s'applique à un utilisateur :

1. Les PSO appliqués **directement** à l'utilisateur l'emportent sur ceux de ses groupes.
2. Sans eux, les PSO appliqués à ses **groupes**, imbriqués compris.
3. Entre plusieurs, la **plus petite priorité** l'emporte ; à priorité égale, le plus petit
   `objectGUID`.
4. Sans aucun, la **stratégie de mot de passe du domaine** s'applique.

Les groupes qui transmettent un PSO à leurs membres diffèrent selon les contrôleurs de domaine :

| Contrôleur de domaine | Groupes qui transmettent un PSO |
|---|---|
| Windows | les groupes de **sécurité globaux** seulement (un PSO appliqué à un groupe local de domaine ou universel ne s'applique à personne) |
| Samba AD | tous les groupes de **sécurité** sauf les groupes intégrés |

!!! warning "Samba AD et Windows n'appliquent pas le même PSO"
    Un PSO appliqué à un groupe de sécurité **local de domaine** ou **universel** s'applique à ses
    membres sur un domaine **Samba AD**, et à **personne** sur un domaine **Windows**. Appliquez les
    PSO à des utilisateurs, ou à des **groupes de sécurité globaux** : les deux contrôleurs de domaine
    les transmettent. Le statut de chaque PSO le dit : **S'applique**, **Non appliqué** (un autre
    passe avant, ou un PSO appliqué directement l'emporte), **Ignoré** (appliqué par un groupe qui ne
    transmet pas de PSO), comme pour *Alice Martin* ci-dessus.

Pour un utilisateur, le contrôleur de domaine a le dernier mot : la console affiche le PSO qu'il
applique (`msDS-ResultantPSO`), et le dit quand il diffère de l'ordre de priorité des PSO que le
compte peut lire. Pour un groupe, la vue affiche le PSO que ses membres reçoivent par lui, quand aucun
PSO plus proche ne les concerne.

## Qui peut faire quoi, le journal d'audit

Par défaut, seuls les administrateurs du domaine lisent et modifient les PSO : un autre compte voit
un conteneur vide, et **Nouveaux paramètres de mot de passe** est grisé. Un annuaire en lecture seule
n'affiche aucune modification ; sur un ordinateur hors domaine, la console affiche le domaine
d'exemple d'OADUC en démonstration, ses modifications gardées en mémoire. Un
[add-on](../technical/add-ons.md) peut refuser une modification avant qu'elle soit faite.

Chaque modification va dans le [journal d'audit](audit-log.md) : `NewPasswordPolicy` (les paramètres
et les sujets), `SetPasswordPolicy` (ce qui a changé, les sujets ajoutés et retirés),
`RemovePasswordPolicy` ; identifiants d'événement 1050 à 1052, comme HGPM.

## La même chose, en ligne de commande

| Commande | |
|---|---|
| [`Get-OADUCFineGrainedPasswordPolicy`](../reference/commands/get-oaducfinegrainedpasswordpolicy.md) | les PSO, par ordre de priorité |
| [`Get-OADUCDefaultPasswordPolicy`](../reference/commands/get-oaducdefaultpasswordpolicy.md) | la stratégie de mot de passe du domaine |
| [`New-OADUCFineGrainedPasswordPolicy`](../reference/commands/new-oaducfinegrainedpasswordpolicy.md) | crée un PSO, avec les paramètres du Centre d'administration par défaut |
| [`Set-OADUCFineGrainedPasswordPolicy`](../reference/commands/set-oaducfinegrainedpasswordpolicy.md) | modifie, renomme, protège un PSO |
| [`Remove-OADUCFineGrainedPasswordPolicy`](../reference/commands/remove-oaducfinegrainedpasswordpolicy.md) | supprime un PSO |
| [`Add-OADUCFineGrainedPasswordPolicySubject`](../reference/commands/add-oaducfinegrainedpasswordpolicysubject.md) | applique un PSO à des utilisateurs et des groupes |
| [`Remove-OADUCFineGrainedPasswordPolicySubject`](../reference/commands/remove-oaducfinegrainedpasswordpolicysubject.md) | cesse de l'appliquer |
| [`Get-OADUCResultantPasswordPolicy`](../reference/commands/get-oaducresultantpasswordpolicy.md) | le PSO qui s'applique à un utilisateur, et pourquoi |

```powershell
$domain = Get-OADUCDirectory -Server dc.hardenbox.labo
New-OADUCFineGrainedPasswordPolicy -Directory $domain -Name 'PSO - Tier 1 Admins' -Precedence 20 -MinPasswordLength 16 -MaxPasswordAge 180.00:00:00 -LockoutThreshold 10 -AppliesTo 'GG-Tier1-Admins'
Get-OADUCResultantPasswordPolicy -Directory $domain -Identity 'adm-t1-bdurand'
```

Une durée est un `TimeSpan` (`180.00:00:00` vaut 180 jours) ; un `MaxPasswordAge` de zéro signifie
que les mots de passe n'expirent jamais, un `LockoutDuration` de zéro que le compte reste verrouillé
jusqu'à ce qu'un administrateur le déverrouille.
