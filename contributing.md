# Contributing

Thanks for taking the time to contribute. OADUC manages the objects of real domains, often with the
rights of a Tier 0 account: every change is reviewed with that in mind.

## Code of Conduct

This project follows its [code of conduct](code-of-conduct.md).

## Reporting a bug

Check the [issues](https://github.com/JM2K69/OADUC/issues) first, then open one with the bug report
template. What helps most:

- the version of the module (`Get-Module OADUC -ListAvailable`, or the commit), of PowerShell
  (`$PSVersionTable`) and of the system;
- the domain controller: **Samba AD** (its version, `samba -V`) or **Windows Server** (its version);
- the console runs on Windows or Linux, with which account (an administrator of the domain, a
  delegated account);
- the exact steps, the command or the action of the console, and the whole error
  (`$Error[0] | Format-List * -Force` gives its stack);
- the technical log of the day: `oaduc-<yyyy-MM-dd>.log` in `%LOCALAPPDATA%\OADUC\Logs` on Windows,
  `~/.local/share/OADUC/Logs` on Linux (`Log.Level = 'Verbose'` in the configuration of the domain
  keeps every command);
- what you expected instead.

Remove what is private (names, SIDs, addresses) from logs and screenshots, and say where you did.

A security issue is not reported in an issue: see [SECURITY.md](SECURITY.md).

## Suggesting a feature

Open an issue with the feature request template: what you need to do, how you do it today (Active
Directory Users and Computers, the Active Directory Administrative Center, `samba-tool`, a script),
and how it would work on Samba AD and on Windows AD.

## Code

### The constraints of the project

- **PowerShell 7.4+ and Avalonia only**: no WPF, no Windows PowerShell 5.1, no compiled .NET code.
- **Windows and Linux**, **Samba AD and Windows AD**: a feature works on all four, or says clearly
  where it does not.
- **The rights are those of the domain**: the console never decides alone what an account may do;
  it reads the rights the domain gives, and the domain controller refuses the rest.
- **Refuse rather than guess**: when something cannot be checked (a group the domain does not know,
  a file of the runtime that changed), the console refuses rather than risk the wrong rights.
- **The names**: the model is in PowerShell classes prefixed `OADUC` (`OADUCDirectory`,
  `OADUCContainer`), the commands too (`Get-OADUCDirectory`). The code files stay ASCII: an accent is
  written `` `u{E9} ``.
- **The foundation is shared with HGPM**: LDAP, SYSVOL, the configuration, the logs, the audit log,
  the add-ons, the updates and the Avalonia interface come from [HGPM](https://github.com/JM2K69/PSGPOTools).
  A fix there is carried over to HGPM too, and the other way round.

### Build and tests

The sources are in `Code/` (`Classes`, `Functions/Private`, `Functions/Public`).
`CI/03_Build.ps1` concatenates them into `OADUC/OADUC.psm1`, which is not versioned:
always edit `Code/`, then build.

```powershell
pwsh -File CI/03_Build.ps1
pwsh -File CI/Invoke-Tests.ps1                                   # every test (Pester 5.5+), built first
pwsh -File CI/Invoke-Tests.ps1 -Path CI/tests/OADUC.Audit.tests.ps1
Invoke-ScriptAnalyzer -Path ./Code -Recurse -Settings ./PSScriptAnalyzerSettings.psd1   # no error, no warning
```

Each test file imports the built module: never build again while a suite runs (`-NoBuild` tests
the module already built). The GUI tests open the real window; they are skipped when the Avalonia
runtime is not installed (`OADUC/Avalonia/Get-AvaloniaBinaries.ps1`, after the build, or the first
`Start-OADUC`), and need a display on Linux. The tests against a domain run when
`OADUC_TEST_LDAP_SERVER` names a domain controller (with a Kerberos ticket on Linux): use a test
domain. The [technical documentation](https://jm2k69.github.io/OADUC/en/technical/tests/)
describes the suite.

### Releases

A commit never publishes the module: the CI only tests it. A version is published on the
[PowerShell Gallery](https://www.powershellgallery.com/packages/OADUC) when its tag is pushed:

1. In `OADUC/OADUC.psd1`, `ModuleVersion` (and `Prerelease`, `alpha` while the module is
   one); in `CHANGELOG.md`, the changes under `## <ModuleVersion> - <Prerelease>` (`## 0.1.0 - alpha`).
2. Check it: `./CI/03_Build.ps1; ./CI/04_Publish.ps1 -Tag v0.1.0-alpha` (without `-ApiKey`, nothing is sent).
3. Tag the commit and push the tag: `git tag v0.1.0-alpha; git push origin v0.1.0-alpha`.

The Release workflow (`.github/workflows/release.yml`) runs every test of the CI on the tagged
commit, then `CI/04_Publish.ps1`: the tag must be the version of the manifest, the version must have
its section in the changelog and not be on the gallery yet. It publishes the module the tests ran,
without the Avalonia runtime (downloaded at the first window), then creates the release of GitHub
with the notes of the changelog, the offline archives, `SHA256SUMS` and their attestation. The API
key is the secret `PSGALLERY_API_KEY` of the environment `psgallery` of the repository (Settings >
Environments), whose rules (a reviewer to approve) apply before it is given.

### Pull requests

- One goal per pull request, with what it changes and why.
- Tests: a bug fix comes with the test that failed before it; a feature with tests of what it
  does and of what it refuses.
- The documentation (`docs/en` and `docs/fr`) and the `CHANGELOG.md` follow the change; a feature
  of a console comes with its screenshots, in English and in French.
- A public command has a comment-based help (synopsis, each parameter, an example) whose first `.LINK` is
  its page on the site; after a change of a help, `./CI/03_Build.ps1; ./CI/Update-CommandReference.ps1`
  writes the pages of the commands again (a test checks they are those of the help).
- Write like the code around: its names, its comments (why, not what), its error messages (what
  happened and what to do).
- The CI must pass on Windows, Linux and against Samba.
