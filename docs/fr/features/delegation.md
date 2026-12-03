# Délégation et rôles

`Show-OADUCDelegation` (ou la tuile **Délégation et rôles** de `Start-OADUC`) ouvre la console de la
**délégation de contrôle** du domaine, son contrôle d'accès par rôles : les **rôles** du domaine, qui
les détient et où, les tâches déléguées, et la **dérive** de ce qui a été attribué. Pour les domaines
Windows et Samba AD, depuis Windows ou Linux.

```powershell
Show-OADUCDelegation                                         # le domaine de l'ordinateur
Show-OADUCDelegation -Server dc.hardenbox.labo               # Linux : un ticket Kerberos d'abord (kinit)
Show-OADUCDelegation -View Assignments                       # s'ouvre sur Qui détient quoi
```

Un **rôle**, ce sont des tâches de l'Assistant Délégation de contrôle et des autorisations propres
sous un nom (Support : réinitialiser les mots de passe et déverrouiller les utilisateurs, lire et
écrire leurs numéros de téléphone). Il est défini une fois pour le domaine, dans sa configuration
(`Delegation.Roles` de [`Configuration.psd1`](../reference/configuration.md#delegation), la même pour
chaque console), puis attribué à des utilisateurs ou des groupes sur des unités d'organisation ou des
conteneurs. Attribuer un rôle pose sur le conteneur les entrées de ses tâches et de ses autorisations
pour le compte, comme le fait [Délégation de contrôle](users-and-computers.md#delegation-de-controle) pour
une tâche : rien d'autre ne le marque. Les rôles que donnent les conteneurs sont relus dans leurs
entrées : un rôle dont toutes les entrées sont là est **attribué** ; un rôle dont une partie
seulement est là est **partiel**.

## Rôles

La vue sur laquelle elle s'ouvre : les rôles du domaine, chacun avec ses tâches et ses autorisations
en bref et le nombre de fois où il est attribué (et combien de ces attributions sont partielles). Le
détail du rôle sélectionné : sa description, ses tâches, ses autorisations propres (en mots, comme
les dit la page [Sécurité](users-and-computers.md#securite)), et les comptes qui le **détiennent**,
sur quel conteneur, attribué ou partiel.

![Rôles](../assets/screenshots/24-delegation-roles.fr.png)

Un clic droit sur la liste ouvre son menu :

| Menu | Pour | Fait |
|---|---|---|
| **Nouveau rôle...** | un administrateur du domaine | un rôle défini dans la fenêtre d'un rôle |
| **Ajouter les rôles prédéfinis** | un administrateur du domaine, tant qu'il en manque | les rôles prédéfinis d'OADUC que le domaine n'a pas encore, nommés dans la langue de l'interface |
| **Modifier le rôle...** (ou un double-clic) | un administrateur du domaine | le rôle cliqué modifié dans sa fenêtre |
| **Supprimer le rôle** | un administrateur du domaine | le rôle supprimé après confirmation ; les conteneurs sur lesquels il a été attribué gardent ses entrées |
| **Déléguer ce rôle...** | un compte qui peut modifier le domaine | l'unité d'organisation ou le conteneur choisi dans l'arborescence du domaine, puis la fenêtre Délégation de contrôle avec le rôle coché : les utilisateurs ou groupes auxquels le donner |

Les rôles sont écrits dans la configuration du domaine dans SYSVOL, que seuls ses administrateurs
modifient ; les autres comptes les voient, et les délèguent là où ils peuvent modifier les
autorisations.

### Les rôles prédéfinis { #roles-predefinis }

Un domaine commence sans rôle. **Ajouter les rôles prédéfinis** (ou
`New-OADUCDelegationRole -Predefined`) écrit ceux d'OADUC qu'il n'a pas encore, d'après leur nom ;
une fois ajoutés, ce sont des rôles comme les autres, modifiés ou supprimés selon les besoins du
domaine :

| Rôle | Tâches et autorisations |
|---|---|
| **Support** | réinitialiser les mots de passe des utilisateurs, les déverrouiller, lire leurs informations |
| **Gestion des comptes** | créer, supprimer et gérer les comptes d'utilisateurs, réinitialiser leurs mots de passe, les déverrouiller |
| **Gestion des groupes** | créer, supprimer et gérer les groupes, modifier leurs membres |
| **Membres des groupes** | modifier les membres des groupes |
| **Techniciens postes** | créer et gérer les ordinateurs, lire leurs mots de passe LAPS et les faire expirer |
| **Lecteurs LAPS** | lire les mots de passe LAPS des ordinateurs (absent quand le schéma n'a pas LAPS) |
| **Lecteurs** | lire toutes les informations des utilisateurs et des comptes inetOrgPerson |
| **Liens de stratégie de groupe** | gérer les liens de stratégie de groupe, le jeu de stratégie résultant (planification et journalisation) |
| **Annuaire** | lire et écrire le numéro de téléphone, le mobile et le bureau des utilisateurs |

Ils sont nommés dans la langue de l'interface (Helpdesk, Account managers... en anglais).

## La fenêtre d'un rôle

Son nom, sa description, les tâches qu'il donne (celles de l'assistant de Windows, Déverrouiller les
comptes d'utilisateurs, Créer, supprimer et gérer les comptes d'ordinateurs, et celles de LAPS), et
ses autorisations propres : un clic droit sur leur liste en ajoute, en modifie ou en supprime une
dans la fenêtre d'une entrée, sans son compte (le compte est celui auquel le rôle est attribué). OK
vérifie le rôle (un nom, qui n'est pas celui d'un autre rôle ; une tâche ou une autorisation au
moins), puis écrit les rôles du domaine.

![La fenêtre d'un rôle](../assets/screenshots/26-delegation-role-editor.fr.png)

Les rôles s'attribuent aussi depuis la fenêtre **Délégation de contrôle** des
[utilisateurs et ordinateurs](users-and-computers.md#delegation-de-controle) : ils y sont listés au-dessus
des tâches, et un administrateur du domaine les crée, les modifie et les supprime là par un clic
droit.

## Qui détient quoi { #qui-detient-quoi }

Chaque rôle et chaque tâche que donnent les conteneurs du domaine : le conteneur, le compte, le rôle
ou la tâche, et son état : **Attribué**, ou **Partiel** et combien de ses entrées manquent. Une tâche
d'un rôle attribué au même compte sur le même conteneur est dite par le rôle. Le texte tapé au-dessus
de la liste la filtre par compte, conteneur, rôle ou tâche. Les tâches du DNS que donnent les zones et
les conteneurs des zones y sont aussi, leur dossier un chemin du DNS
(`corp.contoso.com/DomainDnsZones/MicrosoftDNS/corp.contoso.com` ; [DNS](dns.md#delegation)).

![Qui détient quoi](../assets/screenshots/25-delegation-assignments.fr.png)

Sur un domaine Windows Server : les ordinateurs de `CN=Computers` écrivent leur propre mot de passe
LAPS (la tâche pour SELF, attribuée par OADUC), et les administrateurs de chaque tier gèrent les
liens de stratégie de groupe de leur unité d'organisation.

![Qui détient quoi sur un domaine Windows](../assets/screenshots/29-delegation-assignments-windows.fr.png)

Un rôle partiel, c'est la **dérive** par rapport au rôle : il a été modifié depuis qu'il a été
attribué (une tâche ajoutée), ou une entrée a été supprimée à la main. Ce sont les entrées qui sont
lues, pas un historique : un conteneur qui délègue par l'assistant certaines tâches d'un rôle, et pas
les autres, montre lui aussi le rôle partiel. Les boucliers des [utilisateurs et
ordinateurs](users-and-computers.md) disent plutôt ces tâches : là où un rôle n'est partiel que par
des tâches attribuées en entier (Gérer les liens de stratégie de groupe délégué à un tiers 1 par
l'assistant, le rôle prédéfini Liens de stratégie de groupe défini), le bouclier est vert et nomme
les tâches ; cette console montre toujours le rôle partiel, sa dérive.

Quand des rôles partagent des entrées, les entrées d'un compte sur un conteneur sont dites par le rôle
qui les explique le mieux : un rôle compris dans un rôle plus large attribué là (Support dans Gestion
des comptes) n'est pas listé à part ; des rôles partiels, seul celui qui a le plus d'entrées là, ou
autant mais moins de manquantes.

Un clic droit sur une ligne ouvre son menu, pour un conteneur dont le compte peut modifier les
autorisations :

| Menu | Fait |
|---|---|
| **Attribuer de nouveau les entrées manquantes** | pour un rôle ou une tâche partiels : les entrées qui lui manquent posées sur le conteneur (les autres sont laissées) |
| **Retirer...** | après confirmation, les entrées du rôle ou de la tâche pour le compte supprimées du conteneur |
| **Délégation de contrôle...** | la fenêtre Délégation de contrôle du conteneur de la ligne (ailleurs : d'un conteneur choisi dans l'arborescence) |

Pour un compte qui n'est pas administrateur du domaine, les lignes des conteneurs qu'il ne gère pas
sont grisées, sans ces actions, comme dans les
[utilisateurs et ordinateurs](users-and-computers.md#qui-peut-faire-quoi). Chaque modification est écrite
sur le contrôleur de domaine depuis lequel le domaine est lu, soumise d'abord aux add-ons, puis
écrite dans le journal d'audit (`AddPermission`, `RemovePermission`). **Actualiser** (F5) relit le
domaine, et sa configuration avec lui.

## Commandes

| Quoi | Commandes |
|---|---|
| Les rôles | [`Get-OADUCDelegationRole`](../reference/commands/get-oaducdelegationrole.md), [`New-OADUCDelegationRole`](../reference/commands/new-oaducdelegationrole.md), [`Set-OADUCDelegationRole`](../reference/commands/set-oaducdelegationrole.md), [`Remove-OADUCDelegationRole`](../reference/commands/remove-oaducdelegationrole.md) |
| Attribuer, retirer | [`Grant-OADUCDelegation -Role`](../reference/commands/grant-oaducdelegation.md), [`Revoke-OADUCDelegation -Role`](../reference/commands/revoke-oaducdelegation.md) |
| Qui détient quoi | [`Get-OADUCRoleAssignment`](../reference/commands/get-oaducroleassignment.md) (les rôles), [`Get-OADUCDelegation`](../reference/commands/get-oaducdelegation.md) (les tâches d'un conteneur) |

```powershell
New-OADUCDelegationRole -Name 'Support' -Description 'Mots de passe et déverrouillage' -Task ResetUserPasswords, UnlockUsers `
    -Permission @{ rights = 'ReadProperty', 'WriteProperty'; objectType = 'telephoneNumber'; appliesTo = 'Descendants'; inheritedObjectType = 'user' }
Grant-OADUCDelegation -Identity 'OU=Users,OU=Lyon,OU=Sites,DC=corp,DC=contoso,DC=com' -Principal 'GG-Lyon-Helpdesk' -Role 'Support'
Get-OADUCRoleAssignment -Role 'Support' | Where-Object State -EQ 'Partial'    # la dérive
New-OADUCDelegationRole -Predefined -PassThru | Format-Table Name, Description    # les rôles prédéfinis
```
