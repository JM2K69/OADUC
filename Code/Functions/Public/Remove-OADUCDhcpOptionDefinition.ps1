function Remove-OADUCDhcpOptionDefinition {
    <#
    .SYNOPSIS
        Deletes the definition of an option its administrator made, and its values.
    .DESCRIPTION
        As "Set Predefined Options > Delete" of the DHCP console of Windows: the values given to the
        option go with it, at every level. A standard option is not deleted. The deletion is asked
        to the add-ons of the domain, made on the server and written to the audit log.
    .PARAMETER Definition
        The definition (Get-OADUCDhcpOptionDefinition -Custom).
    .EXAMPLE
        $server | Get-OADUCDhcpOptionDefinition -OptionId 252 | Remove-OADUCDhcpOptionDefinition
    .LINK
        https://jm2k69.github.io/OADUC/en/reference/commands/remove-oaducdhcpoptiondefinition/
    .LINK
        Add-OADUCDhcpOptionDefinition
    #>
    [CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'High')]
    param(
        [Parameter(Mandatory, Position = 0, ValueFromPipeline)]
        [OADUCDhcpOptionDefinition]$Definition
    )

    process {
        try {
            $server = Get-OADUCDhcpObjectServer -InputObject $Definition
            $old = $server.FindOptionDefinition($Definition.OptionId, $Definition.VendorClass)
            if (-not $old) { throw "$($server.Name) does not define the option $($Definition.OptionId)." }
            if (-not $PSCmdlet.ShouldProcess("$($server.Name) $($old.OptionId)", "Delete the definition of the option $($old.OptionId) ($($old.Name)) and its values")) { return }
            $null = $server.SetOptionDefinition($old, $null)
        } catch {
            $PSCmdlet.WriteError([System.Management.Automation.ErrorRecord]::new([System.InvalidOperationException]::new($_.Exception.GetBaseException().Message, $_.Exception), 'OADUCRemoveDhcpOptionDefinition', 'WriteError', $Definition))
        }
    }
}
