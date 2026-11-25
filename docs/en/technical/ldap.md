# The directory (LDAP)

The console reads the directory with **System.DirectoryServices.Protocols**: wldap32 on Windows,
the OpenLDAP library (`libldap`) on Linux, against Windows and Samba domain controllers alike.
`Get-OADUCPlatform` checks that the library loads on Linux (`libldap.so.2`, `libldap-2.5.so.0`,
`libldap-2.4.so.2`), else says what to install.

## Connection

| | |
|---|---|
| Windows | Negotiate (Kerberos) with the identity of the session, or `-Credential`; without `-UseSsl`, the session is signed and sealed, as hardened AD and Samba require |
| Linux | SASL GSSAPI with the Kerberos ticket of the session (`kinit`): signing and sealing come from the SASL layer; it needs the SASL GSSAPI module (Debian/Ubuntu: `libsasl2-modules-gssapi-mit`; RHEL/Fedora: `cyrus-sasl-gssapi`) |
| `-Credential` | Windows: Negotiate with that account; elsewhere LDAPS only (`-UseSsl`): a password is never sent over plain LDAP |
| `-UseSsl` | LDAPS (port 636): the certificate of the server must be trusted by the system (Linux: `TLS_CACERT` in `/etc/ldap/ldap.conf`); with `-Credential`, a simple bind over TLS |
| Server | its DNS name: Kerberos needs the service `ldap/<dc>` |

`New-OADUCLdapConnection` speaks LDAP v3, does not follow referrals (to `DomainDnsZones`...: they
would bind again elsewhere) and waits 30 seconds at most. `Get-OADUCLdapErrorMessage` turns the
errors of a bind into what to do: a wrong user name or password (49), a server that cannot be
reached (81: its name, the DNS, the port), a stronger authentication required (8: Kerberos or
`-UseSsl`); on Linux, a Kerberos ticket (`kinit`, `klist`), the SASL GSSAPI module, a name instead
of an IP address; with `-UseSsl`, the certificate.

When the console connects again as the directory was read (`New-OADUCDirectoryConnection`), and
before SYSVOL, on Linux and macOS, `Assert-OADUCKerberosTicket` checks the ticket of the session
(`klist -s`, at most once a minute): an expired ticket would fail a change halfway, with errors
that do not say it.

## The domain controller { #the-domain-controller }

`Get-OADUCDirectory` reads the domain from `-Server`, else from the computer itself when it is a
domain controller (its full DNS name), else from the DNS name of the domain of the computer
(Windows locates a domain controller).

Without `-Server`, the domain is read from its **PDC emulator**: the server whose `NTDS Settings`
are the `fSMORoleOwner` of the domain object, by its `dNSHostName`. When the domain controller
reached is not the PDC emulator, the domain is read again from the PDC emulator; when the PDC
emulator cannot be reached, a warning says it and the domain is read from the domain controller
reached. The configuration of the domain is written where the directory was read from, and Samba
does not replicate SYSVOL ([SYSVOL](sysvol.md)).

`PdcEmulator` keeps the name of the PDC emulator, and `IsPdcEmulator()` says whether the directory
was read from it (yes too when the PDC emulator is not known: nothing says another one is). `Get-OADUCDomainController` lists the domain
controllers of the domain (`userAccountControl` with `SERVER_TRUST_ACCOUNT`, 8192), by DNS name,
the PDC emulator first.

## What is read

`Get-OADUCDirectory` reads, in a few searches:

| Object | Attributes |
|---|---|
| rootDSE | `defaultNamingContext`, `dnsHostName`, `vendorName` (Samba sets it, to `Samba Team (https://www.samba.org)`: the console then says `Samba AD`, else `Active Directory`), `vendorVersion` (the version of Samba: `ServerVersion`), `configurationNamingContext` |
| the domain | `description`, `allowedChildClassesEffective`, `fSMORoleOwner` |
| the server of the PDC emulator | `dNSHostName` |
| the containers | `name`, `objectClass`, `description`, `showInAdvancedViewOnly`, `allowedChildClassesEffective` |
| `CN=Partitions` of the configuration | the `crossRef` of the domain: `nETBIOSName` (the NetBIOS name of the domain; not a reason to fail the reading) |

