# Installation

OADUC est un module PowerShell. Il demande **PowerShell 7.4 ou plus** sur toutes les
plateformes ; le reste dépend de la plateforme.

## Le module

OADUC n'est pas encore sur la PowerShell Gallery : construisez-le depuis le dépôt (la branche
`main`).

=== "Depuis le dépôt"

    ```powershell
    git clone https://github.com/JM2K69/OADUC.git
    cd OADUC
    pwsh -File CI/03_Build.ps1          # construit OADUC/OADUC.psm1 depuis Code/
    Import-Module ./OADUC/OADUC.psd1
    ```

=== "PowerShell Gallery"

    Une fois publié, avec PSResourceGet, le module de PowerShell 7.4 et suivants qui remplace
    PowerShellGet (`Install-Module`). OADUC est une version alpha : `-Prerelease`.

    ```powershell
    Install-PSResource -Name OADUC -Prerelease -Scope CurrentUser
    Import-Module OADUC
    ```

## Le runtime Avalonia { #le-runtime-avalonia }

Les fenêtres fonctionnent sur Avalonia 11. Ses assemblies ne sont pas livrées avec le module : à
la première ouverture d'une fenêtre, OADUC télécharge les 21 paquets NuGet de
`Resources/AvaloniaPackages.json` pour le runtime de l'ordinateur (`win-x64`, `win-arm64`,
`linux-x64`, `linux-arm64`, `osx`), vérifie chacun avec son SHA-512 épinglé (l'empreinte du
catalogue nuget.org) avant d'extraire quoi que ce soit, puis chaque fichier du runtime avec son
SHA-256 épinglé, et les met en place d'un coup. OADUC vérifie de nouveau ces fichiers à chaque
chargement, et refuse une bibliothèque ajoutée à côté.

- Ils vont dans le dossier du module (`Avalonia/bin/<rid>`) quand on peut y écrire, sinon dans le
  dossier de données de l'utilisateur (`%LOCALAPPDATA%\OADUC\Avalonia` sous Windows,
  `~/.local/share/OADUC/Avalonia` sous Linux).
- `OADUC_AVALONIA_NO_DOWNLOAD=1` interdit le téléchargement (ordinateurs hors ligne : les
  [archives hors ligne](offline.md) de chaque release ont le runtime).
