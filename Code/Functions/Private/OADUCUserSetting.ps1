<#
    Settings of the user kept between sessions (the theme, the language of the launcher):
    <config>/OADUC/settings.json (~/.config on Linux, %APPDATA% on Windows). Unreadable settings are
    as no settings. They are the user's own: the settings of the domain are in its configuration
    (OADUCConfiguration.ps1).
#>

function Get-OADUCUserSettingPath {
    [CmdletBinding()]
    [OutputType([string])]
    param()

    if ($env:OADUC_SETTINGS_PATH) { return $env:OADUC_SETTINGS_PATH }
    $config = [Environment]::GetFolderPath([Environment+SpecialFolder]::ApplicationData)
    if (-not $config) { $config = Join-Path $HOME '.config' }
    Join-Path $config 'OADUC' 'settings.json'
}

function Get-OADUCUserSetting {
    [CmdletBinding()]
    param()

    $path = Get-OADUCUserSettingPath
    $settings = @{}
    if (Test-Path -LiteralPath $path -PathType Leaf) {
        try {
            $read = Get-Content -LiteralPath $path -Raw -ErrorAction Stop | ConvertFrom-Json -AsHashtable -ErrorAction Stop
            if ($read -is [hashtable]) { $settings = $read }
        } catch {
            Write-Verbose "Settings $path ignored: $($_.Exception.Message)"
        }
    }
    $settings
}

function Set-OADUCUserSetting {
    [CmdletBinding(SupportsShouldProcess)]
    param([Parameter(Mandatory)] [hashtable]$Values)

    $path = Get-OADUCUserSettingPath
    $settings = Get-OADUCUserSetting
    foreach ($name in $Values.Keys) { $settings[$name] = $Values[$name] }
    if (-not $PSCmdlet.ShouldProcess($path, 'Save the settings')) { return }
    try {
        $null = New-Item -ItemType Directory -Path (Split-Path -Parent $path) -Force -ErrorAction Stop
        $settings | ConvertTo-Json | Set-Content -LiteralPath $path -Encoding utf8 -ErrorAction Stop
    } catch {
        Write-Verbose "Settings not saved in ${path}: $($_.Exception.Message)"
    }
}
