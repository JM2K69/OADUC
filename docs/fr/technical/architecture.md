# Architecture

## Le dépôt

```text
Code/
  Classes/            classes PowerShell : le modèle (l'annuaire d'un domaine et ses conteneurs),
                      la plateforme, descripteurs de sécurité, SID connus, les lignes des fenêtres
  Functions/Private/  l'implémentation : LDAP, SYSVOL, configuration, journaux, journal d'audit,
                      add-ons, mises à jour, langues, le runtime Avalonia et les fenêtres…
  Functions/Public/   les commandes du module
CI/
  03_Build.ps1        construit le module depuis Code/
  03_postContent.ps1  la fin du module : ce que dit son import
  Invoke-Tests.ps1    construit le module et lance les tests
  tests/              les tests Pester (et leurs fixtures)
OADUC/
  OADUC.psd1          le manifest (FunctionsToExport écrit par le build)
  OADUC.psm1          construit : les classes, puis les fonctions privées et publiques (jamais modifié à la main)
  Resources/          Configuration.psd1, AvaloniaPackages.json, Strings/ (fr-FR.psd1), Icons/, oaduc.png
  Avalonia/           Get-AvaloniaBinaries.ps1, et bin/ (le runtime, non versionné)
  Samples/            Directory.sample.json (un annuaire en mémoire)
docs/                 cette documentation (en, fr, assets)
```

`CI/03_Build.ps1` concatène les classes, les fonctions privées, les fonctions publiques, puis
`CI/03_postContent.ps1` dans `OADUC.psm1`, et écrit les fonctions publiques dans le manifest
(seulement quand elles ont changé : `Update-ModuleManifest` réécrit tout le fichier). La
construction est reproductible : pas de date, les fichiers dans l'ordre de leurs noms (ordinal),
des fins de ligne LF, de l'UTF-8 sans BOM, pour que les mêmes sources donnent les mêmes octets sur
tout ordinateur ([installation hors ligne](../getting-started/offline.md)). Le module s'appelle
toujours `OADUC`, quel que soit le nom du dossier du dépôt.

## Les couches

```mermaid
flowchart TB
    subgraph UI[Fenêtres - Avalonia]
        launcher[Start-OADUC<br/>le lanceur]
        window[Show-OADUCAuditLog<br/>XAML lu à l'exécution]
    end
    subgraph Commands[Commandes publiques]
        cmds[Get-OADUCDirectory, Get-OADUCConfiguration,<br/>Get-OADUCAuditLog, Save-OADUCAddOnConfiguration<br/>et les autres commandes OADUC]
    end
    subgraph Model[Modèle - classes]
        dir[OADUCDirectory<br/>en mémoire]
        ldapdir[OADUCLdapDirectory<br/>un domaine]
    end
    subgraph Domain[Le domaine]
        ldap[LDAP<br/>System.DirectoryServices.Protocols]
        sysvol[SYSVOL<br/>UNC / smbclient]
    end
    audit[Journal d'audit<br/>un dossier, ou un partage :<br/>UNC / smbclient / bindings Python]
    launcher -->|un processus pwsh par console| window
    window --> dir
    cmds --> dir
    ldapdir -. hérite .-> dir
    ldapdir --> ldap
    ldapdir --> sysvol
    window --> audit
    cmds --> audit
```

### Le chargement du module

`Import-Module OADUC` définit les classes et les fonctions, puis exécute la fin du module
(`CI/03_postContent.ps1`) : `Write-OADUCImportBanner` affiche la version d'OADUC chargée, les
add-ons installés, et la commande qui installe une version plus récente quand la PowerShell Gallery
en a une (pas dans une CI, ni dans une session non interactive, ni avec
`OADUC_SKIP_UPDATE_CHECK=1`). Il ne fait jamais échouer l'import.

Le reste attend sa première utilisation :

- la plateforme (`Get-OADUCPlatform`), détectée une fois et gardée dans le module ;
- les add-ons, chargés la première fois que quelque chose en a besoin ([add-ons](add-ons.md)) ;
- Avalonia, chargé par la première fenêtre : le module se charge avant lui, ses fonctions prennent
  donc les objets Avalonia sans type ;
