# Get-OADUCDirectory

Reads the domain, its organizational units and containers from Active Directory over LDAP.

_The help of the command, as `Get-Help Get-OADUCDirectory -Full` gives it._

## Syntax

```powershell
Get-OADUCDirectory [[-Server] <string>] [[-Credential] <pscredential>] [[-Port] <int>] [-UseSsl] [<CommonParameters>]
```

## Description

Reads the domain as Active Directory Users and Computers shows it: the domain, its organizational units, its containers (CN=Users, CN=Computers...) and its builtin domain, by name below each parent; the containers shown only in the advanced view (showInAdvancedViewOnly: CN=System and what is in it) are not read. Works with Windows and Samba domain controllers, from Windows and Linux, through System.DirectoryServices.Protocols.

The rights of the account are read with it: the classes of objects it may create in each container (allowedChildClassesEffective), and whether it is an administrator of the domain. The configuration of OADUC for the domain (Get-OADUCConfiguration: SYSVOL\<domain>\OADUC\ Configuration.psd1) is read with it, and used from then on.

The domain is read from its PDC emulator (the fSMORoleOwner of the domain), where the configuration of the domain is written, unless -Server gives another domain controller (Samba does not replicate SYSVOL).

Authentication:
- Windows: the identity of the session (Kerberos), or -Credential.
- Linux: a Kerberos ticket (kinit user@REALM), which needs the SASL GSSAPI module
(Debian/Ubuntu: libsasl2-modules-gssapi-mit); or -Credential with -UseSsl.
A password is never sent over plain LDAP.

## Parameters

### -Server

Domain controller to read from: its DNS name (Kerberos needs the name, not the IP address). By default, the PDC emulator of the domain, found by the computer itself when it is a domain controller, else by a domain controller of the domain of the computer (Windows locates one); the domain controller found when the PDC emulator cannot be reached.

| Type | Required | Position | Default value | Accepts pipeline input |
|---|---|---|---|---|
| `String` | No | 1 | None | No |

### -Credential

Account to read the directory with, instead of the current identity.

| Type | Required | Position | Default value | Accepts pipeline input |
|---|---|---|---|---|
| `PSCredential` | No | 2 | None | No |

### -UseSsl

LDAPS (port 636). The certificate of the server must be trusted by the system.

| Type | Required | Position | Default value | Accepts pipeline input |
|---|---|---|---|---|
| `SwitchParameter` | No | Named | None | No |

### -Port

LDAP port, when not 389 (636 with -UseSsl).

| Type | Required | Position | Default value | Accepts pipeline input |
|---|---|---|---|---|
| `Int32` | No | 3 | `0` | No |

## Examples

### Example 1

```powershell
Get-OADUCDirectory
```

### Example 2

```powershell
# Linux, Samba AD: Kerberos ticket first
kinit administrator@HARDENBOX.LABO
Get-OADUCDirectory -Server dc.hardenbox.labo
```

### Example 3

```powershell
Get-OADUCDirectory -Server dc.contoso.com -Credential (Get-Credential) -UseSsl
```

## Outputs

- `OADUCDirectory`

## Related

- [All the commands](../commands.md)
