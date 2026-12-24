# OADUC

**OADUC** (Open Active Directory Users and Computers) est une console pour les utilisateurs et
les ordinateurs d'un domaine, dans l'esprit d'Utilisateurs et ordinateurs Active Directory, écrite
en PowerShell 7 avec une interface [Avalonia](https://avaloniaui.net/). Elle fonctionne sous
**Windows et Linux**, et travaille aussi bien avec les domaines **Samba AD** qu'avec ceux
d'**Active Directory**.

!!! warning "OADUC va être inclus dans HGPM"
    Les consoles et les commandes d'OADUC arrivent avec la prochaine version de
    [HGPM](https://jm2k69.github.io/PSGPOTools/fr/), le module dont il est dérivé : un seul module pour les
    stratégies de groupe et les objets d'un domaine. OADUC aura alors une dernière version, la 0.1.1, et
    ne sera plus développé à part.

    - D'ici là, rien ne change : OADUC 0.1.0 reste sur la PowerShell Gallery et fonctionne tel quel.
    - Les noms des commandes vont changer : `Get-OADUCObject` deviendra `Get-PSGPOObject`.
    - HGPM ne lira pas la configuration d'OADUC : sa documentation dira comment recopier les rôles de la
      délégation et les serveurs DHCP.

!!! info "La première release : les fondations et les consoles"
    OADUC 0.1.0 a ses fondations (lot 0) : l'accès au domaine, sa configuration, les
    journaux, le journal d'audit, les add-ons, les mises à jour et le lanceur ; les consoles des
    utilisateurs et des ordinateurs et des paramètres de mot de passe (lot 1) ; LAPS (lot 2) ; les
    autorisations, la délégation de contrôle et ses rôles (lot 3) ; le DNS du domaine, en LDAP
    (lot 4) ; les serveurs DHCP de Windows, Kea et ISC dhcpd (lot 5) ; Sites et services et l'Éditeur de
    l'annuaire (lot 6) : voir [la feuille de route](#feuille-de-route).

![Le lanceur](assets/screenshots/01-launcher.fr.png)

## Dérivé de HGPM

OADUC est dérivé de [HGPM](https://jm2k69.github.io/PSGPOTools/fr/) (PSGPOTools), un module du
même auteur pour Samba AD et Active Directory. Ses fondations ont été copiées de HGPM, renommées, et
adaptées aux objets de l'annuaire : le fichier `NOTICE` du module dit lesquelles. Les deux sont sous licence Apache 2.0. Les deux peuvent écrire leur journal
d'audit sur le même partage ([à côté de HGPM](features/audit-log.md#a-cote-de-hgpm)).

## Ce qu'il apporte

<div class="grid cards" markdown>

- **Utilisateurs et ordinateurs**

    La console du domaine, comme Utilisateurs et ordinateurs Active Directory : l'arborescence, les
    objets, la recherche, les propriétés ; Nouveau, les comptes et leurs mots de passe (générés
    aussi longs que leur PSO le demande), Déplacer, Supprimer, Renommer, les membres des groupes,
    dans les menus d'un clic droit.
    [Utilisateurs et ordinateurs](features/users-and-computers.md)

- **Paramètres de mot de passe**

    Les stratégies de mot de passe affinées (PSO) du domaine, comme le Centre d'administration
    Active Directory les gère : créées, modifiées, appliquées et supprimées, et celle qu'obtient un
    utilisateur ou un groupe, et pourquoi, sur Windows comme sur Samba AD.
    [Paramètres de mot de passe](features/password-settings.md)

- **Le lanceur**

    `Start-OADUC` : une tuile pour chaque console d'OADUC, dans la langue et le thème choisis pour
    toutes : les utilisateurs et les ordinateurs, les paramètres de mot de passe, le journal d'audit.
    [Le lanceur](features/launcher.md)

- **Journal d'audit**

    Ce que les consoles et les commandes ont modifié dans le domaine, activé par défaut : qui,
    quand, d'où, sur quel objet. Central sur un partage, un dossier par tier, chaque ligne
    chaînée à la précédente et vérifiée à la lecture ; filtré et exporté en CSV.
    [Journal d'audit](features/audit-log.md)

- **L'annuaire d'un domaine**

    `Get-OADUCDirectory` lit le domaine, ses unités d'organisation et ses conteneurs comme
    Utilisateurs et ordinateurs Active Directory les montre, avec les droits du compte, en LDAP,
    depuis Windows et Linux.
    [Premiers pas](getting-started/first-steps.md#lire-le-domaine)

- **La configuration du domaine**

    Une configuration pour toutes les consoles du domaine, dans son SYSVOL
    (`SYSVOL\<domaine>\OADUC\Configuration.psd1`) : seuls ses administrateurs l'écrivent, et elle
    est lue comme des données, jamais exécutée ; modifiée dans une fenêtre, les groupes du tiers 1
    qui ne voient que ce qu'ils gèrent parmi ses paramètres.
    [Configuration](reference/configuration.md#fenetre-configuration)

- **Journaux**

    Le journal technique de chaque ordinateur, pour trouver la cause d'une erreur, et le journal du
    système (le journal d'événements de Windows, syslog/journald), pour un SIEM.
    [Le journal du système](features/audit-log.md#journal-du-systeme)

- **Add-ons et mises à jour**

    Des modules à côté d'OADUC qui le complètent (étiquette `OADUCAddOn`, contrat 1 : le logo des
    fenêtres, une vérification avant chaque modification, ce qu'ils savent d'une modification dans
    le journal d'audit), et les versions plus récentes de la PowerShell Gallery signalées à
    l'import.
    [Add-ons](technical/add-ons.md)

</div>

## En bref

| | |
|---|---|
| **Fonctionne sous** | Windows 10/11 et Server, Linux (Debian, Ubuntu, RHEL…), avec PowerShell 7.4 ou plus |
| **Domaines** | Samba AD et Active Directory (contrôleurs de domaine Windows Server) |
| **Annuaire** | LDAP (System.DirectoryServices.Protocols), Kerberos ; LDAPS avec un mot de passe |
| **SYSVOL** | le chemin UNC sous Windows ; `smbclient` sous Linux |
| **Journal d'audit sur un partage** | le chemin UNC sous Windows ; `smbclient` et les bindings Python de Samba sous Linux |
| **Interface** | Avalonia 11, installé à la première ouverture d'une fenêtre ; en anglais et en français |

## La feuille de route { #feuille-de-route }

| Lot | Contenu | |
|---|---|---|
| 0 | Les fondations : la plateforme, LDAP, SYSVOL, la configuration du domaine, les journaux, les langues, le journal d'audit, les add-ons, les mises à jour, le lanceur | cette version |
| 1 | La console des utilisateurs et des ordinateurs, comme Utilisateurs et ordinateurs Active Directory (dsa.msc) : l'arborescence des unités d'organisation et des conteneurs, les objets, la recherche, leurs propriétés et leurs actions | cette version |
| 2 | LAPS : les mots de passe de Windows LAPS (chiffrés aussi) et de l'ancien LAPS, dans les propriétés d'un ordinateur | cette version |
| 3 | La délégation par rôles (RBAC) : la page Sécurité et son éditeur, la délégation de contrôle, ce qu'un compte gère, les rôles du domaine et la console Délégation et rôles | cette version |
| 4 | Le DNS, en LDAP : le Gestionnaire DNS, ses zones et enregistrements lus et écrits, leurs autorisations, la délégation du DNS | cette version |
| 5 | Le DHCP : la console DHCP, les étendues, baux, réservations et options de Windows Server (MS-DHCPM), Kea (REST) et ISC dhcpd (OMAPI), l'autorisation des serveurs | cette version |
| 6 | Sites et services, comme dssite.msc : les sites, sous-réseaux, liens de sites et leurs plannings, ponts, serveurs et connexions ; l'Éditeur de l'annuaire, l'équivalent d'ADSI Edit : chaque contexte de nommage, ses entrées et leurs attributs | cette version |

Chaque console arrive comme une tuile du lanceur, et comme une commande.

## Par où commencer

1. [Installer le module](getting-started/installation.md) et ce qu'il demande sur votre plateforme.
2. [Ouvrir le lanceur](getting-started/first-steps.md) et lire votre domaine.
3. Mettre le [journal d'audit](features/audit-log.md) sur un partage, pour toutes les consoles du
   domaine.
