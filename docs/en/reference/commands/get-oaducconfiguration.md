# Get-OADUCConfiguration

Shows the configuration of OADUC for the domain, and where it comes from.

_The help of the command, as `Get-Help Get-OADUCConfiguration -Full` gives it._

## Syntax

```powershell
Get-OADUCConfiguration [[-Directory] <OADUCDirectory>] [[-Server] <string>] [<CommonParameters>]
```

## Description

The configuration is the Resources/Configuration.psd1 of the module (every setting with its default, commented), with over it the configuration of the domain: Configuration.psd1 in SYSVOL\<domain>\OADUC on the domain controller, which holds only the settings it changes. It is the same for every console of the domain, and only the administrators of the domain can write it (SYSVOL: Authenticated Users read it); there is no configuration of the user. It is read as data, never run; one that cannot be read or holds a wrong value is reported and left out.

The configuration in use is the one of the last domain read (Get-OADUCDirectory, the window, or a command given -Directory); -Directory or -Server reads another one.

It sets the central audit log (Audit), the technical log (Log), the version of OADUC the consoles need (Console), what the consoles show (View), and the settings of the add-ons (AddOns).

## Parameters

### -Directory

Directory of the domain (Get-OADUCDirectory).

| Type | Required | Position | Default value | Accepts pipeline input |
|---|---|---|---|---|
| `OADUCDirectory` | No | 1 | None | No |

### -Server

Domain controller to read the domain from, without -Directory.

| Type | Required | Position | Default value | Accepts pipeline input |
|---|---|---|---|---|
| `String` | No | 2 | None | No |

## Examples

### Example 1

```powershell
Get-OADUCConfiguration -Server dc1.contoso.com
```

### Example 2

```powershell
# An administrator of the domain: the central audit log on a share
$Path = (Get-OADUCConfiguration).DomainPath
Set-Content -Path $Path -Value "@{ Audit = @{ Path = '\\files\ad-audit' } }"
```

## Outputs

- `System.Management.Automation.PSObject`

## Related

- [All the commands](../commands.md)
