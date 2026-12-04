# Tests

The tests are [Pester](https://pester.dev) tests (5.5 or later; the CI pins 6.2.0), in
`CI/tests`, run against the built module. `CI/Invoke-Tests.ps1` builds the module, then runs them:

```powershell
./CI/Invoke-Tests.ps1                                                   # builds, then every test
./CI/Invoke-Tests.ps1 -Path ./CI/tests/OADUC.Audit.tests.ps1 -NoBuild   # one file, the module already built
./CI/Invoke-Tests.ps1 -NoBuild -OutputPath TestResults.xml              # the results as NUnit XML
```

Each test file imports the built module: never build again while a suite runs.

| File | Covers |
|---|---|
| `OADUC.AccessControl.tests.ps1` | security descriptors: read and written back byte for byte, their SDDL, SIDs to bytes and back |
| `OADUC.Account.tests.ps1` | the actions on an account: enabled, disabled, unlocked, its password reset (as the policy of the account asks, never written to the logs), in memory, over LDAP (the requests mocked) and by the commands |
| `OADUC.AddOn.tests.ps1` | the [add-ons](add-ons.md): found and loaded once, refused (another contract, another OADUC), failed; their versions and the updates of OADUC; the hooks `BeforeChange` and `AuditEntry`; the language of the interface |
| `OADUC.Audit.tests.ps1` | the audit log: a change written once the domain accepted it, the log of the system first, the chain of the lines, the check of the tier and the owner, the lines of HGPM left out, `Audit.Enabled`, the export to CSV; `Audit.Path`; the central log, a folder per tier (the Python bindings of Samba on Linux, mocked); the import of the log of a console; the permissions of the share |
| `OADUC.AvaloniaInstall.tests.ps1` | the Avalonia runtime: its pinned packages and files, where it is looked for, its install (a package or a file not the one pinned, `OADUC_AVALONIA_NO_DOWNLOAD`, `OADUC_NUGET_SOURCE`, three tries), the checks before it is loaded |
| `OADUC.Configuration.tests.ps1` | the configuration of the domain: the defaults, the keys of the domain, a configuration left out and why, the settings a newer console wrote, those of the add-ons, saved and read again, in the SYSVOL share; an administrator of the domain known by the SIDs of its groups |
| `OADUC.GroupMember.tests.ps1` | the members of the groups: the scopes, a group not in itself, the primary group kept, in memory, over LDAP and by the commands |
| `OADUC.Gui.tests.ps1` | the real windows (`-OnShown`): the launcher (its tiles, a console in a process of its own, **About**, the theme of every window and of another process, the loop of each window, its language), the console of the users and computers (the tree, the list, the search, the properties, the menus of a right-click, New, Reset Password, Resultant Password Settings, Move, Delete, Rename, Add to a group, the members in the properties, the protection, LAPS and Security pages, a directory read only), the console of the password settings (the PSOs, their menu, the window of a PSO, Delete, the resultant settings of an account), the console of the delegation (the roles and who holds them, their menu, the window of a role, Delegate this role, who holds what and its drift, Grant the missing entries again, Take back, a directory read only, French), the roles in the window Delegation of Control, the DNS Manager (the zones, the folders of a zone and of a reverse zone, a folder opened from the list, Refresh, French), the audit log window, an error no handler caught, the operations in the background |
| `OADUC.Ldap.tests.ps1` | `smb.conf` and `krb5.conf`, the platform, the directory read over LDAP (from entries, without a server: the tree of the containers, their kind, what the account may create), the PDC emulator, the directory service, the commands of the system, the LDAP errors; and against a domain controller, its changes in `OU=OADUC Tests` |
| `OADUC.Dns.tests.ps1` | the DNS: the records as the domain controllers write them (A, AAAA, CNAME, NS, PTR, MX, SRV, TXT, SOA, another type; values read on Samba AD and on Windows), the properties of the zones (their type, dynamic updates, aging, the length of a name ignored), the zones and records of the sample, over LDAP mocked (the three partitions, a deleted node left out); the records written byte for byte as the labs wrote them and read back, their checks, in memory (the serial, the conflicts, the pointer of a host) and over LDAP mocked (a new node, a node brought back, a change at once, a node tombstoned with its last record), the zones made, changed (the properties not known kept) and deleted |
| `OADUC.Laps.tests.ps1` | LAPS: the kind and expiration of a computer, the JSON of Windows LAPS, the passwords of each kind in memory and over LDAP (mocked), the audit log of the reads and expirations (never the password), the commands; the encrypted passwords: the key derivation of the group keys, the key agreement DH and ECDH, the key unwrap (RFC 3394), blobs encrypted by OADUC as Windows does and decrypted, the history, GetKey mocked |
| `OADUC.Localization.tests.ps1` | the texts of the interface: each text of the code and of the XAML translated in each file of `Resources/Strings`, with the same values, the windows parsed once translated; the language chosen |
| `OADUC.Log.tests.ps1` | the technical log (`Log.Level`, a file per day, its retention, a command that fails), the log of the system (the event IDs, `logger` on Linux, `Log.SystemLog` off), the retention of the audit log |
| `OADUC.NewObject.tests.ps1` | the objects of New: their names and logon names, a name or an account twice refused, a user deleted again when its password is refused, the protection from accidental deletion of an organizational unit |
| `OADUC.Object.tests.ps1` | the objects of a container and of a search, from LDAP entries: their class, their type as Active Directory Users and Computers names it, their state |
| `OADUC.ObjectChange.tests.ps1` | Rename, Move, Delete and the protection from accidental deletion: the tree following, a container not below itself, a container that holds objects deleted with `-Recursive` only, an object protected refused |
| `OADUC.Password.tests.ps1` | the generator: the characters and the words drawn, the complexity of a domain, the names of the account left out, the lists of words, the settings `Password.*` |
| `OADUC.PasswordPolicy.tests.ps1` | the password policies: the policy of the domain, the PSO and which one applies (directly, through the groups, the rule of Windows and of Samba), the answer of the domain controller; the checks of the settings of a PSO, the PSOs created, changed and deleted in memory and over LDAP (the requests mocked), and their commands |
| `OADUC.Permission.tests.ps1` | the permissions of an object: the access and what it applies to in words (in English and French), the names of the schema and of the accounts, the entries described turned into ACEs, the permissions of a directory in memory computed as a domain controller does (inheritance, inheritance disabled, the protection from accidental deletion), over LDAP mocked (the names of the forest, where an inherited entry comes from); the changes: an entry added once and removed (never an inherited one), the owner, the inheritance disabled and enabled, `-WhatIf`, the DACL written without its inherited entries, the add-ons and the audit log; the delegation of control: the tasks, their entries granted and taken back, those of LAPS and of SELF, the delegations found granted or partial; the roles (defined, changed, renamed, deleted in the configuration of the domain, refused and why, granted and taken back, found granted or partial); what an account manages (an object, a container, SELF, its groups), greyed or hidden |
| `OADUC.Property.tests.ps1` | the pages of the properties of each kind of object, their values, the members of a large group read range by range |
| `OADUC.Public.tests.ps1` | the manifest, the commands exported, `-WhatIf` and `-Confirm` on the commands that write, the help of each command and its page on the documentation site |
| `OADUC.Release.tests.ps1` | the build reproducible, the package of a release (`SHA256SUMS`, signature, catalog), the rules of the workflows |
| `OADUC.StatusBar.tests.ps1` | the items of the status bar, the version of OADUC and its dot |
| `OADUC.Update.tests.ps1` | the versions of OADUC, `Test-OADUCUpdate` (the Gallery mocked), the check at the import |
| `OADUC.WellKnownSid.tests.ps1` | the well-known accounts: their table, the names typed |
| `OADUC.WindowCode.tests.ps1` | the code of the windows: no named control assigned again in a view, where it is a variable of the window |

`Fixtures/LdapDirectory.ps1` makes LDAP entries without a server; `OADUCTextKey.ps1` finds the
texts of the code and of the XAML for the localization tests.

`CI/Invoke-Tests.ps1` sets what keeps the tests away from the computer and its user:

| Variable | Why |
|---|---|
| `OADUC_SKIP_UPDATE_CHECK=1` | the import of the module does not read the PowerShell Gallery |
| `OADUC_NO_ADDON=1` | no add-on installed is loaded: `OADUC.AddOn.tests.ps1` has its own |
| `OADUC_LOG_PATH`, `OADUC_SKIP_SYSTEM_LOG=1` | the errors the tests make on purpose go to a technical log of their own, not to the log of the system |
| `OADUC_SETTINGS_PATH` | the settings of the tests, not those of the user |

The GUI tests need the Avalonia runtime: `./OADUC/Avalonia/Get-AvaloniaBinaries.ps1` installs it
(the first `Start-OADUC` too). Without it they are skipped, with a warning.

PSScriptAnalyzer runs on the sources, with the settings of the repository:

```powershell
Invoke-ScriptAnalyzer -Path ./Code -Recurse -Settings ./PSScriptAnalyzerSettings.psd1
```

## Against a domain controller

The tests *Get-OADUCDirectory against a domain controller* (`OADUC.Ldap.tests.ps1`) run when
`OADUC_TEST_LDAP_SERVER` names a domain controller. They read the domain, and expect an
administrator of the domain: on Windows the identity of the session, on Linux a Kerberos ticket.
They write only below the organizational unit `OADUC Tests` of the domain (never an object of Tier
0): each test makes an organizational unit of its own there, and deletes it once done. One PSO,
`oaduc-test-pso`, is made in the Password Settings Container, applied only to accounts of that
organizational unit, and deleted at the end. A computer of that organizational unit gets a Windows
LAPS password written as a LAPS client writes it (when the schema has Windows LAPS), read and
expired by OADUC, then an encrypted one for the Domain Admins, decrypted with the key of the domain
controller (a Samba AD domain controller does not serve it: the error that says so is checked).

```powershell
$env:OADUC_TEST_LDAP_SERVER = 'dc.contoso.com'      # Windows: the identity of the session
./CI/Invoke-Tests.ps1
```

### On a Linux computer

The repository copied to the computer (an archive made with `tar`, or `git`), the tests run there,
the GUI tests in the X session of its desktop. From an SSH session, `DISPLAY` and `XAUTHORITY` give
the X server of the session open on the desktop (Xwayland on a GNOME desktop):

```bash
kinit administrator@HARDENBOX.LABO
export OADUC_TEST_LDAP_SERVER=dc.hardenbox.labo
export DISPLAY=:0
export XAUTHORITY=$(ls /run/user/$(id -u)/.mutter-Xwaylandauth.* | head -1)
pwsh -File CI/Invoke-Tests.ps1
```

### Against DHCP servers

The tests of the DHCP servers of a lab (`OADUC.Dhcp.tests.ps1`) run when their variables name
them. They work in the scope `192.168.250.0/24` (named *OADUC Tests*, its reservation
`192.168.250.110`, a lease, the option 3) or, for ISC dhcpd, in its first scope, and put back what
they change; the secrets are read from files, never from a variable:

| Server | Variables |
|---|---|
| Kea | `OADUC_TEST_KEA_URI` (its REST API), `OADUC_TEST_KEA_USER` (`kea-api` by default), `OADUC_TEST_KEA_PASSWORD_FILE` |
| Windows Server | `OADUC_TEST_DHCP_WINDOWS` (its DNS name); on Linux a Kerberos ticket, and `OADUC_TEST_DHCP_RPC_BINDING` when the server is reached through a tunnel (`ncacn_ip_tcp:127.0.0.1[13500,seal,target_hostname=adds.powershell.labo]`) |
| ISC dhcpd | `OADUC_TEST_ISC_HOST` (OMAPI), `OADUC_TEST_ISC_KEY_FILE` (the secret of `omapi_key`), `OADUC_TEST_ISC_CONFIGURATION` and `OADUC_TEST_ISC_LEASES` (its files) |

The authorization of a DHCP server is checked in the domain of `OADUC_TEST_LDAP_SERVER`: an entry
`oaduc-test-dhcp.<domain>` added to `CN=NetServices` of the configuration of the forest, then taken
out.

### The labs

The lots are checked against two labs, a Samba AD domain and a Windows Server domain, with an
administrator of the domain and with an account of Tier 1:

| Lab | Accounts | Permissions, delegation, roles | LAPS | DNS |
|---|---|---|---|---|
| Samba AD 4.22 (`dc.hardenbox.labo`), from Linux | Administrator and TIERS1 (Tier 1), their Kerberos tickets | `OADUC.Ldap.tests.ps1` in `OU=OADUC Tests`; for TIERS1, the console Delegation and Roles greys the delegations of Tier 2 | the schema of Windows LAPS added; a clear password read and expired; an encrypted one refused with why (Samba serves no group key) | the zones `oaduc-tests.hardenbox.labo` and `0.99.10.in-addr.arpa` (a network of no lab) created, their records written, changed and deleted (a pointer with its host), the zone changed, then both deleted; `dig` answers each change at once; the records of a zone delegated to TIERS1, who writes them then (refused before, the properties of the zone still refused) |
| Windows Server (`ADDS.powershell.labo`), from a member | Administrator, in its session; tiers1 (Tier 1, `runas`) | a script of checks in `OU=OADUC Tests`: an entry, the owner, the inheritance, the tasks, what a group manages, a role granted, partial, granted again, taken back, who holds what; the entries of the tasks of LAPS the same as those of `Set-LapsADReadPasswordPermission`, `Set-LapsADResetPasswordPermission` and `Set-LapsADComputerSelfPermission`, and those found granted; for tiers1, what it manages, who holds what greyed, and no LAPS password of a computer it does not manage (clear or encrypted, the one of the member too) | the schema of Windows LAPS and the KDS root key of the forest: passwords encrypted by Windows (`NCryptProtectSecret`, as a LAPS client does) and their history decrypted by OADUC as `Get-LapsADPassword` does, the time of their header, a clear password; and a real client: a GPO of Windows LAPS made with HGPM for the member (Active Directory, encrypted, a history), the computers let write their own password by OADUC alone, the password the client wrote decrypted, checked against the local account, expired by OADUC, rotated by the client, its history | the same zones (`oaduc-tests.powershell.labo`) by a script: `Resolve-DnsName` answers once the DNS server read the directory again (the new zone after 81 seconds, its SOA changed after 3 minutes, its deletion after 6), `Get-DnsServerZone` and `Get-DnsServerZoneAging` see what OADUC wrote; the tasks of the DNS delegated to a test group, the entries read by Windows on the zone (`Get-Acl`) |

### What a job must run

`CI/Invoke-Tests.ps1 -RequireRun` names the blocks (`Describe`, `Context`, wildcards) a run is
there for: a test of them skipped with its block (a runtime of Avalonia missing, a variable of the
domain misnamed) or not run, or no test of them at all, fails the run. A test that skips itself for
another platform (`-Skip:$IsWindows`) does not. With `pwsh -File`, the blocks are one text
separated by commas. Each run writes a table of its files (passed, failed, skipped, not run) to the
summary of its job on GitHub (`GITHUB_STEP_SUMMARY`).

```powershell
./CI/Invoke-Tests.ps1 -NoBuild -RequireRun '* window', 'Errors of the windows', 'Operations in the background'
```

## CI

`.github/workflows/ci.yml` runs five jobs on each push to `main` and on each pull request, and for
the release workflow (with the rights to read the repository only; the actions pinned to a commit,
Pester and PSScriptAnalyzer to a version). A new push of a pull request stops the run of the former
one.

| Job | Runs |
|---|---|
| `build` | builds the module once (`CI/03_Build.ps1`, on Ubuntu), checks its manifest is the one of the repository, and gives it to the other jobs (the artifact `module`, without the Avalonia runtime): they test this one, and the release publishes it |
| `test` | builds the module again on Windows and checks it is the same bytes (the build is reproducible), PSScriptAnalyzer on `Code/` (no error, no warning), stages the Avalonia runtime (`Get-AvaloniaBinaries.ps1 -Rid win-x64`, cached), then every test on `windows-latest`; the windows must run (`-RequireRun '* window', 'Errors of the windows', 'Operations in the background'`) |
| `test-linux` | every test on `ubuntu-latest`, the GUI ones included, on a virtual X server (Xvfb, 1920 x 1080), the runtime `linux-x64` staged; the windows must run |
| `test-samba` | a Samba AD domain controller provisioned on the runner (`CI.TEST`, `dc.ci.test`) with its DNS server (on the address of the runner, for the tests of the DNS), a Kerberos ticket of its administrator, the test OU `OU=OADUC Tests` made over LDAP (the tests that write make their objects below it), the domain read once (a clear error first), then `OADUC.Ldap.tests.ps1` and `OADUC.Audit.tests.ps1` with `OADUC_TEST_LDAP_SERVER=dc.ci.test`; *Get-OADUCDirectory against a domain controller* must run. On `ubuntu-24.04` and `ubuntu-26.04`, each with its Samba |
| `test-dhcp` | Kea (its control agent, the hook `lease_cmds`, a lease added over its API) and ISC dhcpd (OMAPI with a key of its own) on two dummy interfaces of `ubuntu-24.04`, then `OADUC.Dhcp.tests.ps1` with their variables; *Kea of the lab* and *ISC dhcpd of the lab* must run |

The page of each public command (`docs/<language>/reference/commands/`, and its entry in the menu)
is written from its help by `CI/Update-CommandReference.ps1`, after `CI/03_Build.ps1`; the first
`.LINK` of the help of a command is its page, which `Get-Help <command> -Online` opens. A test
checks that the pages are those of the help.

`.github/workflows/release.yml` publishes the module on the PowerShell Gallery for a tag of a
version (`v0.1.0-alpha`) only, never for a commit. It runs the jobs of the CI on the tagged commit,
then, on Windows, with the rights it needs and those only:

1. `CI/04_Publish.ps1` checks the version (the tag is the version of the manifest, `CHANGELOG.md`
   has its section, the Gallery does not have it yet);
2. `CI/05_Package.ps1` makes the package from the module the tests ran (the artifact `module`,
   never a build of its own): signed with Authenticode, with its catalog `OADUC.cat`, when the
   secrets `CODE_SIGNING_PFX` and `CODE_SIGNING_PASSWORD` are given; its archive, the
   [offline archives](../getting-started/offline.md) with the Avalonia runtime of each platform,
   and `SHA256SUMS`;
3. `actions/attest` attests every file of `SHA256SUMS`;
4. `CI/04_Publish.ps1` publishes the package with the secret `PSGALLERY_API_KEY`, and the release
   of GitHub is created with the notes of the version, the archives and `SHA256SUMS`.

The secrets are those of the environment `psgallery`, whose protection rules apply before they are
given.

The documentation is built and published by `.github/workflows/docs.yml`: built for each pull
request that changes it (a page or a configuration broken fails it), published on GitHub Pages from
`main` only. It makes the Changelog page from `CHANGELOG.md`, and puts the version of the module and
the commit the site is built from in the footer of every page. It fetches the whole history of git:
each page says its authors (`git-authors`, Zensical 0.1.5) and the dates of its last change and of
its creation (`git-revision-date-localized`).
