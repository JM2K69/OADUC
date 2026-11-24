# SYSVOL

OADUC garde un seul fichier dans SYSVOL : la configuration du domaine,
`SYSVOL\<domaine>\OADUC\Configuration.psd1` (`\\<dc>\SYSVOL\<domaine>\OADUC\Configuration.psd1`),
lu et écrit **sur le contrôleur de domaine depuis lequel l'annuaire a été lu** : Samba ne
réplique pas SYSVOL entre contrôleurs de domaine. C'est pourquoi `Get-OADUCDirectory` lit le
domaine depuis son émulateur PDC ([LDAP](ldap.md#le-controleur-de-domaine)).

## Fichiers

| | Windows | Linux |
|---|---|---|
| Lire un fichier | `\\<dc>\SYSVOL\<chemin>` | `smbclient //<dc>/SYSVOL --use-kerberos=required -c 'get ...'` dans un fichier temporaire |
| Écrire un fichier | écrit à côté (`<fichier>.<8 chiffres hexadécimaux>.tmp`), puis déplacé par-dessus le fichier ; le dossier créé si besoin | `smbclient ... 'mkdir ...'`, un niveau de dossier à la fois, puis `put` à côté et `rename ... -f` par-dessus le fichier |
| Supprimer un fichier | `Remove-Item` sur le chemin UNC | `smbclient ... 'del ...'` |

Un fichier est écrit à côté, puis renommé par-dessus l'ancien : une console qui le lit
entre-temps lit l'ancien fichier ou le nouveau, jamais la moitié. Un `smbclient` sans
`rename -f` écrit par-dessus le fichier, comme avant.

`smbclient` ne demande jamais de mot de passe : pas d'entrée standard (`Invoke-OADUCNativeCommand`
la ferme tout de suite, et arrête la commande après un délai : 120 secondes par défaut), Kerberos
seulement (pas `--no-pass`, avec lequel il n'utiliserait pas le ticket). Ses erreurs `NT_STATUS_*`
sont rapportées telles quelles ; un fichier absent (`NT_STATUS_OBJECT_NAME_NOT_FOUND`,
`NT_STATUS_OBJECT_PATH_NOT_FOUND`, `NT_STATUS_NO_SUCH_FILE`) n'est pas une erreur là où il peut
manquer, et un dossier qui existe déjà n'en est pas une pour `mkdir`. Sans `smbclient`, l'erreur
dit quoi installer (Debian/Ubuntu : `smbclient` ; RHEL/Fedora : `samba-client`).

## Le compte

| | |
|---|---|
| Windows | l'identité de la session ; un annuaire lu avec `-Credential` atteint SYSVOL avec ce compte aussi, comme LDAP : une connexion SMB au partage avec lui (comme `net use \\<dc>\SYSVOL /user:...`), ouverte une fois |
| Linux | Kerberos seulement : un annuaire lu avec `-Credential` est refusé (lancer `kinit`, puis lire le domaine sans `-Credential`), et le ticket de la session est vérifié d'abord |

Windows a un seul compte par serveur et par session : quand la session atteint déjà le serveur
avec un autre compte, l'erreur dit de fermer ces connexions (`net use \\<dc>\* /delete`) ou de
lire le domaine sans `-Credential`.

## La configuration du domaine

La configuration du domaine ne contient que les paramètres qu'elle change ; les autres ont la
valeur par défaut de `Resources/Configuration.psd1` du module
([configuration](../reference/configuration.md)).

- **Lue** avec l'annuaire (`Get-OADUCDirectory`, `Use-OADUCDomainConfiguration`) : ses octets vont
  dans un fichier temporaire, lu avec `Import-PowerShellDataFile`, jamais exécuté. Un fichier
  illisible, qui contient une valeur fausse ou qui demande une console plus récente
  (`Console.MinimumVersion`) est signalé et écarté : les valeurs par défaut s'appliquent.
- **Écrite** par `Save-OADUCAddOnConfiguration` dans cette version : vérifiée d'abord, écrite en
  UTF-8 sans BOM après un commentaire qui dit qui l'a écrite, et relue avant de remplacer le
  fichier. Un paramètre d'une console plus récente est conservé tel quel. `WriteConfigurationFile`
  sans octets supprime le fichier.
- **Une modification de l'annuaire** : refusée pour un annuaire en lecture seule, demandée aux
  add-ons (`BeforeChange`) avant que rien ne soit écrit, puis écrite dans le journal d'audit
  (`SaveConfiguration`).
- **Droits** : OADUC n'en pose aucun. SYSVOL laisse Utilisateurs authentifiés lire le fichier et
  seuls les administrateurs l'écrire : un technicien ne peut pas se donner une autre
  configuration, et un compte qui n'est pas administrateur du domaine se le voit dire.

## smbclient ailleurs

Sous Linux, `Invoke-OADUCSmbClient` lit aussi le partage du journal d'audit central
(`recurse ON; mget *` dans un dossier temporaire, les dossiers que le compte ne peut pas lire
écartés) et archive ses anciens mois (`Invoke-OADUCAuditRetention`). Ce partage est un partage
d'un serveur de fichiers, pas SYSVOL ([journal d'audit](../features/audit-log.md)).
