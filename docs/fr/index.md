# OADUC

**OADUC** (Open Active Directory Users and Computers) est une console pour les utilisateurs et
les ordinateurs d'un domaine, dans l'esprit d'Utilisateurs et ordinateurs Active Directory, écrite
en PowerShell 7 avec une interface [Avalonia](https://avaloniaui.net/). Elle fonctionne sous
**Windows et Linux**, et travaille aussi bien avec les domaines **Samba AD** qu'avec ceux
d'**Active Directory**.

!!! warning "Une version alpha : les fondations"
    OADUC 0.1.0-alpha a ses fondations (lot 0) : l'accès au domaine, sa configuration, les
    journaux, le journal d'audit, les add-ons, les mises à jour et le lanceur. La console des
    utilisateurs et des ordinateurs arrive avec le lot suivant : voir [la feuille de
    route](#feuille-de-route).

![Le lanceur](assets/screenshots/01-launcher.fr.png)

## Dérivé de HGPM

OADUC est dérivé de [HGPM](https://jm2k69.github.io/PSGPOTools/fr/) (PSGPOTools), la console de
gestion des stratégies de groupe pour Samba AD et Active Directory. Ses fondations ont été copiées
de HGPM, renommées, et adaptées aux objets de l'annuaire au lieu des GPO : le fichier `NOTICE` du
module dit lesquelles. Les deux sont sous licence Apache 2.0. Les deux peuvent écrire leur journal
d'audit sur le même partage ([à côté de HGPM](features/audit-log.md#a-cote-de-hgpm)).

## Ce qu'apporte le lot 0

<div class="grid cards" markdown>

- **Le lanceur**

    `Start-OADUC` : une tuile pour chaque console d'OADUC, dans la langue et le thème choisis pour
    toutes. Pour l'instant une tuile : le journal d'audit.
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
    est lue comme des données, jamais exécutée.
    [Configuration](reference/configuration.md)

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
| 1 | La console des utilisateurs et des ordinateurs : l'arborescence des unités d'organisation, les objets, la recherche, leurs propriétés et leurs actions ; la console des stratégies de mot de passe (PSO) de HGPM | la suivante |
| 2 | LAPS | |
| 3 | La délégation par rôles (RBAC) : l'éditeur d'ACL et la délégation de HGPM | |
| 4 | Le DNS, en LDAP | |
| 5 | Le DHCP : Windows Server, Kea (REST), ISC dhcpd | |

Chaque console arrive comme une tuile du lanceur, et comme une commande.

## Par où commencer

1. [Installer le module](getting-started/installation.md) et ce qu'il demande sur votre plateforme.
2. [Ouvrir le lanceur](getting-started/first-steps.md) et lire votre domaine.
3. Mettre le [journal d'audit](features/audit-log.md) sur un partage, pour toutes les consoles du
   domaine.
