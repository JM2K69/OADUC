
# The parameters that take an account complete the well-known accounts (Tab): Authenticated Users,
# Domain Admins, Administrateurs... (OADUCWellKnownSid), in English or French, quoted when they
# hold a space.
$OADUCAccountCompleter = {
    param($CommandName, $ParameterName, $WordToComplete)
    $null = $CommandName, $ParameterName
    $word = "$WordToComplete".Trim("'", '"')
    foreach ($entry in [OADUCWellKnownSid]::All) {
        foreach ($name in @($entry.Name, $entry.FrenchName | Select-Object -Unique)) {
            if (-not $name.StartsWith($word, [System.StringComparison]::OrdinalIgnoreCase)) { continue }
            $text = if ($name -match "[\s']") { "'$($name.Replace("'", "''"))'" } else { $name }
            $tip = if ($entry.IsDomainAccount()) { "$name (<SID of the domain>$($entry.Sid))" } else { "$($entry.GetQualifiedName('')) ($($entry.Sid))" }
            [System.Management.Automation.CompletionResult]::new($text, $name, 'ParameterValue', $tip)
        }
    }
}
foreach ($parameter in 'ApplyTo', 'DenyTo') { Register-ArgumentCompleter -CommandName 'Approve-OADUC' -ParameterName $parameter -ScriptBlock $OADUCAccountCompleter }
Register-ArgumentCompleter -CommandName 'Set-OADUCPermission', 'Set-OADUCWmiFilterPermission' -ParameterName 'Account' -ScriptBlock $OADUCAccountCompleter

# The products whose ADMX files the module pins (Resources/AdmxProducts.json): Office, Firefox...
Register-ArgumentCompleter -CommandName 'Install-OADUCProductAdmx', 'Get-OADUCProductAdmx' -ParameterName 'Name' -ScriptBlock {
    param($CommandName, $ParameterName, $WordToComplete)
    $null = $CommandName, $ParameterName
    $word = "$WordToComplete".Trim("'", '"')
    foreach ($product in @(Read-OADUCAdmxProductFile)) {
        if (-not "$($product.Name)".StartsWith($word, [System.StringComparison]::OrdinalIgnoreCase)) { continue }
        [System.Management.Automation.CompletionResult]::new($product.Name, $product.Name, 'ParameterValue', "$($product.DisplayName) $($product.Version) ($($product.Publisher))")
    }
}

# At import: the version of OADUC, and the command that installs a newer one from the PowerShell
# Gallery (Write-OADUCImportBanner).
Write-OADUCImportBanner