- la configuration du domaine, lue avec l'annuaire (`Get-OADUCDirectory`).

### Le modèle

`OADUCDirectory` est un domaine en mémoire : le domaine et ses conteneurs (`OADUCContainer`, de
type `Domain`, `OrganizationalUnit`, `Container` ou `Builtin`), comme les montre Utilisateurs et
ordinateurs Active Directory. Ses méthodes trouvent et listent les conteneurs (`FindContainer`,
`GetContainers`), les ajoutent (`AddContainer`, `AddOrganizationalUnit`), les trient par nom
(`SortContainers`), et lisent et écrivent la configuration du domaine (`ReadConfigurationFile`,
`WriteConfigurationFile`). Les objets d'un conteneur sont lus quand ils sont demandés
(`GetObjects`, `FindObjects`, `ReadAttributes`), et modifiés comme Utilisateurs et ordinateurs
Active Directory les modifie : `NewObject`, `NewOrganizationalUnit`, `SetAccountEnabled`,
`UnlockAccount`, `ResetPassword`, `RenameObject`, `MoveObject`, `RemoveObject`,
`SetDeletionProtection`, `AddGroupMember`, `RemoveGroupMember`.

Une modification passe d'abord par une méthode cachée `AssertWritable` : refusée quand l'annuaire
est en lecture seule (`IsReadOnly`), puis demandée aux add-ons (`BeforeChange`). Une méthode cachée
`Load*` / `Save*` fait ensuite le travail.

- En mémoire (`Import-OADUCDirectory`, l'exemple `Samples/Directory.sample.json`, les tests), ces
  méthodes gardent la configuration en mémoire, et aucun add-on n'est consulté : l'annuaire n'est
  pas le domaine.
- `OADUCLdapDirectory` (`Get-OADUCDirectory`) les redéfinit : la configuration est un fichier du
  SYSVOL du contrôleur de domaine depuis lequel l'annuaire a été lu ([SYSVOL](sysvol.md)), un
  add-on peut refuser une modification (`Invoke-OADUCAddOnBeforeChange`), et la modification part
  dans le journal d'audit.

Les commandes sont donc le même code pour un domaine et pour les tests, et une modification
refusée laisse le domaine tel qu'il était. En mémoire, une modification fait ce que ferait un
contrôleur de domaine : un SID après le dernier, pas deux fois le même nom dans un conteneur, les
groupes d'un objet déplacé ou supprimé qui le suivent.

`OADUCLdapDirectory` garde aussi d'où il vient : le contrôleur de domaine (`Server`), son service
d'annuaire (`ServerType` : `Samba AD` ou `Active Directory`), la version de Samba
(`ServerVersion`), l'émulateur PDC (`PdcEmulator`), le compte (`Account`, `AccountSid`), s'il
administre le domaine (`IsDomainAdministrator`) et son tier dans le journal d'audit (`AuditTier`)
([LDAP](ldap.md)).

### La plateforme

`Get-OADUCPlatform` détecte une fois ce qu'est l'ordinateur (`OADUCPlatform`) : Windows, Linux ou
macOS, membre d'un domaine ou contrôleur de domaine (CIM `Win32_ComputerSystem` sous Windows ;
`smb.conf` de Samba, `krb5.conf` ailleurs), son domaine et son royaume, ses adresses,
`samba-tool`, la bibliothèque LDAP. Chaque opération prend ensuite le chemin de sa plateforme :

| Opération | Windows | Linux |
|---|---|---|
| Lire l'annuaire | LDAP, l'identité de la session (Negotiate) | LDAP, Kerberos (SASL GSSAPI) |
| Lire et écrire SYSVOL (la configuration du domaine) | chemin UNC | `smbclient` avec Kerberos |
| Lire le journal d'audit sur un partage | chemin UNC | `smbclient` avec Kerberos |
| Ajouter une ligne au journal d'audit sur un partage | chemin UNC, en ajout seulement | bindings Python de Samba (`libsmb`) |
| Droits du partage du journal d'audit | contrôle d'accès .NET | bindings Python de Samba (`libsmb`) |
| Journal du système | journal des événements Windows | syslog / journald (`logger`) |

### Les fenêtres

