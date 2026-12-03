function Remove-OADUCDhcpReservation {
    <#
    .SYNOPSIS
        Deletes a reservation of a scope: its address is given to any client again.
    .DESCRIPTION
        The deletion is asked to the add-ons of the domain, then made on the server and written to
        the audit log. The client keeps its lease until it ends. ISC dhcpd: its host is deleted over
        OMAPI, a host of dhcpd.conf too until dhcpd starts again (the file is not written).
    .PARAMETER Reservation
        The reservation (Get-OADUCDhcpReservation).
    .EXAMPLE
        $scope | Get-OADUCDhcpReservation 192.168.250.110 | Remove-OADUCDhcpReservation
    .LINK
        https://jm2k69.github.io/OADUC/en/reference/commands/remove-oaducdhcpreservation/
    .LINK
        Add-OADUCDhcpReservation
    #>
    [CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'Medium')]
    param(
        [Parameter(Mandatory, Position = 0, ValueFromPipeline)]
        [OADUCDhcpReservation]$Reservation
    )

    process {
        try {
            $server = Get-OADUCDhcpObjectServer -InputObject $Reservation
            $scope = Resolve-OADUCDhcpScope -DhcpServer $server -ScopeId $Reservation.ScopeId
            $old = @($server.ReadReservations($scope) | Where-Object IPAddress -EQ $Reservation.IPAddress) | Select-Object -First 1
            if (-not $old) { throw "The scope $($scope.ScopeId) of $($server.Name) has no reservation $($Reservation.IPAddress) (any more)." }
            if (-not $PSCmdlet.ShouldProcess("$($server.Name) $($old.IPAddress) $($old.Name)".TrimEnd(), 'Delete the reservation')) { return }
            $null = $server.SetReservation($scope, $old, $null)
        } catch {
            $PSCmdlet.WriteError([System.Management.Automation.ErrorRecord]::new([System.InvalidOperationException]::new($_.Exception.GetBaseException().Message, $_.Exception), 'OADUCRemoveDhcpReservation', 'WriteError', $Reservation))
        }
    }
}
