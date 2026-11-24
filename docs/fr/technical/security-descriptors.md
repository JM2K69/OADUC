# Descripteurs de sécurité

Les classes d'ACL de .NET ne fonctionnent que sous Windows. La console lit et écrit elle-même les
descripteurs de sécurité de l'annuaire, sous leur forme auto-relative ([MS-DTYP] 2.4.6), sur toutes
les plateformes : `OADUCSecurityDescriptor` et `OADUCAce` (`Code/Classes/OADUCAccessControl.ps1`).
Le `nTSecurityDescriptor` d'un objet dit qui peut faire quoi dessus, avec des ACE objet pour une
propriété, un jeu de propriétés ou un droit étendu.

## Le format

| Partie | |
|---|---|
| En-tête | révision 1, drapeaux de contrôle (`SE_DACL_PRESENT` `0x0004`, `SE_SACL_PRESENT` `0x0010`, `SE_DACL_AUTO_INHERITED` `0x0400`, `SE_DACL_PROTECTED` `0x1000`, `SE_SELF_RELATIVE` `0x8000`…), décalages du propriétaire, du groupe, de la SACL, de la DACL |
| Propriétaire, groupe | SID |
| SACL | conservée octet par octet (jamais demandée : elle exige un privilège) |
| DACL | révision 4 (`ACL_REVISION_DS` : elle peut contenir des ACE objet), les ACE ; `$null` : pas de DACL |

`Parse` refuse ce qui n'est pas un descripteur auto-relatif (moins de 20 octets, une révision autre
que 1). `ToBytes` l'écrit toujours auto-relatif, le propriétaire, le groupe, la SACL puis la DACL,
comme Samba et Windows les disposent, et pose `SE_SACL_PRESENT` et `SE_DACL_PRESENT` selon ce
qu'il contient : un descripteur lu est réécrit octet pour octet.

## Les ACE

| Membre | |
|---|---|
| `Type` | 0 autorisation, 1 refus, 5 autorisation **objet**, 6 refus **objet** |
| `Flags` | `0x01` héritage objet, `0x02` héritage conteneur, `0x04` pas de propagation, `0x08` héritage seul, `0x10` héritée |
| `Mask` | le masque d'accès |
| `ObjectType`, `InheritedObjectType` | ACE objet : le GUID d'une propriété, d'un jeu de propriétés, d'une classe ou d'un droit étendu, et de la classe qui en hérite ; `[guid]::Empty` s'il est absent |
| `Sid` | le SID, sous forme texte |

Les ACE d'autres types (audit, rappel, conditionnelles) sont conservées octet par octet :
`IsKnown()` est faux pour elles, et elles n'ont pas de forme SDDL ici. `IsObjectAce()` et
`IsDeny()` disent ce qu'est une ACE.

`AddAce` place une ACE là où Windows l'attend : refus explicites, autorisations explicites, puis les
héritées.

## SDDL

`ToSddl()` écrit le propriétaire, le groupe et la DACL (`P` quand elle est protégée, `AI` quand
elle est auto-héritée), comme le fait `smbcacls --sddl`, pour les journaux et les tests ; la SACL
n'en fait pas partie. Chaque ACE est `(type;drapeaux;masque;type d'objet;type d'objet hérité;SID)`,
avec les SID tels quels et les masques en hexadécimal : `(A;CI;0x00020094;;;S-1-5-11)` laisse
Utilisateurs authentifiés lire un objet et ses enfants.

## SID et droits

- `ConvertSidToString` et `ConvertSidToBytes` font passer un SID de sa forme binaire à sa forme
  texte et retour ; un nom est refusé (`Not a SID`). Ils lisent `objectSid` et `tokenGroups`, et
  écrivent les SID dans les filtres LDAP ([LDAP](ldap.md)).
- `WellKnownNames` : les noms des SID connus de tout ordinateur (Utilisateurs authentifiés,
  Administrateurs, SYSTEM…), depuis `OADUCWellKnownSid`
  ([comptes connus](../reference/well-known-accounts.md)).
- Les droits de l'annuaire ([MS-ADTS] 5.1.3.2) : `ReadMask` `0x00020094` (`READ_CONTROL`,
  `LIST_CHILDREN`, `READ_PROPERTY`, `LIST_OBJECT`), `ControlAccess` `0x00000100` ; et les SID
  `AuthenticatedUsers` (`S-1-5-11`) et `CreatorOwner` (`S-1-3-0`).

En LDAP, `nTSecurityDescriptor` est lu avec le contrôle SD flags : seulement le propriétaire, le
groupe et la DACL ([LDAP](ldap.md#descripteurs-de-securite)).

## Les tests

`CI/tests/OADUC.AccessControl.tests.ps1` prend un descripteur de sécurité lu en LDAP sur un
contrôleur de domaine Samba 4.22 : un propriétaire, un groupe, une DACL protégée de huit ACE, dont
une ACE objet. Les tests vérifient que :

- il est lu et réécrit octet pour octet ;
- son SDDL contient les SID et les droits en hexadécimal ;
- les SID passent en octets et retour (`S-1-5-11`, `S-1-3-0`, `S-1-5-32-554`, un SID du domaine,
  `S-1-16-12288`), et un nom est refusé ;
- une ACE d'un autre type (une ACE d'audit) ajoutée à la DACL est réécrite octet pour octet.

## Le partage du journal d'audit

Les droits des dossiers du partage du journal d'audit ne sont pas écrits avec ces classes :
`Initialize-OADUCAuditShare` donne à chaque dossier une DACL protégée, sous forme SDDL
([journal d'audit](../features/audit-log.md)).

| | Windows | Linux |
|---|---|---|
| Écrire la DACL d'un dossier | `DirectorySecurity.SetSecurityDescriptorSddlForm` + `SetAccessControl` | Python : `security.descriptor.from_sddl`, puis `libsmb.Conn.set_acl` avec `SECINFO_DACL` et `SECINFO_PROTECTED_DACL` |
