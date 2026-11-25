# Formats de fichiers

Les fichiers qu'OADUC lit et écrit en dehors de l'annuaire : la configuration du domaine, les
paramètres de l'utilisateur, le journal d'audit, le journal technique, les textes de l'interface et
le runtime Avalonia épinglé.

## La configuration du domaine

Un fichier de données PowerShell (`.psd1`) dans le SYSVOL du domaine :
`\\<contrôleur de domaine>\SYSVOL\<domaine>\OADUC\Configuration.psd1`. Il ne contient que les clés
qu'il change ; `Resources/Configuration.psd1` du module a toutes les clés, avec leur valeur par
défaut et le commentaire qui les décrit ([référence de la configuration](../reference/configuration.md)).

```text
Audit     Enabled, Path, Tiers (Tier1, Tier2), Readers, TierReaders (Tier1, Tier2), Purgers, RetentionMonths
Log       Level, RetentionDays, SystemLog
Console   MinimumVersion
View      ShowUnmanaged
AddOns    une table par add-on, à son nom sans OADUC. (Contoso pour OADUC.Contoso)
```

Les deux fichiers sont lus comme des données (`Import-PowerShellDataFile`), jamais exécutés. Les
clés du domaine passent sur les valeurs par défaut, table par table. Une configuration du domaine
qui ne peut pas être lue, qui contient une valeur fausse ou qui exige une console plus récente
(`Console.MinimumVersion`) est laissée de côté avec un avertissement : les valeurs par défaut
s'appliquent. Une clé que cette console ne connaît pas (une version plus récente d'OADUC l'a
écrite) est laissée de côté avec un avertissement, les autres sont utilisées, et elle est gardée
quand la configuration est enregistrée à nouveau.

Quand OADUC l'écrit (`Save-OADUCAddOnConfiguration`), le fichier est en UTF-8 sans BOM, ses clés
triées, ses valeurs des tables, `$true` / `$false`, des nombres, des listes (`@('a', 'b')`) ou des
textes entre apostrophes. Il est vérifié et relu avant de remplacer le fichier, et la modification
est une ligne du journal d'audit (`SaveConfiguration`) :

```powershell
# Configuration of OADUC for the domain hardenbox.labo, for every console of the domain:
# the settings changed from the defaults of the module (Get-OADUCConfiguration shows them all).
# Written by HARDENBOX\Administrator with the console; read as data.
@{
    AddOns = @{
        Contoso = @{
            Required = $true
        }
    }
    Audit = @{
        Path = '\\files.hardenbox.labo\ad-audit'
    }
}
```

Seuls les administrateurs du domaine l'écrivent : SYSVOL laisse Authenticated Users le lire.
[`Get-OADUCConfiguration`](../reference/commands/get-oaducconfiguration.md) dit où il est, et
donne les valeurs utilisées.

## Les paramètres de l'utilisateur

`settings.json`, dans le dossier de configuration de l'utilisateur : `%APPDATA%\OADUC\settings.json`
(Windows), `~/.config/OADUC/settings.json` (Linux). Un objet JSON, en UTF-8 :

```json
{
  "Theme": "Dark",
  "Language": "fr-FR"
}
```

| Clé | Quoi |
|---|---|
| `Theme` | `Dark` ou `Light` : le thème choisi avec le bouton **Mode sombre** / **Mode clair** d'une fenêtre ; sans elle, le thème du système |
| `Language` | la langue choisie dans la liste du lanceur : `Start-OADUC` démarre dans cette langue la fois suivante |

Un fichier qui ne peut pas être lu vaut comme aucun fichier. Les paramètres sont ceux de
l'utilisateur : ceux du domaine sont dans sa configuration. `OADUC_SETTINGS_PATH` donne un autre
fichier (les tests le posent).

## Le journal d'audit

Une ligne JSON par modification, ajoutée seulement, en UTF-8, chaque ligne terminée par un saut de
ligne (LF).

