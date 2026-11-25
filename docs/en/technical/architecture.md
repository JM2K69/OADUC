# Architecture

## The repository

```text
Code/
  Classes/            PowerShell classes: the model (the directory of a domain and its containers),
                      the platform, security descriptors, well-known SIDs, the rows of the windows
  Functions/Private/  the implementation: LDAP, SYSVOL, configuration, logs, audit log, add-ons,
                      updates, languages, the Avalonia runtime and the windows...
  Functions/Public/   the commands of the module
CI/
  03_Build.ps1        builds the module from Code/
  03_postContent.ps1  the end of the module: what its import says
  Invoke-Tests.ps1    builds the module and runs the tests
  tests/              the Pester tests (and their fixtures)
OADUC/
  OADUC.psd1          the manifest (FunctionsToExport written by the build)
  OADUC.psm1          built: the classes, then the private and public functions (never edited)
  Resources/          Configuration.psd1, AvaloniaPackages.json, Strings/ (fr-FR.psd1), Icons/, oaduc.png
  Avalonia/           Get-AvaloniaBinaries.ps1, and bin/ (the runtime, not committed)
  Samples/            Directory.sample.json (a directory in memory)
docs/                 this documentation (en, fr, assets)
```

`CI/03_Build.ps1` concatenates the classes, the private functions, the public functions, then
`CI/03_postContent.ps1` into `OADUC.psm1`, and writes the public functions in the manifest (only
when they changed: `Update-ModuleManifest` rewrites the whole file). The build is reproducible: no
date, the files in the order of their names (ordinal), LF line endings, UTF-8 without BOM, so that
the same sources give the same bytes on any computer
([offline installation](../getting-started/offline.md)). The module name is always `OADUC`,
whatever the folder of the repository is called.

## Layers

```mermaid
flowchart TB
    subgraph UI[Windows - Avalonia]
        launcher[Start-OADUC<br/>the launcher]
        window[Show-OADUCAuditLog<br/>XAML parsed at runtime]
    end
    subgraph Commands[Public commands]
        cmds[Get-OADUCDirectory, Get-OADUCConfiguration,<br/>Get-OADUCAuditLog, Save-OADUCAddOnConfiguration<br/>and the other OADUC commands]
    end
    subgraph Model[Model - classes]
        dir[OADUCDirectory<br/>in memory]
        ldapdir[OADUCLdapDirectory<br/>a domain]
    end
    subgraph Domain[The domain]
        ldap[LDAP<br/>System.DirectoryServices.Protocols]
        sysvol[SYSVOL<br/>UNC / smbclient]
    end
    audit[Audit log<br/>a folder, or a share:<br/>UNC / smbclient / Python bindings]
    launcher -->|a pwsh process per console| window
    window --> dir
    cmds --> dir
    ldapdir -. inherits .-> dir
    ldapdir --> ldap
    ldapdir --> sysvol
    window --> audit
    cmds --> audit
```

### Loading the module

`Import-Module OADUC` defines the classes and the functions, then runs the end of the module
(`CI/03_postContent.ps1`): `Write-OADUCImportBanner` says the version of OADUC loaded, the add-ons
installed, and the command that installs a newer version when the PowerShell Gallery has one (not
in a CI, nor in a non-interactive session, nor with `OADUC_SKIP_UPDATE_CHECK=1`). It never fails
the import.

The rest waits for its first use:

- the platform (`Get-OADUCPlatform`), detected once and kept in the module;
- the add-ons, loaded the first time something needs them ([add-ons](add-ons.md));
- Avalonia, loaded by the first window: the module loads before it, so its functions take the
  Avalonia objects untyped;
- the configuration of the domain, read with the directory (`Get-OADUCDirectory`).

### The model

`OADUCDirectory` is a domain in memory: the domain and its containers (`OADUCContainer`, of the
kind `Domain`, `OrganizationalUnit`, `Container` or `Builtin`), as Active Directory Users and
Computers shows them. Its methods find and list the containers (`FindContainer`, `GetContainers`),
add them (`AddContainer`, `AddOrganizationalUnit`), sort them by name (`SortContainers`), and read
and write the configuration of the domain (`ReadConfigurationFile`, `WriteConfigurationFile`). The
objects of a container are read when they are asked for (`GetObjects`, `FindObjects`,
`ReadAttributes`), and changed as Active Directory Users and Computers changes them: `NewObject`,
`NewOrganizationalUnit`, `SetAccountEnabled`, `UnlockAccount`, `ResetPassword`, `RenameObject`,
`MoveObject`, `RemoveObject`, `SetDeletionProtection`, `AddGroupMember`, `RemoveGroupMember`.

A change goes through a hidden `AssertWritable` first: refused when the directory is read only
(`IsReadOnly`), then asked to the add-ons (`BeforeChange`). A hidden `Load*` / `Save*` method
then does the work.

- In memory (`Import-OADUCDirectory`, the sample `Samples/Directory.sample.json`, the tests), these
  methods keep the configuration in memory, and no add-on is asked: the directory is not the
  domain.
