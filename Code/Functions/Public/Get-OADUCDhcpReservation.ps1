function Get-OADUCDhcpReservation {
    <#
    .SYNOPSIS
        The reservations of a scope: the addresses a DHCP server keeps for a client, by its MAC
        address.
    .DESCRIPTION
        The reservations read from the server, by their address: the MAC address of the client, the
        name and the description, the clients answered (Windows: DHCP, BOOTP or both). Kea: the
        reservations of its subnet (hw-address). ISC dhcpd: the hosts with a fixed address in the
        network of the scope, those of dhcpd.conf and those OMAPI added (dhcpd.leases).
    .PARAMETER Scope
        The scope (Get-OADUCDhcpScope).
    .PARAMETER IPAddress
        Only these reservations, by their address; an error for each one the scope does not have.
    .EXAMPLE
        Get-OADUCDhcpServer -ComputerName dhcp1.contoso.com | Get-OADUCDhcpScope | Get-OADUCDhcpReservation
    .EXAMPLE
        $scope | Get-OADUCDhcpReservation 192.168.250.110
    .OUTPUTS
        OADUCDhcpReservation
    .LINK
        https://jm2k69.github.io/OADUC/en/reference/commands/get-oaducdhcpreservation/
    .LINK
        Add-OADUCDhcpReservation
    #>
    [CmdletBinding()]
    [OutputType([OADUCDhcpReservation])]
    param(
        [Parameter(Mandatory, ValueFromPipeline)]
        [OADUCDhcpScope]$Scope,

        [Parameter(Position = 0)]
        [string[]]$IPAddress
    )

    process {
        try {
            $server = Get-OADUCDhcpObjectServer -InputObject $Scope
            $found = [System.Collections.Generic.HashSet[string]]::new()
            foreach ($reservation in $server.ReadReservations($Scope)) {
                if ($IPAddress -and $reservation.IPAddress -notin $IPAddress) { continue }
                $null = $found.Add($reservation.IPAddress)
                $reservation
            }
            foreach ($each in @($IPAddress)) {
                if (-not $each -or $found.Contains($each)) { continue }
                $PSCmdlet.WriteError([System.Management.Automation.ErrorRecord]::new([System.Management.Automation.ItemNotFoundException]::new("The scope $($Scope.ScopeId) of $($server.Name) has no reservation $each."), 'OADUCGetDhcpReservationNotFound', 'ObjectNotFound', $each))
            }
        } catch {
            $PSCmdlet.WriteError([System.Management.Automation.ErrorRecord]::new([System.InvalidOperationException]::new($_.Exception.GetBaseException().Message, $_.Exception), 'OADUCGetDhcpReservation', 'ReadError', $Scope))
        }
    }
}
