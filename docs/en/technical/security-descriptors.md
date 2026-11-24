# Security descriptors

The ACL classes of .NET only work on Windows. The console reads and writes the security
descriptors of the directory itself, in their self-relative form ([MS-DTYP] 2.4.6), on every
platform: `OADUCSecurityDescriptor` and `OADUCAce` (`Code/Classes/OADUCAccessControl.ps1`). The
`nTSecurityDescriptor` of an object says who may do what on it, with object ACEs for a property, a
property set or an extended right.

## The format

| Part | |
|---|---|
| Header | revision 1, control flags (`SE_DACL_PRESENT` `0x0004`, `SE_SACL_PRESENT` `0x0010`, `SE_DACL_AUTO_INHERITED` `0x0400`, `SE_DACL_PROTECTED` `0x1000`, `SE_SELF_RELATIVE` `0x8000`...), offsets of the owner, group, SACL, DACL |
| Owner, group | SIDs |
| SACL | kept byte for byte (never asked for: it needs a privilege) |
| DACL | revision 4 (`ACL_REVISION_DS`: it may hold object ACEs), the ACEs; `$null`: no DACL |

`Parse` refuses what is not a self-relative descriptor (fewer than 20 bytes, a revision other than
1). `ToBytes` always writes it self-relative, the owner, group, SACL then DACL, as Samba and Windows
lay them out, and sets `SE_SACL_PRESENT` and `SE_DACL_PRESENT` from what it holds: a descriptor
read is written back byte for byte.

## The ACEs

| Member | |
|---|---|
| `Type` | 0 allowed, 1 denied, 5 allowed **object**, 6 denied **object** |
| `Flags` | `0x01` object inherit, `0x02` container inherit, `0x04` no propagate, `0x08` inherit only, `0x10` inherited |
| `Mask` | the access mask |
| `ObjectType`, `InheritedObjectType` | object ACEs: the GUID of a property, a property set, a class or an extended right, and of the class that inherits it; `[guid]::Empty` when absent |
| `Sid` | the SID, as a string |

The ACEs of other types (audit, callback, conditional) are kept byte for byte: `IsKnown()` is
false for them, and they have no SDDL form here. `IsObjectAce()` and `IsDeny()` say what an ACE
is.

`AddAce` places an ACE where Windows expects it: explicit deny, explicit allow, then the inherited
ones.

## SDDL

`ToSddl()` writes the owner, the group and the DACL (`P` when it is protected, `AI` when it is
auto-inherited), as `smbcacls --sddl` does, for the logs and the tests; the SACL is not part of
it. Each ACE is `(type;flags;mask;object type;inherited object type;SID)`, with the SIDs as they
are and the masks in hexadecimal: `(A;CI;0x00020094;;;S-1-5-11)` lets Authenticated Users read an
object and its children.

## SIDs and rights

- `ConvertSidToString` and `ConvertSidToBytes` turn a SID from its binary form to its string form
  and back; a name is refused (`Not a SID`). They read `objectSid` and `tokenGroups`, and write the
  SIDs in the LDAP filters ([LDAP](ldap.md)).
- `WellKnownNames`: the names of the well-known SIDs every computer has (Authenticated Users,
  Administrators, SYSTEM...), from `OADUCWellKnownSid`
  ([well-known accounts](../reference/well-known-accounts.md)).
- The rights of the directory ([MS-ADTS] 5.1.3.2): `ReadMask` `0x00020094` (`READ_CONTROL`,
  `LIST_CHILDREN`, `READ_PROPERTY`, `LIST_OBJECT`), `ControlAccess` `0x00000100`; and the SIDs
  `AuthenticatedUsers` (`S-1-5-11`) and `CreatorOwner` (`S-1-3-0`).

Over LDAP, `nTSecurityDescriptor` is read with the SD flags control: only the owner, the group and
the DACL ([LDAP](ldap.md#security-descriptors)).

## The tests

`CI/tests/OADUC.AccessControl.tests.ps1` takes a security descriptor read over LDAP from a Samba
4.22 domain controller: an owner, a group, a protected DACL of eight ACEs, one of them an object
ACE. The tests check that:

- it is read and written back byte for byte;
- its SDDL has the SIDs and the rights in hexadecimal;
- SIDs go to bytes and back (`S-1-5-11`, `S-1-3-0`, `S-1-5-32-554`, a SID of the domain,
  `S-1-16-12288`), and a name is refused;
- an ACE of another type (an audit ACE) added to the DACL is written back byte for byte.

## The share of the audit log

The permissions of the folders of the share of the audit log are not written with these classes:
`Initialize-OADUCAuditShare` gives each folder a protected DACL in SDDL form
([audit log](../features/audit-log.md)).

| | Windows | Linux |
|---|---|---|
| Write the DACL of a folder | `DirectorySecurity.SetSecurityDescriptorSddlForm` + `SetAccessControl` | Python: `security.descriptor.from_sddl`, then `libsmb.Conn.set_acl` with `SECINFO_DACL` and `SECINFO_PROTECTED_DACL` |
