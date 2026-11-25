<#
    Icons of the windows of OADUC: Microsoft Fluent UI System Icons (the Windows 11 icons,
    MIT license), shipped with the module in Resources/Icons as SVG files. Emoji were used
    before, but most Linux desktops have no font to draw them.

    Each SVG holds monochrome paths: their data, prefixed with F1 (non-zero fill rule, as in
    SVG), is a geometry Avalonia parses itself, in XAML or through a binding. Kept free of any
    Avalonia type so the trees can be built and tested without a UI.
#>

# Colour of the tree icons, close to the Windows ones and readable on the light and dark themes.
$script:OADUCIconBrush = @{
    # Containers and organizational units, the builtin domain, the other objects
    'folder'            = '#E8A93A'
    'organization'      = '#E8A93A'
    'library'           = '#8764B8'
    'document'          = '#3A96DD'
    'folder-prohibited' = '#E8A93A'
    # The domain
    'globe'             = '#0F6CBD'
    # Users, groups, computers, domain controllers
    'person'            = '#0F6CBD'
    'people'            = '#107C10'
    'desktop'           = '#0F6CBD'
    'server'            = '#5C2E91'
    'lock-closed'       = '#CA5010'
    'key'               = '#CA5010'
    'shield'            = '#107C10'
    'delete'            = '#8A8886'
}

# Path data of an icon of Resources/Icons ('folder' for folder.svg).
function Get-OADUCIconData {
    [CmdletBinding()]
    [OutputType([string])]
    param(
        [Parameter(Mandatory)]
        [string]$Name
    )

    if (-not $script:OADUCIconData) { $script:OADUCIconData = @{} }
    $data = $script:OADUCIconData[$Name]
    if (-not $data) {
        $file = Join-Path $PSScriptRoot 'Resources' 'Icons' "$Name.svg"
        if (-not (Test-Path -LiteralPath $file)) { throw "Icon not found: $file" }
        $svg = [xml](Get-Content -LiteralPath $file -Raw)
        $paths = @($svg.GetElementsByTagName('path') | ForEach-Object { $_.GetAttribute('d') })
        if (-not $paths) { throw "No path in the icon $file" }
        $data = 'F1 ' + ($paths -join ' ')
        $script:OADUCIconData[$Name] = $data
    }
    $data
}

# Names of the icons shipped with the module.
function Get-OADUCIconName {
    [CmdletBinding()]
    [OutputType([string])]
    param()

    Get-ChildItem -LiteralPath (Join-Path $PSScriptRoot 'Resources' 'Icons') -Filter '*.svg' | ForEach-Object BaseName | Sort-Object
}

# Gives a tree node an icon: its name, path data and colour.
function Set-OADUCTreeNodeIcon {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [AvaloniaTreeNode]$Node,

        [Parameter(Mandatory)]
        [string]$Name
    )

    $Node.Icon = $Name
    $Node.IconData = Get-OADUCIconData -Name $Name
    $Node.IconBrush = $script:OADUCIconBrush[$Name]
}