The searches go page by page (500 entries, `Invoke-OADUCLdapSearch`). Each entry is its
distinguished name and its attributes, in a table whose names ignore the case: Samba returns them
in lower case. With `-AllowMissing`, a search base that is not in the directory gives nothing
instead of an error. The binary attributes (`objectSid`, `tokenGroups`) are read with
`Invoke-OADUCLdapBinarySearch`.

## The containers

The containers are those Active Directory Users and Computers shows, with the filter
`(|(objectClass=organizationalUnit)(objectClass=builtinDomain)(&(objectClass=container)(!(showInAdvancedViewOnly=TRUE))))`:
the organizational units, the builtin domain, and the containers not kept for the advanced view
(`CN=System` and what is in it are not read).

- The tree is built parents first (by the number of their RDNs), whatever the order of the
  entries; a container whose parent is not read (below `CN=System`) is left out.
- The kind of a container comes from its `objectClass`: `organizationalUnit` gives
  `OrganizationalUnit`, `builtinDomain` gives `Builtin`, the others `Container`. `IsAdvanced` is
  its `showInAdvancedViewOnly`.
- Its name is `name`, else the value of its RDN; the values of an RDN are escaped as RFC 4514 says
  (`EscapeRdnValue`), the values in a filter as RFC 4515 says (`ConvertTo-OADUCLdapFilterValue`).
- The containers are sorted by name below each parent, as Active Directory Users and Computers
  shows them.

## The account and its rights

The account connected comes from the "Who am I?" extended operation (RFC 4532,
`1.3.6.1.4.1.4203.1.11.3`): `DOMAIN\user`, or the distinguished name the server gives; an empty
answer is `Anonymous`. Its SID comes from its `objectSid`, those of its groups, nested groups
included, from its `tokenGroups` (`Get-OADUCAccountGroupSid`).

- **What it may create**: the `allowedChildClassesEffective` of each container
  (`CreatableClasses`, `CanCreate('user')`). In memory, every class.
- **Whether it administers the domain** (`IsDomainAdministrator`): Domain Admins (RID 512) or
  Enterprise Admins (RID 519), by the SID of the group whatever its name in the language of the
  domain controller, or Administrators (`S-1-5-32-544`), in its groups. Only an administrator of
  the domain changes the configuration of OADUC; when its groups cannot be read, the account is
  not one.
- **Its tier in the audit log** (`AuditTier`), read when `Audit.Path` is set: `Tier0` for an
  administrator of the domain, `Tier1` or `Tier2` when one of its groups is in `Audit.Tiers`, else
  `Unassigned`. The groups of the configuration are names (`sAMAccountName`, `DOMAIN\name`), a SID
  or `*SID` (`Find-OADUCDomainAccount`): a well-known account the domain names in another language
  is found by its SID (Domain Admins on a French domain controller, where it is Admins du domaine).
  A group that is not found
  is a warning, not a failure. The SID of the account (`AccountSid`) and its tier go in each line
  of the audit log ([audit log](../features/audit-log.md)).

## Security descriptors { #security-descriptors }

`Invoke-OADUCLdapBinarySearch -SecurityMasks` reads `nTSecurityDescriptor` with the **SD flags
control** (`SecurityDescriptorFlagControl`, `1.2.840.113556.1.4.801`): only the parts asked
(owner, group, DACL), so that the SACL, which needs a privilege, is never asked for. The
descriptor is parsed and written by the console itself
([security descriptors](security-descriptors.md)). The protection from accidental deletion reads
the DACL of the object and of its container, and writes it back with the same control (the DACL
only): an explicit entry that denies Everyone *Delete* and *Delete subtree* on the object, *Delete
all child objects* on its container, as Active Directory Users and Computers does.

## Names of SIDs

`Resolve-OADUCDomainSid` names SIDs: the well-known ones from the table of the module
([well-known accounts](../reference/well-known-accounts.md)), the others read in the domain
(`sAMAccountName`), by groups of 50 in one search each; a SID found nowhere keeps its string form.
