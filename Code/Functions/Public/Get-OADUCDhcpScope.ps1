function Get-OADUCDhcpScope {
    <#
    .SYNOPSIS
        The scopes of a DHCP server: the IPv4 networks it gives addresses in.
    .DESCRIPTION
        The scopes read from the server, by their network: the network and its mask, the name and
        the description, the state (an inactive scope of Windows gives no address), the range of
        the addresses it gives and those it excludes, the lease duration. Kea: its subnets (the id
        of each one, SubnetId), the gaps between their pools as exclusions. ISC dhcpd: the subnets
        of dhcpd.conf and their ranges.
    .PARAMETER DhcpServer
        The DHCP server (Get-OADUCDhcpServer).
    .PARAMETER ScopeId
        Only these scopes, by their network (192.168.250.0); an error for each one the server does
        not have.
    .EXAMPLE
        Get-OADUCDhcpServer -ComputerName dhcp1.contoso.com | Get-OADUCDhcpScope
    .EXAMPLE
        Get-OADUCDhcpServer -ComputerName dhcp1.contoso.com | Get-OADUCDhcpScope 192.168.250.0
    .EXAMPLE
        Get-OADUCDhcpServer | Get-OADUCDhcpScope | Format-Table Server, ScopeId, Name, StartRange, EndRange, State
    .OUTPUTS
        OADUCDhcpScope
    .LINK
        https://jm2k69.github.io/OADUC/en/reference/commands/get-oaducdhcpscope/
    .LINK
        New-OADUCDhcpScope
    .LINK
        Set-OADUCDhcpScope
    #>
    [CmdletBinding()]
    [OutputType([OADUCDhcpScope])]
    param(
        [Parameter(Mandatory, ValueFromPipeline)]
        [OADUCDhcpServer]$DhcpServer,

        [Parameter(Position = 0)]
        [string[]]$ScopeId
    )

    process {
        try {
            $found = [System.Collections.Generic.HashSet[string]]::new()
            foreach ($scope in $DhcpServer.GetScopes()) {
                if ($ScopeId -and $scope.ScopeId -notin $ScopeId) { continue }
                $null = $found.Add($scope.ScopeId)
                $scope
            }
            foreach ($each in @($ScopeId)) {
                if (-not $each -or $found.Contains($each)) { continue }
                $PSCmdlet.WriteError([System.Management.Automation.ErrorRecord]::new([System.Management.Automation.ItemNotFoundException]::new("The DHCP server $($DhcpServer.Name) has no scope $each."), 'OADUCGetDhcpScopeNotFound', 'ObjectNotFound', $each))
            }
        } catch {
            $PSCmdlet.WriteError([System.Management.Automation.ErrorRecord]::new([System.InvalidOperationException]::new($_.Exception.GetBaseException().Message, $_.Exception), 'OADUCGetDhcpScope', 'ReadError', $DhcpServer))
        }
    }
}