| Où | Fichier |
|---|---|
| le journal central (`Audit.Path`) | `<tier>\<domaine>-<yyyy-MM>-<compte>-<ordinateur>-oaduc.jsonl` |
| les modifications importées (`Import-OADUCAuditLog`) | `<tier>\<domaine>-<yyyy-MM>-<compte>-<ordinateur>-oaduc-imported.jsonl` |
| sans `Audit.Path` | `Audit/<domaine>-<yyyy-MM>.jsonl` dans le dossier de données de l'utilisateur |

Le mois est celui de la modification, en UTC. Dans un nom, chaque caractère autre qu'une lettre,
un chiffre, `.`, `-` ou `_` s'écrit `_` (`HARDENBOX\tiers1` devient `HARDENBOX_tiers1`). `<tier>`
est `Tier0`, `Tier1`, `Tier2` ou `Unassigned`. Un fichier du même nom que le compte ne peut pas
ouvrir (quelqu'un d'autre l'a créé) est laissé tel quel : la ligne va dans un fichier d'un nouveau
nom à côté, `...-oaduc-<8 chiffres hexadécimaux>.jsonl`, et un avertissement le dit.

HGPM écrit son journal d'audit sur le même partage, dans les mêmes dossiers : ses fichiers se
terminent par `.jsonl` sans `-oaduc`, ses lignes sont au format `PSGPOTools.Audit/1`. Chacun
laisse de côté les lignes de l'autre.

Une ligne, montrée ici sur plusieurs lignes (dans le fichier, c'est une seule ligne) :

```json
{
  "Seq": 2,
  "PrevHash": "F635782805E5D8EB93455A73A6C4E0084EDCA3FD3651E41F18FFDF4E4BD286C2",
  "Format": "OADUC.Audit/1",
  "Time": "2026-11-24T14:03:12.4567890Z",
  "Domain": "hardenbox.labo",
  "Server": "dc.hardenbox.labo",
  "Account": "HARDENBOX\\Administrator",
  "AccountSid": "S-1-5-21-1004336348-1177238915-682003330-500",
  "Computer": "ADMIN01",
  "Action": "SaveConfiguration",
  "Target": "\\\\dc.hardenbox.labo\\SYSVOL\\hardenbox.labo\\OADUC\\Configuration.psd1",
  "ObjectClass": null,
  "ObjectName": null,
  "Tier": "Tier0",
  "Details": { "Removed": false }
}
```

| Champ | Quoi |
|---|---|
| `Seq` | le numéro de la ligne dans son fichier : 1, 2... |
| `PrevHash` | le SHA-256 de la ligne précédente de son fichier (ses octets UTF-8, sans le saut de ligne), en hexadécimal majuscule ; vide pour la première ligne |
| `Format` | `OADUC.Audit/1` |
| `Time` | quand, en UTC (ISO 8601) |
| `Domain` | le nom DNS du domaine |
| `Server` | le contrôleur de domaine d'où l'annuaire a été lu ; `null` pour un annuaire en mémoire |
| `Account` | le compte de l'annuaire qui a fait la modification (`DOMAINE\nom`) ; l'utilisateur de la session quand l'annuaire n'en a pas |
| `AccountSid` | le SID de ce compte, lu avec ses groupes quand il y a un journal central ; `null` sinon |
| `Computer` | l'ordinateur d'où la modification a été faite |
| `Action` | quoi : une action du [journal d'audit](../features/audit-log.md#les-modifications) (`SaveConfiguration`, `NewUser`, `MoveObject`, `AddGroupMember`...) |
| `Target` | sur quoi : le nom distinctif d'un objet, le chemin de la configuration, le dossier du journal |
| `ObjectClass`, `ObjectName` | la classe (`user`, `group`, `computer`, `contact`, `organizationalUnit`...) et le nom de l'objet modifié ; `null` pour une autre modification |
| `Tier` | le tier du compte dans le journal central ; `null` sans journal central |
| `Details` | comment : ce que la modification a posé (`Removed` pour la configuration, les groupes des rôles pour le partage, les mois archivés pour la rétention, `UserAccountControl` avant et après pour un compte, `From` et `To` pour un objet renommé ou déplacé, les `Members` ajoutés ou retirés, les attributs d'un nouvel objet, jamais un mot de passe), et ce qu'ajoutent les add-ons (leur point d'accroche `AuditEntry`) |
| `ImportedBy`, `ImportedBySid`, `ImportedFrom` | seulement dans les lignes écrites par `Import-OADUCAuditLog` : le compte qui a importé la ligne, son SID, et le fichier d'où elle vient ; une telle ligne n'a pas de `AccountSid` |

`Seq` et `PrevHash` sont en tête de la ligne. La première ligne d'un fichier a le `Seq` 1, et
chaque ligne suivante le `Seq` de la précédente plus 1 ; une ligne qui suit une ligne sans `Seq`
repart de 1. OADUC lit les 64 derniers Ko d'un fichier pour trouver sa dernière ligne, puis ajoute
la nouvelle ligne en une seule écriture. Le lecteur vérifie chaque ligne avec la précédente, le
dossier et le propriétaire de son fichier : *Vérifiée*, *Altérée*, *Non chaînée*, *Tier
différent*, *Propriétaire différent* ([journal d'audit](../features/audit-log.md)).

Une modification qui ne peut pas être écrite dans le journal attend dans `audit-waiting.jsonl`,
dans le dossier du journal technique : une ligne JSON par modification, avec `Folder` (le dossier
du journal), `Name` (son fichier) et `Line` (la ligne, pas encore chaînée). Les lignes en attente
sont écrites d'abord, avec la modification suivante.

**Exporter en CSV...** de la fenêtre du journal d'audit écrit un fichier CSV, en UTF-8, avec les
colonnes `Time` (UTC, ISO 8601), `Domain`, `Server`, `Account`, `Computer`, `Action`, `Target`,
`Tier`, `ObjectClass`, `ObjectName`, `Check`, `ImportedBy` et `Details` (JSON).

La rétention (`Invoke-OADUCAuditRetention`) met les fichiers d'un mois ancien dans
`Archive\audit-oaduc-<yyyy-MM>.zip`, avec leur dossier.

## Le journal technique

| | |
|---|---|
| Où | `%LOCALAPPDATA%\OADUC\Logs` (Windows), `~/.local/share/OADUC/Logs` (Linux, `$XDG_DATA_HOME/OADUC/Logs` quand elle est définie) |
| Fichiers | `oaduc-<yyyy-MM-dd>.log`, le jour en UTC ; UTF-8, LF |
| Quoi | `Log.Level` : `Error`, `Warning` (par défaut), `Information` (les commandes qui échouent), `Verbose` (chaque commande) |
| Combien de temps | `Log.RetentionDays` jours (30) : la première fois que la console y écrit, elle supprime les fichiers plus anciens ; 0 les garde |

Une entrée est une ligne : l'heure en UTC à la milliseconde, le niveau en majuscules sur 11
caractères, ce qui l'a écrite (`LDAP`, `Launcher`, `Add-ons`, `Audit log`, le nom d'une commande du
système...) sur 12 caractères, puis le message. En dessous, en retrait de quatre espaces, ses
détails (`Nom: valeur`, une ligne chacun), et pour une erreur son exception et l'endroit où elle
s'est produite (`at` et les lignes de sa pile de script) :

```text
2026-11-24T09:14:03.512Z ERROR       LDAP         LDAP connection to dc.hardenbox.labo:389 failed: The LDAP server is unavailable. The server cannot be reached: check the name (dc.hardenbox.labo), the DNS and that port 389 is open.
    Exception: System.Management.Automation.MethodInvocationException: The LDAP server is unavailable.
    at New-OADUCLdapConnection, .../OADUC.psm1: line ...
2026-11-24T09:15:40.077Z INFORMATION smbclient    Exit code 1.
    Command: smbclient //files.hardenbox.labo/ad-audit --use-kerberos=required -c ls
    Error: NT_STATUS_ACCESS_DENIED listing \*
```

Les erreurs et les avertissements vont aussi dans le journal du système (événements 3000 et 2000).
`OADUC_LOG_PATH` donne un autre dossier, `OADUC_DATA_PATH` un autre dossier de données (les tests
les posent).

## Les textes de l'interface { #les-textes-de-linterface }

`Resources/Strings/<culture>.psd1`, un fichier par langue (`fr-FR.psd1`) : un fichier de données
PowerShell, en UTF-8, une table dont les clés sont les textes tels que le code et le XAML les
écrivent, en anglais, et dont les valeurs sont leur traduction. `{0}`, `{1}`... sont les valeurs
que reçoit un texte, à la même place dans les deux.

```powershell
@{
    'Choose a console' = 'Choisissez une console'
    '{0} did not open: {1}' = '{0} ne s''est pas ouvert : {1}'
}
```

Les langues de l'interface sont `en-US` et une par fichier. Une culture prend son fichier, sinon le
fichier de sa langue (`fr-CA` prend `fr-FR.psd1`), sinon l'anglais. Un texte sans traduction
s'affiche en anglais, jamais vide. Un nouveau fichier est une nouvelle langue : dans la liste du
lanceur, et dans
[`Get-OADUCInterfaceLanguage -ListAvailable`](../reference/commands/get-oaducinterfacelanguage.md).
Un test vérifie que chaque fichier traduit chaque texte du code et du XAML, avec les mêmes valeurs.

## AvaloniaPackages.json { #avaloniapackagesjson }

`Resources/AvaloniaPackages.json` épingle le runtime Avalonia des fenêtres : les paquets NuGet dont
il est fait, et chaque fichier du runtime de chaque plateforme.

```json
{
  "Source": "nuget.org flat container; Sha512 = SHA-512 of the .nupkg (base64), ...",
  "Packages": [
    {
      "Id": "Avalonia",
      "Version": "11.2.3",
      "Assets": "Managed",
      "Rids": ["win-x64", "win-arm64", "linux-x64", "linux-arm64", "osx"],
      "Sha512": "PhyaJ4WI1AggsCMHYrFuwTjJqUs3bU2lBp7GudG61HLytHrx0m9NoVBzYOZr4TDts7HaBXh0hj8am03TrM55EQ=="
    }
  ],
  "Files": {
    "win-x64": {
      "Avalonia.Base.dll": "0A26167EE7870E6070E7255D9F08BE9FD6CC58CB04554DCCDB07357F2B8E29C8"
    }
  }
}
```

| Clé | Quoi |
|---|---|
| `Packages` | les 21 paquets : `Id` et `Version`, `Rids` les runtimes qui en ont besoin, `Sha512` le SHA-512 du `.nupkg` en Base64 |
| `Assets` | ce qui est pris d'un paquet : `Managed` ses assemblies (`lib/net8.0`, sinon `net6.0`, `net5.0` ou `netstandard2.0`), `Native` ses bibliothèques du runtime (`runtimes/<rid>/native`), `Both` les deux |
| `Files` | pour chaque runtime (`win-x64`, `win-arm64`, `linux-x64`, `linux-arm64`, `osx`), chaque fichier du runtime et son SHA-256 en hexadécimal |

Un paquet dont le SHA-512 diffère n'est pas extrait. Un runtime n'est chargé que si chacun de ses
fichiers a son SHA-256, sans autre bibliothèque (`.dll`, `.so`, `.dylib`) à côté.
`CI/Update-AvaloniaFiles.ps1` réécrit `Files` après un changement des paquets. Le dossier d'un
runtime installé a un `packages.json` : l'`Id`, la `Version` et le `Sha512` des paquets dont il est
fait.
