# L'annuaire (LDAP)

La console lit l'annuaire avec **System.DirectoryServices.Protocols** : wldap32 sous Windows, la
bibliothèque OpenLDAP (`libldap`) sous Linux, face aux contrôleurs de domaine Windows comme Samba.
`Get-OADUCPlatform` vérifie que la bibliothèque se charge sous Linux (`libldap.so.2`,
`libldap-2.5.so.0`, `libldap-2.4.so.2`), sinon dit quoi installer.

## Connexion

| | |
|---|---|
| Windows | Negotiate (Kerberos) avec l'identité de la session, ou `-Credential` ; sans `-UseSsl`, la session est signée et chiffrée, comme l'exigent AD et Samba durcis |
| Linux | SASL GSSAPI avec le ticket Kerberos de la session (`kinit`) : la signature et le chiffrement viennent de la couche SASL ; il faut le module SASL GSSAPI (Debian/Ubuntu : `libsasl2-modules-gssapi-mit` ; RHEL/Fedora : `cyrus-sasl-gssapi`) |
| `-Credential` | Windows : Negotiate avec ce compte ; ailleurs LDAPS seulement (`-UseSsl`) : un mot de passe n'est jamais envoyé en LDAP en clair |
| `-UseSsl` | LDAPS (port 636) : le certificat du serveur doit être approuvé par le système (Linux : `TLS_CACERT` dans `/etc/ldap/ldap.conf`) ; avec `-Credential`, une liaison simple sur TLS |
| Serveur | son nom DNS : Kerberos demande le service `ldap/<dc>` |

`New-OADUCLdapConnection` parle LDAP v3, ne suit pas les référencements (vers `DomainDnsZones`… :
ils se relieraient ailleurs) et attend 30 secondes au plus. `Get-OADUCLdapErrorMessage` traduit les
erreurs d'une liaison en ce qu'il faut faire : un nom d'utilisateur ou un mot de passe faux (49),
un serveur injoignable (81 : son nom, le DNS, le port), une authentification plus forte exigée
(8 : Kerberos ou `-UseSsl`) ; sous Linux, un ticket Kerberos (`kinit`, `klist`), le module SASL
GSSAPI, un nom au lieu d'une adresse IP ; avec `-UseSsl`, le certificat.

Quand la console se reconnecte comme l'annuaire a été lu (`New-OADUCDirectoryConnection`), et
avant SYSVOL, sous Linux et macOS, `Assert-OADUCKerberosTicket` vérifie le ticket de la session
(`klist -s`, au plus une fois par minute) : un ticket expiré ferait échouer une modification à
moitié, avec des erreurs qui ne le disent pas.

## Le contrôleur de domaine { #le-controleur-de-domaine }

`Get-OADUCDirectory` lit le domaine depuis `-Server`, sinon depuis l'ordinateur lui-même quand il
est contrôleur de domaine (son nom DNS complet), sinon depuis le nom DNS du domaine de l'ordinateur
(Windows trouve un contrôleur de domaine).

Sans `-Server`, le domaine est lu depuis son **émulateur PDC** : le serveur dont les
`NTDS Settings` sont le `fSMORoleOwner` de l'objet domaine, par son `dNSHostName`. Quand le
contrôleur de domaine joint n'est pas l'émulateur PDC, le domaine est relu depuis l'émulateur PDC ;
quand l'émulateur PDC est injoignable, un avertissement le dit et le domaine est lu depuis le
contrôleur de domaine joint. La configuration du domaine est écrite là où l'annuaire a été lu, et
Samba ne réplique pas SYSVOL ([SYSVOL](sysvol.md)).

`PdcEmulator` garde le nom de l'émulateur PDC, et `IsPdcEmulator()` dit si l'annuaire a été lu
depuis lui (oui aussi quand l'émulateur PDC n'est pas connu : rien ne dit qu'un autre l'est).
`Get-OADUCDomainController` liste les contrôleurs du domaine (`userAccountControl` avec
`SERVER_TRUST_ACCOUNT`, 8192), par nom DNS, l'émulateur PDC en tête.

## Ce qui est lu

`Get-OADUCDirectory` lit, en quelques recherches :

