# Journal d'audit

`Show-OADUCAuditLog` (ou la tuile **Journal d'audit** de `Start-OADUC`) montre le journal d'audit
d'OADUC : chaque modification acceptée par le domaine, depuis une console ou une commande, la plus
récente d'abord. Qui, quand, depuis quel ordinateur, sur quel contrôleur de domaine, quoi et sur
quel objet. Il ne demande aucun droit sur le domaine : seulement la lecture du dossier du journal.

```powershell
Show-OADUCAuditLog
Show-OADUCAuditLog -Path \\fichiers\ad-audit                 # un autre dossier
Show-OADUCAuditLog -Server dc.hardenbox.labo -Language fr-FR
```

![Le journal d'audit](../assets/screenshots/03-audit-log.fr.png)

## Les modifications { #les-modifications }

| Colonne | |
|---|---|
| **Heure** | quand, à l'heure de l'ordinateur (le journal garde l'UTC) |
| **Compte** | le compte de l'annuaire qui a fait la modification |
| **Action** | quoi, par son nom : *Configuration enregistrée*, *Partage du journal d'audit préparé*... |
| **Objet** | l'objet modifié, sinon la cible : un nom distinctif, la configuration, le partage |
| **Type** | la classe de l'objet : utilisateur, groupe, ordinateur, unité d'organisation... |
| **Tier** | le dossier du journal central où elle est : Tier 0, 1, 2, Sans tier |
| **Vérification** | si la modification est celle que son compte a écrite : *Vérifiée*, *Altérée*, *Tier différent*, *Propriétaire différent*, *Non chaînée* ([plus bas](#un-journal-fiable)) |
| **Ordinateur**, **Domaine** | d'où, sur quel domaine |

- **La période** : les dernières 24 heures, 7 jours, 30 jours (au départ) ou tout.
- **Le domaine** et **l'action** : ceux que contient le journal.
- **La recherche** lit tous les textes d'une modification, détails compris : chaque mot doit être
  trouvé (`administrator configuration`).
- **Les détails** de la modification choisie : tout ce que le journal en garde, comme le
  contrôleur de domaine, la cible, la vérification de sa ligne et sa raison, qui l'a importée, et
  ses détails (les groupes des rôles d'un partage préparé, les mois archivés...). Un
  [add-on](../technical/add-ons.md) peut ajouter à ses détails ce qu'il sait d'une modification.
- **Exporter en CSV...** : les modifications affichées, telles qu'elles sont filtrées, l'heure en
  UTC (ISO 8601), les détails en JSON.

![Les détails d'une modification](../assets/screenshots/04-audit-log-details.fr.png)

Les actions des fondations, puis celles des [utilisateurs et ordinateurs](users-and-computers.md),
depuis la console ou ses commandes :

| Action | Affichée comme | Écrite par |
|---|---|---|
| `SaveConfiguration` | Configuration enregistrée | la configuration du domaine écrite (`Save-OADUCAddOnConfiguration`) |
| `InitializeAuditShare` | Partage du journal d'audit préparé | `Initialize-OADUCAuditShare` |
| `PurgeAuditLog` | Anciens mois du journal d'audit archivés | `Invoke-OADUCAuditRetention` |
| `EnableAccount`, `DisableAccount` | Compte activé, Compte désactivé | Activer le compte, Désactiver le compte ; `Enable-OADUCAccount`, `Disable-OADUCAccount` |
| `UnlockAccount` | Compte déverrouillé | Réinitialiser le mot de passe, le compte déverrouillé ; `Unlock-OADUCAccount` |
| `ResetPassword` | Mot de passe réinitialisé | Réinitialiser le mot de passe ; `Set-OADUCAccountPassword` ; jamais le mot de passe |
| `NewUser`, `NewGroup`, `NewComputer`, `NewContact`, `NewOrganizationalUnit` | Utilisateur créé, Groupe créé, Ordinateur créé, Contact créé, Unité d'organisation créée | Nouveau ; `New-OADUCUser`, `New-OADUCGroup`... |
| `RenameObject`, `MoveObject`, `RemoveObject` | Objet renommé, Objet déplacé, Objet supprimé | Renommer, Déplacer, Supprimer ; `Rename-OADUCObject`, `Move-OADUCObject`, `Remove-OADUCObject` |
| `SetDeletionProtection` | Protection contre la suppression accidentelle modifiée | Supprimer un objet protégé ; `Set-OADUCObject` |
| `AddGroupMember`, `RemoveGroupMember` | Membres ajoutés à un groupe, Membres retirés d'un groupe | Ajouter à un groupe, Membres, Membre de ; `Add-OADUCGroupMember`, `Remove-OADUCGroupMember` |
| `NewPasswordPolicy`, `SetPasswordPolicy`, `RemovePasswordPolicy` | Stratégie de mot de passe créée, Stratégie de mot de passe modifiée, Stratégie de mot de passe supprimée | les stratégies de mot de passe affinées (PSO) : `New-`, `Set-`, `Remove-OADUCFineGrainedPasswordPolicy`, `Add-`, `Remove-OADUCFineGrainedPasswordPolicySubject` ; ce qui a changé, les sujets ajoutés et retirés |
| `ReadLapsPassword`, `SetLapsPasswordExpiration` | Mot de passe LAPS lu, Expiration du mot de passe LAPS modifiée | `Get-OADUCLapsPassword` (une lecture qui donne un mot de passe, jamais le mot de passe), `Set-OADUCLapsPasswordExpiration` |
| `AddPermission`, `RemovePermission`, `SetOwner`, `SetInheritance` | Autorisation ajoutée, Autorisation supprimée, Propriétaire modifié, Héritage des autorisations modifié | `Add-OADUCObjectPermission`, `Remove-OADUCObjectPermission` (le compte et l'entrée en SDDL), `Set-OADUCObjectOwner` (le propriétaire avant et après), `Disable-OADUCObjectInheritance`, `Enable-OADUCObjectInheritance` |

## Où est le journal { #ou-est-le-journal }

Le dossier est `Audit.Path` de la [configuration du domaine](../reference/configuration.md) : la
fenêtre lit le domaine une fois affichée (`-Server`, sinon le domaine de l'ordinateur). Sans
domaine, ou quand la configuration ne donne pas de dossier, c'est le dossier `Audit` des données du
compte (`%LOCALAPPDATA%\OADUC\Audit` sous Windows, `~/.local/share/OADUC/Audit` sous Linux), que
seules ses consoles écrivent : le sous-titre de la fenêtre le dit. **Parcourir...** et
**Actualiser** lisent un autre dossier, ou relisent le même.

Le journal est **activé par défaut** : `Audit.Enabled = $false` dans la configuration du domaine
l'arrête, les modifications étant toujours faites.

[`Get-OADUCAuditLog`](../reference/commands/get-oaducauditlog.md) donne les mêmes modifications à
un script. Sans `-Path`, il lit `Audit.Path` de la configuration du dernier domaine lu dans la
session (`Get-OADUCDirectory`), sinon le dossier du compte.

```powershell
$null = Get-OADUCDirectory -Server dc.hardenbox.labo
Get-OADUCAuditLog -After (Get-Date).AddDays(-7) | Format-Table Time, Account, Action, Target, Tier, Check
Get-OADUCAuditLog -Path \\fichiers\ad-audit -Action PurgeAuditLog, InitializeAuditShare -Account '*admin*'
```

## Le journal central, un dossier par tier { #journal-central }

Un journal partagé par les consoles est sur **un partage d'un serveur de fichiers**, `Audit.Path`
de la configuration du domaine. Pas SYSVOL : il est copié sur chaque contrôleur de domaine (DFSR),
le journal grossirait sur chacun d'eux, et deux contrôleurs qui complètent le même fichier
perdraient des lignes ; Samba ne copie pas du tout SYSVOL.

Le partage a un dossier par tier, et les droits des rôles :

| Dossier | Y écrit (son propre fichier) | Le lit |
|---|---|---|
| `Tier0` | Admins du domaine | le Tier 0, les lecteurs |
| `Tier1` | les groupes de `Audit.Tiers.Tier1` | le Tier 1, le Tier 0, les lecteurs, les lecteurs du Tier 1 |
| `Tier2` | les groupes de `Audit.Tiers.Tier2` | le Tier 2, le Tier 0, les lecteurs, les lecteurs du Tier 2 |
| `Unassigned` | un utilisateur du domaine sans tier (Domain Users, pas les ordinateurs) | le Tier 0, les lecteurs |
| `Archive` | la rétention (`Audit.Purgers`) | le Tier 0, les lecteurs |
| le partage lui-même | personne | listé par les groupes des tiers, les lecteurs et les lecteurs d'un tier ; tout autre compte ne fait que le traverser, vers `Unassigned` |

- Chaque compte ajoute ses modifications à **son propre fichier** :
  `<tier>\<domaine>-<aaaa-MM>-<compte>-<ordinateur>-oaduc.jsonl`. Deux consoles n'écrivent jamais
  le même fichier. Son propriétaire **ne fait qu'y ajouter** : il ne l'écrase pas, ne le supprime
  pas et ne change pas ses droits ; personne d'autre que les administrateurs ne le fait.
- **Le Tier 0 lit tous les tiers**, un compte du Tier 1 ou du Tier 2 les modifications de son tier
  seulement, les lecteurs (`Audit.Readers`, les auditeurs) tout, sans écrire. La fenêtre montre ce
  que le compte peut lire, et le tier de chaque modification.
- **Les lecteurs d'un tier** (`Audit.TierReaders.Tier1`, `Audit.TierReaders.Tier2`) lisent le
  dossier de leur tier seulement, sans écrire, jamais celui du Tier 0 : un auditeur d'un tier, ou le
  compte d'un service qui ne doit pas lire ce que fait le Tier 0.
- Le tier d'un compte est lu dans ses groupes à la lecture du domaine : un administrateur du domaine
  (Admins du domaine, Administrateurs de l'entreprise, Administrateurs) est Tier 0, puis les groupes
  de `Audit.Tiers` ; un compte qui n'est dans aucun est Sans tier.

### 1. Le partage

Créez d'abord le partage, sur un serveur de fichiers Windows ou un serveur Samba qui garde les
droits de Windows (ACL NT). Ses droits de partage laissent les utilisateurs authentifiés modifier
des fichiers et les administrateurs tout faire : ce sont les droits qu'`Initialize-OADUCAuditShare`
écrit sur ses dossiers qui décident. Le partage du journal d'audit de HGPM peut servir tel quel
([à côté de HGPM](#a-cote-de-hgpm)) ; les scripts de HGPM qui en créent un sont sur
[sa page du journal d'audit](https://jm2k69.github.io/PSGPOTools/fr/features/audit-log/).

Sur un serveur de fichiers Windows, en administrateur :

```powershell
New-Item -ItemType Directory -Path D:\Shares\ad-audit
New-SmbShare -Name ad-audit -Path D:\Shares\ad-audit -FullAccess 'BUILTIN\Administrators' -ChangeAccess 'NT AUTHORITY\Authenticated Users'
```

### 2. Les rôles, dans la configuration du domaine

Dans `Configuration.psd1` du domaine, les seuls paramètres qu'elle change :

```powershell
@{
    Audit = @{
        Path = '\\fichiers.contoso.com\ad-audit'
        Tiers = @{ Tier1 = 'AD-Tier1-Admins'; Tier2 = 'AD-Tier2-Admins' }
        Readers = 'AD-Auditeurs'
        TierReaders = @{ Tier1 = 'AD-Tier1-Lecteurs'; Tier2 = 'AD-Tier2-Lecteurs' }
        Purgers = 'AD-Audit-Purgeurs'
    }
}
```

Les groupes sont des noms de groupes du domaine, séparés par des virgules. Le fichier est
`SYSVOL\<domaine>\OADUC\Configuration.psd1` sur l'émulateur PDC, là où les consoles le lisent
(Samba ne copie pas SYSVOL entre contrôleurs de domaine). OADUC n'a pas encore de fenêtre pour lui :
un administrateur du domaine écrit le fichier, qui est lu comme des données.
`Get-OADUCConfiguration` donne son chemin, et dit dans `Problem` pourquoi une configuration est
écartée (une valeur fausse : les valeurs par défaut s'appliquent).

=== "Windows"

    ```powershell
    $path = (Get-OADUCConfiguration -Directory (Get-OADUCDirectory)).DomainPath   # \\<PDC>\SYSVOL\<domaine>\OADUC\Configuration.psd1
    New-Item -ItemType Directory -Path (Split-Path $path) -Force | Out-Null
    Copy-Item .\Configuration.psd1 $path
    ```

=== "Linux"

    Avec le ticket Kerberos d'un administrateur du domaine :

    ```bash
    smbclient //dc.hardenbox.labo/sysvol --use-kerberos=required -c 'mkdir hardenbox.labo\OADUC; put Configuration.psd1 hardenbox.labo\OADUC\Configuration.psd1'
    ```

### 3. Les dossiers et leurs droits

`Initialize-OADUCAuditShare` crée les dossiers des tiers et ajoute leurs droits, à partir des
rôles, à ceux déjà en place (protégés : rien n'est hérité du partage ; une même entrée n'est pas
doublée). Lancez-la avec un compte qui peut changer les droits du partage, et de nouveau chaque fois
que les groupes des rôles changent : les fichiers sont gardés, les nouveaux groupes ajoutés ; les
droits d'un groupe retiré de la configuration restent, à retirer à la main.
Un groupe de la configuration introuvable dans le domaine l'arrête : les droits manqueraient un
rôle. Sous Linux, elle demande les bindings Python de Samba et un ticket Kerberos.

```powershell
Initialize-OADUCAuditShare -WhatIf
Initialize-OADUCAuditShare                                   # Audit.Path de la configuration
Initialize-OADUCAuditShare -Path //fichiers.contoso.com/ad-audit -Server dc.contoso.com    # Linux
```

Elle donne chaque dossier avec ceux qui y écrivent, ceux qui le lisent et ses droits (SDDL), et
s'écrit elle-même dans le journal (*Partage du journal d'audit préparé*).

### 4. Les journaux des consoles, déplacés dedans

Les modifications que les consoles écrivaient avant, dans le dossier `Audit` des données de leur
compte :

```powershell
Import-OADUCAuditLog -Path "$env:LOCALAPPDATA\OADUC\Audit" -WhatIf      # Windows
Import-OADUCAuditLog -Path ~/.local/share/OADUC/Audit -Remove           # Linux
```

Chaque modification va dans un fichier de son compte, de son ordinateur et de son mois, dans le
dossier du tier de son compte (`...-oaduc-imported.jsonl`, qui appartient au compte qui importe) ;
une modification déjà présente n'est pas écrite deux fois, et `-Remove` supprime les fichiers lus.
Seules les modifications du domaine lu sont importées : celles d'un autre domaine sont laissées avec
un avertissement, et leurs fichiers gardés. Lancez-la avec un compte qui écrit dans tous les tiers :
un administrateur du domaine.

## À côté de HGPM { #a-cote-de-hgpm }

Le partage du journal d'audit de [HGPM](https://jm2k69.github.io/PSGPOTools/fr/features/audit-log/)
peut être celui d'OADUC : ses dossiers sont les mêmes (`Tier0`, `Tier1`, `Tier2`, `Unassigned`,
`Archive`).

- OADUC écrit **ses propres fichiers** à côté de ceux de HGPM (`...-oaduc.jsonl`), et ses lignes ont
  leur propre format (`"Format":"OADUC.Audit/1"` ; `PSGPOTools.Audit/1` pour HGPM). Chacun lit ses
  lignes et laisse celles de l'autre.
- Chaque **rétention** n'archive que ses propres fichiers : `Invoke-OADUCAuditRetention` ceux
  d'OADUC (leur première ligne est une entrée d'OADUC, sinon leur nom finit par `-oaduc`), dans
  `Archive\audit-oaduc-<aaaa-MM>.zip` ; la rétention de HGPM les siens, dans
  `Archive\audit-<aaaa-MM>.zip`. Chacune suit le `Audit.RetentionMonths` de sa propre
  configuration : planifiez les deux.
- Les **droits** viennent de la configuration de chacun : OADUC a la sienne
  (`SYSVOL\<domaine>\OADUC\Configuration.psd1`). `Initialize-OADUCAuditShare` ajoute ses droits
  à ceux des dossiers déjà en place, et `Initialize-PSGPOAuditShare` fait de même : les
  approbateurs du workflow de HGPM gardent l'écriture dans `Tier0`, quel que soit le dernier lancé,
  et une même entrée n'est pas doublée.
- Dans le journal du système, les actions des deux ont les mêmes ID d'événement, sous leur propre
  source (**OADUC**, **HGPM**).

## Un journal fiable { #un-journal-fiable }

Le journal est une preuve : un technicien ne doit ni changer ce qu'il a fait, ni écrire au nom d'un
autre.

- **Ajout seul** : le propriétaire d'un fichier a `FILE_APPEND_DATA`, pas `FILE_WRITE_DATA`
  (`0x12019d`). Windows ajoute à la fin du fichier quoi que demande l'écrivain ; Samba refuse de
  l'ouvrir pour écrire (`smbclient put`, `del` : *accès refusé*), mais laisse un handle ouvert en
  ajout écrire n'importe où. Sous Linux, OADUC ajoute avec les bindings Python de Samba (Kerberos,
  signature SMB exigée), pas avec `smbclient get` et `put` : le propriétaire ne peut pas écrire le
  fichier.
- **Des lignes chaînées** : chaque ligne commence par `Seq` (1, 2...) et `PrevHash`, le SHA-256 de
  la ligne précédente de son fichier. Une ligne modifiée ou retirée au milieu rompt la chaîne : la
  ligne suivante est *Altérée*.
- **Vérifié à la lecture** : la colonne **Vérification** dit *Vérifiée* quand la ligne suit la
  précédente, que son tier est le dossier de son fichier (*Tier différent* sinon : une ligne du
  Tier 0 écrite dans le dossier du Tier 1), et que son fichier appartient à son compte
  (`AccountSid`, *Propriétaire différent* sinon), ou au compte qui l'a importée. Une ligne sans
  `Seq` est *Non chaînée* : elle n'est pas vérifiée.
- **Rien de perdu** : la modification part d'abord au [journal du système](#journal-du-systeme),
  puis au partage. Un partage injoignable garde la modification dans `audit-waiting.jsonl`, dans le
  dossier du [journal technique](#journal-technique), écrite avec la modification suivante (un
  avertissement dit combien attendent).
- **Un fichier de son nom créé par quelqu'un d'autre** (un technicien du même tier peut créer un
  fichier dans son dossier) : la modification part dans un fichier d'un nouveau nom à côté, et un
  avertissement le dit.
- `Initialize-OADUCAuditShare` passe aussi en ajout seul les fichiers déjà sur le partage (Samba ne
  transmet pas les droits d'un dossier à ses fichiers ; Windows si).

La chaîne montre une ligne modifiée, pas un fichier entier réécrit avec une nouvelle chaîne : la
limite de Samba ci-dessus demande un outil délibéré. Le journal du système, envoyé à un SIEM, garde
une copie de chaque modification hors de portée des techniciens.

## Rétention et archives { #retention }

Le journal garde `Audit.RetentionMonths` mois (13 par défaut ; `0` garde tout) : ce mois-ci et ceux
d'avant. `Invoke-OADUCAuditRetention` met les fichiers d'OADUC d'un mois plus ancien, de tous les
tiers, dans `Archive\audit-oaduc-<aaaa-MM>.zip` (avec leur dossier), vérifie que l'archive les
contient, puis les supprime (les fichiers de HGPM sont laissés à sa propre rétention) ; un mois déjà archivé reçoit les fichiers écrits depuis. Les archives sont gardées :
supprimez-les, ou copiez-les ailleurs, comme le dit la politique de votre entreprise. Le dossier
`Archive` est lu par le Tier 0 et les lecteurs. La rétention est écrite dans le journal lui-même
(*Anciens mois du journal d'audit archivés*).

```powershell
Invoke-OADUCAuditRetention -WhatIf
Invoke-OADUCAuditRetention -Path \\fichiers\ad-audit -RetentionMonths 24
```

Seuls les administrateurs du domaine et les purgeurs suppriment des fichiers du partage.
Planifiez-la avec un purgeur, pas avec un administrateur : mettez un compte dédié dans un groupe de
`Audit.Purgers`, puis relancez `Initialize-OADUCAuditShare`. Les purgeurs lisent tous les tiers,
suppriment les fichiers des anciens mois et écrivent les archives, sans aucun autre droit dans le
domaine.

=== "Windows (un gMSA)"

    Un compte de service géré de groupe : Windows garde son mot de passe, la tâche n'en stocke aucun.

    ```powershell
    # Une fois, en administrateur du domaine (la clé racine KDS existe déjà quand des gMSA sont utilisés)
    New-ADServiceAccount -Name oaduc-purge -DNSHostName oaduc-purge.contoso.com -PrincipalsAllowedToRetrieveManagedPassword 'ADMIN-SERVER$'
    Add-ADGroupMember -Identity 'AD-Audit-Purgeurs' -Members 'oaduc-purge$'   # Audit.Purgers = 'AD-Audit-Purgeurs'
    Install-ADServiceAccount oaduc-purge                                       # sur ADMIN-SERVER

    # Chaque mois, en tant que gMSA : -LogonType Password sans mot de passe, Windows le récupère
    $action = New-ScheduledTaskAction -Execute 'pwsh.exe' -Argument '-NoProfile -Command "Import-Module OADUC; Invoke-OADUCAuditRetention"'
    $principal = New-ScheduledTaskPrincipal -UserId 'CONTOSO\oaduc-purge$' -LogonType Password
    Register-ScheduledTask -TaskName 'OADUC audit retention' -Action $action -Principal $principal -Trigger (New-ScheduledTaskTrigger -Weekly -WeeksInterval 4 -DaysOfWeek Sunday -At 3am)
    ```

=== "Linux (un keytab)"

    Un compte dédié du domaine, dans un groupe de `Audit.Purgers` ; son keytab lisible par le seul
    compte qui lance la rétention.

    ```bash
    # Une fois, sur un contrôleur de domaine Samba, en root
    samba-tool user add oaduc-purge --random-password
    samba-tool group addmembers AD-Audit-Purgeurs oaduc-purge
    samba-tool domain exportkeytab /root/oaduc-purge.keytab --principal=oaduc-purge
    # Copié sur l'ordinateur de la rétention, pour le seul compte oaduc
    sudo install -o oaduc -g oaduc -m 600 oaduc-purge.keytab /etc/oaduc/oaduc-purge.keytab

    # Chaque mois
    echo '0 3 1 * * oaduc kinit -k -t /etc/oaduc/oaduc-purge.keytab oaduc-purge && pwsh -NoProfile -Command "Import-Module OADUC; Invoke-OADUCAuditRetention -Server dc.contoso.com"' | sudo tee /etc/cron.d/oaduc-audit-retention
    ```

## Le journal du système, pour un SIEM { #journal-du-systeme }

Avec `Log.SystemLog` (activé par défaut), chaque modification du journal d'audit et chaque erreur
du journal technique partent aussi dans le journal du système, où un SIEM les collecte :

| | Windows | Linux |
|---|---|---|
| Où | le journal d'événements **Application**, source **OADUC** | syslog / journald, étiquette **oaduc** (`logger`) |
| Une modification | Information, l'ID d'événement de son action | `user.notice`, `[<ID d'événement>]` |
| Un avertissement, une erreur | Warning 2000, Error 3000 | `user.warning`, `user.err` |
| Une fois par ordinateur | `Register-OADUCEventSource`, en administrateur | rien |

Tant que la source n'est pas enregistrée, les consoles d'un ordinateur Windows n'écrivent rien dans
le journal d'événements.

Le message dit quoi, par qui, d'où et sur quoi, puis l'entrée du journal d'audit en JSON :

```text
OADUC audit: InitializeAuditShare by HARDENBOX\Administrator from ADMIN01 on hardenbox.labo: \\fichiers.hardenbox.labo\ad-audit
{"Format":"OADUC.Audit/1","Time":"2026-11-20T15:44:02.4170000Z","Domain":"hardenbox.labo",...}
```

| ID | Action |
|---|---|
| 1050 | NewPasswordPolicy |
| 1051 | SetPasswordPolicy |
| 1052 | RemovePasswordPolicy |
| 1060 | SaveConfiguration |
| 1062 | InitializeAuditShare |
| 1064 | PurgeAuditLog |
| 1101 | EnableAccount |
| 1102 | DisableAccount |
| 1103 | UnlockAccount |
| 1104 | ResetPassword |
| 1111 | NewUser |
| 1112 | NewGroup |
| 1113 | NewComputer |
| 1114 | NewContact |
| 1115 | NewOrganizationalUnit |
| 1121 | RenameObject |
| 1122 | MoveObject |
| 1123 | RemoveObject |
| 1124 | SetDeletionProtection |
| 1131 | AddGroupMember |
| 1132 | RemoveGroupMember |
| 1141 | ReadLapsPassword |
| 1142 | SetLapsPasswordExpiration |
| 1151 | AddPermission |
| 1152 | RemovePermission |
| 1153 | SetOwner |
| 1154 | SetInheritance |
| 2000, 3000 | un avertissement, une erreur |

```powershell
Register-OADUCEventSource                                                # Windows, une fois, en administrateur
Get-WinEvent -FilterHashtable @{ LogName = 'Application'; ProviderName = 'OADUC' } -MaxEvents 20
```

```bash
journalctl -t oaduc --since today                                        # Linux
```

## Le journal technique { #journal-technique }

Ce qui se passe mal là où tourne une console, pour en trouver la cause après coup : les erreurs de
LDAP, de SYSVOL, des fenêtres, et les commandes du système (`smbclient`, `python3`, `klist`) qui
échouent, avec la commande, son code de sortie et ce qu'elle a écrit. C'est le journal de
l'ordinateur et de son utilisateur, pas du domaine :

| | |
|---|---|
| Où | `%LOCALAPPDATA%\OADUC\Logs` (Windows), `~/.local/share/OADUC/Logs` (Linux) |
| Fichiers | `oaduc-<aaaa-MM-jj>.log`, une entrée par ligne, ses détails en retrait dessous |
| Quoi | `Log.Level` : `Error`, `Warning` (par défaut), `Information` (les commandes qui échouent), `Verbose` (chaque commande) |
| Combien de temps | `Log.RetentionDays` jours (30), supprimés quand une console y écrit la première fois |

```text
2026-11-20T09:14:03.512Z ERROR       LDAP         LDAP connection to dc.hardenbox.labo:389 failed: ...
    Exception: System.DirectoryServices.Protocols.LdapException: The LDAP server is unavailable.
2026-11-20T09:15:40.077Z INFORMATION smbclient    Exit code 1.
    Command: smbclient //fichiers.hardenbox.labo/ad-audit --use-kerberos=required -c ls
    Error: NT_STATUS_ACCESS_DENIED listing \*
```

Pour trouver un problème : `Log.Level = 'Verbose'` dans la configuration du domaine, refaire le
problème, puis le fichier du jour.
