# SYSVOL

OADUC keeps one file in SYSVOL: the configuration of the domain,
`SYSVOL\<domain>\OADUC\Configuration.psd1` (`\\<dc>\SYSVOL\<domain>\OADUC\Configuration.psd1`),
read and written **on the domain controller the directory was read from**: Samba does not
replicate SYSVOL between domain controllers. That is why `Get-OADUCDirectory` reads the domain from
its PDC emulator ([LDAP](ldap.md#the-domain-controller)).

## Files

| | Windows | Linux |
|---|---|---|
| Read a file | `\\<dc>\SYSVOL\<path>` | `smbclient //<dc>/SYSVOL --use-kerberos=required -c 'get ...'` into a temporary file |
| Write a file | written aside (`<file>.<8 hex digits>.tmp`), then moved over the file; the folder created when needed | `smbclient ... 'mkdir ...'`, one folder level at a time, then `put` aside and `rename ... -f` over the file |
| Delete a file | `Remove-Item` on the UNC path | `smbclient ... 'del ...'` |

A file is written aside, then renamed over the former one: a console reading it meanwhile reads the
former file or the new one, never half of it. An `smbclient` without `rename -f` writes over the
file, as before.

`smbclient` never asks for a password: no standard input (`Invoke-OADUCNativeCommand` closes it at
once, and stops the command after a time limit: 120 seconds by default), Kerberos only (not
`--no-pass`, with which it would not use the ticket). Its `NT_STATUS_*` errors are reported as they
are; a missing file (`NT_STATUS_OBJECT_NAME_NOT_FOUND`, `NT_STATUS_OBJECT_PATH_NOT_FOUND`,
`NT_STATUS_NO_SUCH_FILE`) is not an error where it may be missing, and a folder that exists already
is not one for `mkdir`. Without `smbclient`, the error says what to install (Debian/Ubuntu:
`smbclient`; RHEL/Fedora: `samba-client`).

## The account

| | |
|---|---|
| Windows | the identity of the session; a directory read with `-Credential` reaches SYSVOL with that account too, as LDAP: an SMB connection to the share with it (as `net use \\<dc>\SYSVOL /user:...`), opened once |
| Linux | Kerberos only: a directory read with `-Credential` is refused (run `kinit`, then read the domain without `-Credential`), and the ticket of the session is checked first |

Windows has one account per server and session: when the session reaches the server with another
account already, the error says to close those connections (`net use \\<dc>\* /delete`) or to read
the domain without `-Credential`.

## The configuration of the domain

The configuration of the domain holds only the settings it changes; the others have the default of
`Resources/Configuration.psd1` of the module ([configuration](../reference/configuration.md)).

- **Read** with the directory (`Get-OADUCDirectory`, `Use-OADUCDomainConfiguration`): its bytes go
  to a temporary file, read with `Import-PowerShellDataFile`, never run. A file that cannot be read,
  holds a wrong value or needs a newer console (`Console.MinimumVersion`) is reported and left out:
  the defaults apply.
- **Written** by `Save-OADUCAddOnConfiguration` in this version: checked first, written as UTF-8
  without BOM after a comment that says who wrote it, and read back before it replaces the file. A
  setting of a newer console is kept as it is. `WriteConfigurationFile` given no bytes deletes the
  file.
- **A change of the directory**: refused for a directory read only, asked to the add-ons
  (`BeforeChange`) before anything is written, then written to the audit log (`SaveConfiguration`).
- **Permissions**: OADUC sets none. SYSVOL lets Authenticated Users read the file and only the
  administrators write it: a technician cannot give itself another configuration, and an account
  that is not an administrator of the domain is told so.

## smbclient elsewhere

On Linux, `Invoke-OADUCSmbClient` also reads the share of the central audit log
(`recurse ON; mget *` into a temporary folder, the folders the account cannot read left out) and
archives its old
months (`Invoke-OADUCAuditRetention`). That share is a share of a file server, not SYSVOL
([audit log](../features/audit-log.md)).
