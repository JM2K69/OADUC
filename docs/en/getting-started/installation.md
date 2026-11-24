# Installation

OADUC is a PowerShell module. It needs **PowerShell 7.4 or later** on every platform; what
else it needs depends on the platform.

## The module

OADUC is not on the PowerShell Gallery yet: build it from the repository (the branch `main`).

=== "From the repository"

    ```powershell
    git clone https://github.com/JM2K69/OADUC.git
    cd OADUC
    pwsh -File CI/03_Build.ps1          # builds OADUC/OADUC.psm1 from Code/
    Import-Module ./OADUC/OADUC.psd1
    ```

=== "PowerShell Gallery"

    Once it is published, with PSResourceGet, the module of PowerShell 7.4 and later that
    replaces PowerShellGet (`Install-Module`). OADUC is an alpha version: `-Prerelease`.

    ```powershell
    Install-PSResource -Name OADUC -Prerelease -Scope CurrentUser
    Import-Module OADUC
    ```

## The Avalonia runtime { #the-avalonia-runtime }

The windows run on Avalonia 11. Its assemblies are not shipped with the module: the first time a
window opens, OADUC downloads the 21 NuGet packages of `Resources/AvaloniaPackages.json` for the
runtime of the computer (`win-x64`, `win-arm64`, `linux-x64`, `linux-arm64`, `osx`), checks each
one against its pinned SHA-512 (the hash of the nuget.org catalog) before extracting anything,
then each file of the runtime against its pinned SHA-256, and puts them in place at once. OADUC
checks these files again each time it loads them, and refuses a library added next to them.

- They go into the module folder (`Avalonia/bin/<rid>`) when it can be written to, else into the
  data folder of the user (`%LOCALAPPDATA%\OADUC\Avalonia` on Windows,
  `~/.local/share/OADUC/Avalonia` on Linux).
- `OADUC_AVALONIA_NO_DOWNLOAD=1` forbids the download (offline computers: the
  [offline archives](offline.md) of each release have the runtime).