- `OADUC_NUGET_SOURCE` les prend dans un flux NuGet interne, ou un dossier de fichiers `.nupkg`,
  au lieu de nuget.org ; les empreintes épinglées s'appliquent de même
  ([installation hors ligne](offline.md#un-flux-nuget-interne)). Un téléchargement est essayé
  trois fois, deux minutes chacune.
- `Avalonia/Get-AvaloniaBinaries.ps1` les installe à l'avance, ou pour un autre ordinateur. Il
  charge le module : depuis le dépôt, construisez-le d'abord (`CI/03_Build.ps1`).

```powershell
./OADUC/Avalonia/Get-AvaloniaBinaries.ps1 -Rid linux-x64
```

Les commandes qui n'ouvrent pas de fenêtre (`Get-OADUCDirectory`, `Get-OADUCAuditLog`,
`Invoke-OADUCAuditRetention`…) n'ont jamais besoin d'Avalonia.

## Windows

| Besoin | Pourquoi | Comment |
|---|---|---|
| Un compte du domaine | OADUC lit le domaine avec l'identité de la session (Kerberos) | ouvrez une session avec, ou donnez `-Credential` |

Rien d'autre : LDAP passe par la bibliothèque de Windows (une session signée et chiffrée), SYSVOL et
le partage du journal d'audit par leur chemin UNC (`\\dc\SYSVOL\domaine\OADUC`), avec l'identité de
la session.

!!! warning "Une session ouverte en SSH avec une clé"
    Une session OpenSSH ouverte avec une clé n'a pas d'identifiants réseau (ouverture S4U) : les
    connexions LDAP échouent et SYSVOL est inaccessible. Lancez OADUC dans une session
    interactive, ou en SSH avec un mot de passe.

!!! note "-Credential sous Windows"
    Sous Windows, un domaine lu avec `-Credential` est lu avec ce compte dans l'annuaire **et dans
    SYSVOL** : OADUC ouvre une connexion SMB à `\\<dc>\SYSVOL` avec lui, comme
    `net use \\<dc>\SYSVOL /user:...`. Windows n'a qu'un compte par serveur dans une session : si
    la session atteint déjà ce serveur avec un autre compte, OADUC le dit
    (`net use \\<dc>\* /delete` ferme ces connexions).

## Linux

| Besoin | Pourquoi | Debian / Ubuntu | RHEL / Fedora |
|---|---|---|---|
| Bibliothèque cliente OpenLDAP | LDAP depuis .NET | `apt install libldap2` | `dnf install openldap` |
| Module SASL GSSAPI | Kerberos sur LDAP | `apt install libsasl2-modules-gssapi-mit` | `dnf install cyrus-sasl-gssapi` |
| Client Kerberos | le ticket qu'utilise OADUC (`kinit`), et sa vérification (`klist`) | `apt install krb5-user` | `dnf install krb5-workstation` |
| `smbclient` | lire et écrire SYSVOL (la configuration du domaine), lire le journal d'audit sur un partage, archiver ses anciens mois | `apt install smbclient` | `dnf install samba-client` |
| `python3`, les bindings Python de Samba | écrire le journal d'audit sur un partage (en ajout seul), lire les propriétaires de ses fichiers, préparer le partage (`Initialize-OADUCAuditShare`) | `apt install python3-samba` | `dnf install python3-samba` |
| Une session graphique | les fenêtres (X11, ou Wayland avec XWayland) | | |

OADUC s'authentifie en **Kerberos** : prenez d'abord un ticket, et donnez le contrôleur de
domaine par son nom DNS (Kerberos demande le nom, pas l'adresse IP).

```bash
kinit administrator@HARDENBOX.LABO
klist
```

OADUC vérifie le ticket (`klist -s`) avant d'atteindre SYSVOL ou de modifier le domaine : un ticket
expiré l'arrête avant que rien ne soit écrit. Aucun mot de passe n'est jamais donné à `smbclient`,
ni envoyé en LDAP en clair : avec `-Credential`, utilisez `-UseSsl` (LDAPS). SYSVOL et le partage du
journal d'audit ne s'atteignent qu'en Kerberos : un domaine lu avec `-Credential` ne peut pas lire
la configuration du domaine, les valeurs par défaut s'appliquent.

## Vérifier l'installation

```powershell
Import-Module OADUC
Get-Command -Module OADUC        # les 15 commandes publiques
Get-OADUCDirectory -Server dc.hardenbox.labo | Select-Object DomainName, ServerType, Account, Source
```

Sous Linux, sans la bibliothèque OpenLDAP, `Get-OADUCDirectory` dit quoi installer ; sans le module
SASL GSSAPI ou sans ticket, l'erreur de la connexion le dit aussi.

## Mises à jour { #mises-a-jour }

L'import du module donne sa version, et la commande qui installe une version plus récente quand la
PowerShell Gallery en a une :

```text
PS> Import-Module OADUC
OADUC 0.1.0-alpha
OADUC 0.1.1-alpha is available on the PowerShell Gallery: Update-PSResource -Name OADUC -Prerelease, then open a new PowerShell session. (Test-OADUCUpdate for the details; OADUC_SKIP_UPDATE_CHECK=1 skips this check.)
```

L'import lit la Gallery au plus une fois par jour (`UpdateCheck.json` dans le dossier de données
local de l'utilisateur, `OADUC`), et attend 8 secondes au plus : sans réseau, il ne donne que la
version, et ne réessaie pas avant une heure. Il ne la lit pas dans une CI, dans une session lancée
avec `-NonInteractive`, ni avec `OADUC_SKIP_UPDATE_CHECK=1`. La nouvelle version sert à une
nouvelle session PowerShell : celle en cours garde le module qu'elle a importé.

`Test-OADUCUpdate` dit si une version plus récente d'OADUC est publiée sur la PowerShell Gallery,
et donne la commande qui l'installe. Elle compare la version chargée à la dernière de la Gallery
comme des versions sémantiques : `0.1.4-alpha` passe avant `0.1.4-beta`, elle-même avant `0.1.4`.
Les préversions comptent quand la version chargée en est une (ou avec `-Prerelease`).

```powershell
Test-OADUCUpdate
# Name             : OADUC
# InstalledVersion : 0.1.0-alpha
# LatestVersion    : 0.1.1-alpha
# UpdateAvailable  : True
# UpdateCommand    : Update-PSResource -Name OADUC -Prerelease

if (Test-OADUCUpdate -Quiet) { Update-PSResource -Name OADUC -Prerelease }
```

Les [add-ons](../technical/add-ons.md) installés depuis la Gallery se mettent à jour avec OADUC :
la commande les nomme (`Update-PSResource -Name OADUC, OADUC.Contoso`), et `Test-OADUCUpdate`
donne leurs versions dans `AddOns`. Avec un add-on dont le paquet apporte OADUC, OADUC se met à
jour avec ce paquet : l'import ne propose pas la Gallery, et `Test-OADUCUpdate` nomme l'add-on dans
`Package`.

### Mettre à jour OADUC

1. **Fermez** les fenêtres d'OADUC (`Start-OADUC`, `Show-OADUCAuditLog`) et les sessions
   PowerShell qui l'ont importé : une session garde le module qu'elle a importé.
2. **Installez** la nouvelle version, comme le module a été installé :

    === "PowerShell Gallery"

        ```powershell
        Update-PSResource -Name OADUC -Prerelease
        ```

        La nouvelle version s'installe à côté de l'ancienne (un dossier par version dans
        `Modules/OADUC`). Un module installé pour tous les utilisateurs (`-Scope AllUsers`) se met
        à jour en administrateur, avec `-Scope AllUsers` (`sudo pwsh` sous Linux).

    === "Depuis le dépôt"

        ```bash
        cd OADUC
        git pull
        pwsh -File CI/03_Build.ps1
        ```

        L'import d'une copie du dépôt propose ensuite `Install-PSResource` : il installe la version
        de la Gallery à côté de la copie, qui garde la sienne.

3. **Vérifiez** dans une nouvelle session PowerShell : l'import donne la nouvelle version, sans la
   ligne `is available`.

    ```powershell
    Import-Module OADUC
    Get-PSResource -Name OADUC          # les versions installées
    ```

4. Si besoin, **supprimez** une ancienne version : `Uninstall-PSResource -Name OADUC -Version <version>`.

Les changements de chaque version sont dans le [journal des modifications](../changelog.md).
