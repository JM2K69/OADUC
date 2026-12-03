function Remove-OADUCDhcpOption {
    <#
    .SYNOPSIS
        Deletes an option of a DHCP server, of a scope or of a reservation: the clients get it from
        the level above.
    .DESCRIPTION
        The deletion is asked to the add-ons of the domain, then made on the server and written to
        the audit log. ISC dhcpd: its options are those of dhcpd.conf, changed in the file.
    .PARAMETER Option
        The option (Get-OADUCDhcpOption).
    .EXAMPLE
        $scope | Get-OADUCDhcpOption -OptionId 15 | Remove-OADUCDhcpOption
    .LINK
        https://jm2k69.github.io/OADUC/en/reference/commands/remove-oaducdhcpoption/
    .LINK
        Set-OADUCDhcpOption
    #>
    [CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'Medium')]
    param(
        [Parameter(Mandatory, Position = 0, ValueFromPipeline)]
        [OADUCDhcpOption]$Option
    )

    process {
        try {
            $server = Get-OADUCDhcpObjectServer -InputObject $Option
            $scope = if ($Option.Level -ne 'Server') { Resolve-OADUCDhcpScope -DhcpServer $server -ScopeId $Option.ScopeId }
            $where = switch ($Option.Level) { 'Server' { $server.Name } 'Scope' { "$($server.Name) $($Option.ScopeId)" } default { "$($server.Name) $($Option.ReservationAddress)" } }
            if (-not $PSCmdlet.ShouldProcess($where, "Delete the option $($Option.OptionId) ($($Option.Name))")) { return }
            $server.SetOption($scope, $Option, $true)
        } catch {
            $PSCmdlet.WriteError([System.Management.Automation.ErrorRecord]::new([System.InvalidOperationException]::new($_.Exception.GetBaseException().Message, $_.Exception), 'OADUCRemoveDhcpOption', 'WriteError', $Option))
        }
    }
}