- `OADUC_NUGET_SOURCE` takes them from an internal NuGet feed, or a folder of `.nupkg` files,
  instead of nuget.org; the pinned hashes apply all the same
  ([offline installation](offline.md#internal-nuget-feed)). A download is tried three times, two
  minutes each.
- `Avalonia/Get-AvaloniaBinaries.ps1` installs them beforehand, or for another computer. It loads
  the module: from the repository, build it first (`CI/03_Build.ps1`).

```powershell
./OADUC/Avalonia/Get-AvaloniaBinaries.ps1 -Rid linux-x64
```

The commands that do not open a window (`Get-OADUCDirectory`, `Get-OADUCAuditLog`,
`Invoke-OADUCAuditRetention`...) never need Avalonia.

## Windows

| Need | Why | How |
|---|---|---|
| A domain account | OADUC reads the domain with the identity of the session (Kerberos) | log on with it, or give `-Credential` |

Nothing else: LDAP goes through the library of Windows (a signed and sealed session), SYSVOL and
the share of the audit log through their UNC path (`\\dc\SYSVOL\domain\OADUC`), with the identity
of the session.

!!! warning "A session opened by SSH with a key"
    An OpenSSH session opened with a key has no network credentials (S4U logon): LDAP binds
    fail and SYSVOL cannot be reached. Run OADUC in an interactive session, or over SSH with a
    password.

!!! note "-Credential on Windows"
    On Windows, a domain read with `-Credential` is read with that account in the directory
    **and in SYSVOL**: OADUC opens an SMB connection to `\\<dc>\SYSVOL` with it, as
    `net use \\<dc>\SYSVOL /user:...` does. Windows has one account per server in a session: if
    the session already reaches that server with another account, OADUC says so
    (`net use \\<dc>\* /delete` closes those connections).

## Linux

| Need | Why | Debian / Ubuntu | RHEL / Fedora |
|---|---|---|---|
| OpenLDAP client library | LDAP from .NET | `apt install libldap2` | `dnf install openldap` |
| SASL GSSAPI module | Kerberos over LDAP | `apt install libsasl2-modules-gssapi-mit` | `dnf install cyrus-sasl-gssapi` |
| Kerberos client | the ticket OADUC uses (`kinit`), and its check (`klist`) | `apt install krb5-user` | `dnf install krb5-workstation` |
| `smbclient` | read and write SYSVOL (the configuration of the domain), read the audit log on a share, archive its old months | `apt install smbclient` | `dnf install samba-client` |
| `python3`, the Samba Python bindings | write the audit log on a share (append only), read the owners of its files, prepare the share (`Initialize-OADUCAuditShare`) | `apt install python3-samba` | `dnf install python3-samba` |
| A graphical session | the windows (X11, or Wayland with XWayland) | | |

OADUC authenticates with **Kerberos**: get a ticket first, and give the domain controller by its
DNS name (Kerberos needs the name, not the IP address).

```bash
kinit administrator@HARDENBOX.LABO
klist
```

OADUC checks the ticket (`klist -s`) before it reaches SYSVOL or changes the domain: an expired
ticket stops it before anything is written. A password is never given to `smbclient`, and never sent over plain LDAP: with
`-Credential`, use `-UseSsl` (LDAPS). SYSVOL and the share of the audit log are reached with
Kerberos only: a domain read with `-Credential` cannot read the configuration of the domain, the
defaults apply.

## Check the installation

```powershell
Import-Module OADUC
Get-Command -Module OADUC        # the 15 public commands
Get-OADUCDirectory -Server dc.hardenbox.labo | Select-Object DomainName, ServerType, Account, Source
```

On Linux, without the OpenLDAP library, `Get-OADUCDirectory` says what to install; without the
SASL GSSAPI module or a ticket, the error of the connection says it too.

## Updates { #updates }

The import of the module says its version, and the command that installs a newer one when the
PowerShell Gallery has it:

```text
PS> Import-Module OADUC
OADUC 0.1.0-alpha
OADUC 0.1.1-alpha is available on the PowerShell Gallery: Update-PSResource -Name OADUC -Prerelease, then open a new PowerShell session. (Test-OADUCUpdate for the details; OADUC_SKIP_UPDATE_CHECK=1 skips this check.)
```

The import reads the Gallery at most once a day (`UpdateCheck.json` in the local data folder of
the user, `OADUC`), and waits 8 seconds at most: without network, it gives the version only, and
does not try again for an hour. It does not read it in a CI, in a session started with
`-NonInteractive`, nor with `OADUC_SKIP_UPDATE_CHECK=1`. The new version is used by a new
PowerShell session: the one running keeps the module it imported.

`Test-OADUCUpdate` tells whether a newer version of OADUC is published on the PowerShell Gallery,
and gives the command that installs it. It compares the version loaded with the latest of the
Gallery as semantic versions: `0.1.4-alpha` comes before `0.1.4-beta`, itself before `0.1.4`. The
prereleases count when the version loaded is one (or with `-Prerelease`).

```powershell
Test-OADUCUpdate
# Name             : OADUC
# InstalledVersion : 0.1.0-alpha
# LatestVersion    : 0.1.1-alpha
# UpdateAvailable  : True
# UpdateCommand    : Update-PSResource -Name OADUC -Prerelease

if (Test-OADUCUpdate -Quiet) { Update-PSResource -Name OADUC -Prerelease }
```

The [add-ons](../technical/add-ons.md) installed from the Gallery are updated with OADUC: the
command names them (`Update-PSResource -Name OADUC, OADUC.Contoso`), and `Test-OADUCUpdate` gives
their versions in `AddOns`. With an add-on whose package brings OADUC, OADUC is updated with that
package: the import does not offer the Gallery, and `Test-OADUCUpdate` names the add-on in
`Package`.

### Update OADUC

1. **Close** the windows of OADUC (`Start-OADUC`, `Show-OADUCAuditLog`) and the PowerShell
   sessions that imported it: a session keeps the module it imported.
2. **Install** the new version, as the module was installed:

    === "PowerShell Gallery"

        ```powershell
        Update-PSResource -Name OADUC -Prerelease
        ```

        The new version goes beside the old one (a folder per version in `Modules/OADUC`). A
        module installed for all users (`-Scope AllUsers`) is updated as an administrator, with
        `-Scope AllUsers` (`sudo pwsh` on Linux).

    === "From the repository"

        ```bash
        cd OADUC
        git pull
        pwsh -File CI/03_Build.ps1
        ```

        The import of a checkout then suggests `Install-PSResource`: it installs the version of the
        Gallery beside the checkout, which keeps its own.

3. **Check** in a new PowerShell session: the import gives the new version, without the line
   `is available`.

    ```powershell
    Import-Module OADUC
    Get-PSResource -Name OADUC          # the versions installed
    ```

4. Optionally, **remove** an old version: `Uninstall-PSResource -Name OADUC -Version <version>`.

The changes of each version are in the [changelog](../changelog.md).