Les fenêtres sont en [Avalonia 11](https://avaloniaui.net/), hébergé par PowerShell 7
([interface utilisateur](user-interface.md)) :

- **Le runtime** : `Initialize-OADUCAvaloniaRuntime` le charge une fois par processus, pour le
  runtime de l'ordinateur (`win-x64`, `win-arm64`, `linux-x64`, `linux-arm64`, `osx`). Il est dans
  `Avalonia/bin/<rid>` du module, sinon dans le dossier de données de l'utilisateur ; la première
  fenêtre l'installe depuis nuget.org (ou `OADUC_NUGET_SOURCE`), chaque paquet vérifié contre le
  SHA-512 épinglé dans `Resources/AvaloniaPackages.json`. Chaque fichier du runtime est vérifié
  contre son SHA-256 épinglé à chaque chargement, sans autre bibliothèque dans son dossier.
  `OADUC_AVALONIA_NO_DOWNLOAD=1` interdit le téléchargement.
- **Le XAML** de chaque fenêtre est une chaîne (`Get-OADUCLauncherWindowXaml`,
  `Get-OADUCAuditLogWindowXaml`), traduite, puis lue à l'exécution
  (`AvaloniaRuntimeXamlLoader.Parse`) : aucun assembly compilé dans le module.
- **La boucle** : chaque fenêtre fait tourner sa propre boucle de dispatcher
  (`Invoke-OADUCWindowLoop`, `Dispatcher.UIThread.MainLoop`) jusqu'à sa fermeture : l'appel bloque.

### Les processus du lanceur

`Start-OADUC` ouvre le lanceur : une tuile par console. Un clic sur une tuile démarre la console
dans un processus PowerShell à elle (`Start-OADUCToolProcess`) : le pwsh de la session, sans son
profil, importe le même OADUC et lance la commande de la tuile dans la langue du lanceur. La ligne
de commande se lit dans la liste des processus (pas de commande encodée).

- Plusieurs consoles peuvent être ouvertes à la fois, une qui échoue ne ferme pas les autres, et
  elles restent ouvertes une fois le lanceur fermé.
- La tuile d'une console ouverte est désactivée jusqu'à la fin de son processus.
- Une console qui ne s'ouvre pas écrit pourquoi dans un fichier temporaire et s'arrête avec le
  code 1 : le lanceur l'affiche (`<commande> did not open: ...`), et le journal technique l'a.

Lancée dans le processus du lanceur, une console tournerait dans sa boucle : les gestionnaires
d'une fenêtre trouveraient les variables d'une autre, et fermer le lanceur arrêterait les consoles
ouvertes depuis lui, leurs fenêtres restées ouvertes sans leur code (HGPM l'a rencontré).

## Principes

- **Aucun mot de passe n'est jamais donné à un outil** : Kerberos pour `smbclient` et les bindings
  Python de Samba (jamais d'invite : pas d'entrée standard, `--use-kerberos=required`), jamais de
  mot de passe en LDAP en clair hors de Windows.
- **Une commande du système n'attend jamais l'utilisateur** : son entrée standard est fermée tout
  de suite, elle est arrêtée après un délai, et le journal technique l'a
  (`Invoke-OADUCNativeCommand`).
- **Les droits sont ceux du domaine** : la console lit ce que le compte peut créer et s'il
  administre le domaine, et laisse le domaine refuser le reste ; seuls les administrateurs du
  domaine écrivent sa configuration (SYSVOL).
- **Une modification passe par une seule porte** : refusée pour un annuaire en lecture seule, ou
  par un add-on, avant que rien ne soit écrit ; une fois faite, elle part dans le journal d'audit.
- **Aucun fichier n'est écrit à moitié** : un fichier de SYSVOL est écrit à côté, puis renommé
  par-dessus l'ancien.
- **Lus comme des données** : les fichiers de configuration sont lus avec
  `Import-PowerShellDataFile`, jamais exécutés.
- **Ce que la console ne connaît pas est conservé** : un paramètre écrit par une console plus
  récente est écarté avec un avertissement, et conservé quand la configuration est de nouveau
  enregistrée ; les ACE qu'elle ne modifie pas sont conservées octet par octet.