- `OADUCLdapDirectory` (`Get-OADUCDirectory`) overrides them: the configuration is a file of the
  SYSVOL of the domain controller the directory was read from ([SYSVOL](sysvol.md)), an add-on may
  refuse a change (`Invoke-OADUCAddOnBeforeChange`), and the change goes to the audit log.

So the commands are the same code for a domain and for the tests, and a change refused leaves the
domain as it was. In memory, a change does what a domain controller would: a SID after the last
one, no name twice in a container, the groups of an object moved or deleted following it.

`OADUCLdapDirectory` also keeps where it comes from: the domain controller (`Server`), its
directory service (`ServerType`: `Samba AD` or `Active Directory`), the version of Samba
(`ServerVersion`), the PDC emulator (`PdcEmulator`), the account (`Account`, `AccountSid`), whether
it administers the domain (`IsDomainAdministrator`) and its tier in the audit log (`AuditTier`)
([LDAP](ldap.md)).

### The platform

`Get-OADUCPlatform` detects once what the computer is (`OADUCPlatform`): Windows, Linux or macOS,
member of a domain or domain controller (CIM `Win32_ComputerSystem` on Windows; Samba `smb.conf`,
`krb5.conf` elsewhere), its domain and realm, its addresses, `samba-tool`, the LDAP library. Each
operation then takes the way of its platform:

| Operation | Windows | Linux |
|---|---|---|
| Read the directory | LDAP, the identity of the session (Negotiate) | LDAP, Kerberos (SASL GSSAPI) |
| Read and write SYSVOL (the configuration of the domain) | UNC path | `smbclient` with Kerberos |
| Read the audit log on a share | UNC path | `smbclient` with Kerberos |
| Add a line to the audit log on a share | UNC path, append only | Samba Python bindings (`libsmb`) |
| Permissions of the share of the audit log | .NET access control | Samba Python bindings (`libsmb`) |
| Log of the system | Windows event log | syslog / journald (`logger`) |

### The windows

The windows are [Avalonia 11](https://avaloniaui.net/), hosted by PowerShell 7
([user interface](user-interface.md)):

- **The runtime**: `Initialize-OADUCAvaloniaRuntime` loads it once per process, for the runtime of
  the computer (`win-x64`, `win-arm64`, `linux-x64`, `linux-arm64`, `osx`). It is in
  `Avalonia/bin/<rid>` of the module, else in the data folder of the user; the first window
  installs it from nuget.org (or `OADUC_NUGET_SOURCE`), each package checked against the SHA-512
  pinned in `Resources/AvaloniaPackages.json`. Each file of the runtime is checked against its
  pinned SHA-256 each time it is loaded, with no other library in its folder.
  `OADUC_AVALONIA_NO_DOWNLOAD=1` forbids the download.
- **The XAML** of each window is a string (`Get-OADUCLauncherWindowXaml`,
  `Get-OADUCAuditLogWindowXaml`), translated, then parsed at runtime
  (`AvaloniaRuntimeXamlLoader.Parse`): no compiled assembly of the module.
- **The loop**: each window runs its own dispatcher loop (`Invoke-OADUCWindowLoop`,
  `Dispatcher.UIThread.MainLoop`) until it is closed: the call blocks.

### The processes of the launcher

`Start-OADUC` opens the launcher: a tile for each console. A click on a tile starts the console in
a PowerShell process of its own (`Start-OADUCToolProcess`): the pwsh of the session, without its
profile, imports the same OADUC and runs the command of the tile in the language of the launcher.
The command line can be read in the list of the processes (no encoded command).

- Several consoles can be open at once, one that fails does not close the others, and they stay
  open once the launcher is closed.
- The tile of an open console is disabled until its process ends.
- A console that does not open writes why in a temporary file and stops with the code 1: the
  launcher says it (`<command> did not open: ...`), and the technical log has it.

Run in the process of the launcher, a console would run in its loop: the handlers of one window
would find the variables of another, and closing the launcher would stop the consoles opened from
it, their windows left open without their code (HGPM met it).

## Principles

- **No password is ever handed to a tool**: Kerberos for `smbclient` and the Samba Python bindings
  (never a prompt: no standard input, `--use-kerberos=required`), never a password over plain LDAP
  outside Windows.
- **A command of the system never waits for the user**: its standard input is closed at once, it
  is stopped after a time limit, and the technical log has it (`Invoke-OADUCNativeCommand`).
- **The rights are those of the domain**: the console reads what the account may create and
  whether it administers the domain, and lets the domain refuse the rest; only the administrators
  of the domain write its configuration (SYSVOL).
- **A change goes through one gate**: refused for a directory read only, or by an add-on, before
  anything is written; once made, it goes to the audit log.
- **No file is half written**: a file of SYSVOL is written aside, then renamed over the former one.
- **Read as data**: the configuration files are read with `Import-PowerShellDataFile`, never run.
- **What the console does not know is kept**: a setting written by a newer console is left out with
  a warning, and kept when the configuration is saved again; the ACEs it does not edit are kept
  byte for byte.