| Objet | Attributs |
|---|---|
| rootDSE | `defaultNamingContext`, `dnsHostName`, `vendorName` (Samba le renseigne, à `Samba Team (https://www.samba.org)` : la console affiche alors `Samba AD`, sinon `Active Directory`), `vendorVersion` (la version de Samba : `ServerVersion`), `configurationNamingContext` |
| le domaine | `description`, `allowedChildClassesEffective`, `fSMORoleOwner` |
| le serveur de l'émulateur PDC | `dNSHostName` |
| les conteneurs | `name`, `objectClass`, `description`, `showInAdvancedViewOnly`, `allowedChildClassesEffective` |
| `CN=Partitions` de la configuration | le `crossRef` du domaine : `nETBIOSName` (le nom NetBIOS du domaine ; pas une raison d'échouer la lecture) |

Les recherches vont page par page (500 entrées, `Invoke-OADUCLdapSearch`). Chaque entrée est son
nom distinctif et ses attributs, dans une table dont les noms ignorent la casse : Samba les renvoie
en minuscules. Avec `-AllowMissing`, une base de recherche absente de l'annuaire ne renvoie rien
au lieu d'une erreur. Les attributs binaires (`objectSid`, `tokenGroups`) sont lus avec
`Invoke-OADUCLdapBinarySearch`.

## Les conteneurs

Les conteneurs sont ceux qu'affiche Utilisateurs et ordinateurs Active Directory, avec le filtre
`(|(objectClass=organizationalUnit)(objectClass=builtinDomain)(&(objectClass=container)(!(showInAdvancedViewOnly=TRUE))))` :
les unités d'organisation, le domaine intégré (builtin), et les conteneurs qui ne sont pas réservés
à la vue avancée (`CN=System` et ce qu'il contient ne sont pas lus).

- L'arbre est construit les parents d'abord (par le nombre de leurs RDN), quel que soit l'ordre des
  entrées ; un conteneur dont le parent n'est pas lu (sous `CN=System`) est écarté.
- Le type d'un conteneur vient de son `objectClass` : `organizationalUnit` donne
  `OrganizationalUnit`, `builtinDomain` donne `Builtin`, les autres `Container`. `IsAdvanced` est
  son `showInAdvancedViewOnly`.
- Son nom est `name`, sinon la valeur de son RDN ; les valeurs d'un RDN sont échappées comme le dit
  la RFC 4514 (`EscapeRdnValue`), les valeurs dans un filtre comme le dit la RFC 4515
  (`ConvertTo-OADUCLdapFilterValue`).
- Les conteneurs sont triés par nom sous chaque parent, comme les montre Utilisateurs et
  ordinateurs Active Directory.

## Le compte et ses droits

Le compte connecté vient de l'opération étendue « Who am I? » (RFC 4532,
`1.3.6.1.4.1.4203.1.11.3`) : `DOMAINE\utilisateur`, ou le nom distinctif que donne le serveur ;
une réponse vide est `Anonymous`. Son SID vient de son `objectSid`, ceux de ses groupes, groupes
imbriqués compris, de son `tokenGroups` (`Get-OADUCAccountGroupSid`).

- **Ce qu'il peut créer** : le `allowedChildClassesEffective` de chaque conteneur
  (`CreatableClasses`, `CanCreate('user')`). En mémoire, toutes les classes.
- **S'il administre le domaine** (`IsDomainAdministrator`) : Admins du domaine (RID 512) ou
  Administrateurs de l'entreprise (RID 519), par le SID du groupe quel que soit son nom dans la
  langue du contrôleur de domaine, ou Administrateurs (`S-1-5-32-544`), dans ses groupes. Seul un
  administrateur du domaine modifie la configuration d'OADUC ; quand ses groupes ne peuvent pas
  être lus, le compte n'en est pas un.
- **Son tier dans le journal d'audit** (`AuditTier`), lu quand `Audit.Path` est renseigné : `Tier0`
  pour un administrateur du domaine, `Tier1` ou `Tier2` quand l'un de ses groupes est dans
  `Audit.Tiers`, sinon `Unassigned`. Les groupes de la configuration sont des noms
  (`sAMAccountName`, `DOMAINE\nom`), un SID ou `*SID` (`Find-OADUCDomainAccount`) : un compte
  connu que le domaine nomme dans une autre langue est trouvé par son SID (Domain Admins sur un
  contrôleur de domaine français, où il s'appelle Admins du domaine). Un groupe introuvable est un
  avertissement, pas un échec. Le SID du compte (`AccountSid`) et son tier vont dans chaque ligne
  du journal d'audit ([journal d'audit](../features/audit-log.md)).

## Descripteurs de sécurité { #descripteurs-de-securite }

`Invoke-OADUCLdapBinarySearch -SecurityMasks` lit `nTSecurityDescriptor` avec le **contrôle SD
flags** (`SecurityDescriptorFlagControl`, `1.2.840.113556.1.4.801`) : seules les parties demandées
(propriétaire, groupe, DACL), si bien que la SACL, qui demande un privilège, n'est jamais demandée.
Le descripteur est lu et écrit par la console elle-même
([descripteurs de sécurité](security-descriptors.md)). La protection contre la suppression
accidentelle lit la DACL de l'objet et de son conteneur, et la réécrit avec le même contrôle (la
DACL seule) : une entrée explicite qui refuse à Tout le monde *Supprimer* et *Supprimer
l'arborescence* sur l'objet, *Supprimer tous les objets enfants* sur son conteneur, comme le fait
Utilisateurs et ordinateurs Active Directory.

## Noms des SID

`Resolve-OADUCDomainSid` nomme des SID : les SID connus depuis la table du module
([comptes connus](../reference/well-known-accounts.md)), les autres lus dans le domaine
(`sAMAccountName`), par groupes de 50 en une recherche chacun ; un SID introuvable garde sa forme
texte.
