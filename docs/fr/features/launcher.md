# Le lanceur

`Start-OADUC` ouvre le lanceur d'OADUC : une tuile pour chacune de ses consoles. Un clic sur une
tuile ouvre la console, dans la langue du lanceur, dans un processus PowerShell à elle (le même
pwsh et le même OADUC, sans le profil) : plusieurs consoles peuvent être ouvertes à la fois, une
console en erreur ne ferme pas les autres, et elles restent ouvertes une fois le lanceur fermé. La
tuile d'une console ouverte est désactivée jusqu'à la fermeture de sa fenêtre.

```powershell
Import-Module OADUC
Start-OADUC
Start-OADUC -Language en-US      # le lanceur et les consoles en anglais
```

![Le lanceur](../assets/screenshots/01-launcher.fr.png)

## Les consoles

| Console | Commande | Ce qu'elle fait |
|---|---|---|
| [Utilisateurs et ordinateurs](users-and-computers.md) | `Show-OADUCUsersAndComputers` | Les utilisateurs, groupes, ordinateurs et unités d'organisation du domaine, comme Utilisateurs et ordinateurs Active Directory |
| [Paramètres de mot de passe](password-settings.md) | `Show-OADUCPasswordSettings` | Les stratégies de mot de passe affinées (PSO) du domaine et celles qu'obtient un utilisateur ou un groupe, comme le Centre d'administration Active Directory |
| [Délégation et rôles](delegation.md) | `Show-OADUCDelegation` | Les rôles du domaine, qui les détient et où, les tâches déléguées et leur dérive |
| [Gestionnaire DNS](dns.md) | `Show-OADUCDnsManager` | Les zones DNS du domaine intégrées à Active Directory et leurs enregistrements, comme le Gestionnaire DNS |
| [DHCP](dhcp.md) | `Show-OADUCDhcpManager` | Les serveurs DHCP de Windows, Kea et ISC dhcpd : leurs étendues, baux, réservations et options, comme la console DHCP |
| [Journal d'audit](audit-log.md) | `Show-OADUCAuditLog` | Ce que les consoles et les commandes ont modifié dans le domaine : qui, quand, d'où, sur quel objet |
| [Configuration](../reference/configuration.md#fenetre-configuration) | `Show-OADUCConfiguration` | Les paramètres d'OADUC pour le domaine : le journal d'audit, les mots de passe, ce que voient les comptes qui en gèrent une partie |

LAPS est dans la console des utilisateurs et des ordinateurs (la page LAPS d'un ordinateur).

Une tuile ouvre sa console avec ses paramètres par défaut : le domaine de l'ordinateur. Son
info-bulle donne sa commande. Pour donner des paramètres à une console (`-Server`, `-Credential`,
`-Path`...), lancez plutôt sa commande. Quand une console ne s'ouvre pas, le lanceur dit pourquoi
sous ses tuiles, et le [journal technique](audit-log.md#journal-technique) a les détails.

## Langue et thème

- **La liste des langues** (English, Français) change aussitôt la langue du lanceur, et celle des
  consoles ouvertes ensuite. Le choix est gardé dans les paramètres de l'utilisateur :
  `Start-OADUC` démarre dessus la fois suivante ; `Start-OADUC -Language` en choisit toujours une
  autre. Sans choix, la langue de la session, en anglais quand OADUC n'en a pas de traduction.
- **Mode sombre / Mode clair** change le thème de toutes les fenêtres d'OADUC : le lanceur, les
  consoles ouvertes et celles ouvertes ensuite. Le choix est aussi gardé dans les paramètres de
  l'utilisateur : les consoles ouvertes dans leurs propres processus le suivent en une seconde, et
  le démarrage suivant part de lui. Avant tout choix, les fenêtres prennent le thème du système.

Les paramètres de l'utilisateur sont `settings.json` dans `%APPDATA%\OADUC` sous Windows,
`~/.config/OADUC` sous Linux : la langue et le thème seulement. Les paramètres du domaine sont dans
sa [configuration](../reference/configuration.md).

## À propos { #a-propos }

**À propos**, à droite de l'en-tête, dit de quel OADUC il s'agit : la version du module installée
(avec les add-ons chargés), le dossier d'où il tourne, la version de PowerShell et le système. Un
add-on installé et non chargé y est nommé, avec la raison. Il mène à la documentation (dans la
langue du lanceur) et au code source, sous licence Apache 2.0. Les liens s'ouvrent dans le
navigateur du système ; **Fermer**, ou Échap, revient aux tuiles.

![À propos dans le lanceur](../assets/screenshots/02-launcher-about.fr.png)
