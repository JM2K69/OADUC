function Remove-OADUCDhcpScope {
    <#
    .SYNOPSIS
        Deletes a scope of a DHCP server, with its reservations, leases and options.
    .DESCRIPTION
        The deletion is asked to the add-ons of the domain, then made on the server and written to
        the audit log. Windows deletes the scope even when clients hold leases in it (they keep
        their address until it ends, then ask another server). Kea: the subnet is taken out of its
        configuration, written (config-write).
    .PARAMETER Scope
        The scope (Get-OADUCDhcpScope).
    .EXAMPLE
        Get-OADUCDhcpServer -ComputerName dhcp1.contoso.com | Get-OADUCDhcpScope 192.168.250.0 | Remove-OADUCDhcpScope -WhatIf
    .LINK
        https://jm2k69.github.io/OADUC/en/reference/commands/remove-oaducdhcpscope/
    .LINK
        New-OADUCDhcpScope
    #>
    [CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'High')]
    param(
        [Parameter(Mandatory, Position = 0, ValueFromPipeline)]
        [OADUCDhcpScope]$Scope
    )

    process {
        try {
            $server = Get-OADUCDhcpObjectServer -InputObject $Scope
            $found = Resolve-OADUCDhcpScope -DhcpServer $server -ScopeId $Scope.ScopeId
            if (-not $PSCmdlet.ShouldProcess("$($server.Name) $($found.ScopeId) $($found.Name)".TrimEnd(), 'Delete the scope with its reservations and leases')) { return }
            $server.RemoveScope($found)
        } catch {
            $PSCmdlet.WriteError([System.Management.Automation.ErrorRecord]::new([System.InvalidOperationException]::new($_.Exception.GetBaseException().Message, $_.Exception), 'OADUCRemoveDhcpScope', 'WriteError', $Scope))
        }
    }
}
