function Add-OADUCDhcpReservation {
    <#
    .SYNOPSIS
        Adds a reservation to a scope: an address kept for a client, by its MAC address; or makes a
        lease a reservation.
    .DESCRIPTION
        The reservation is checked (its address in the network of the scope, the MAC address), asked
        to the add-ons of the domain, added on the server and written to the audit log. From a lease
        (-Lease), its address and client are kept for it ("Add to Reservation" of the DHCP console
        of Windows). Windows: the reservation and the name of its client. Kea: a reservation of its
        subnet, the configuration written (config-write). ISC dhcpd: a host created over OMAPI,
        kept by dhcpd in dhcpd.leases.
    .PARAMETER Scope
        The scope (Get-OADUCDhcpScope).
    .PARAMETER IPAddress
        The address kept.
    .PARAMETER ClientId
        The MAC address of the client: 00-15-5d-00-fa-10, 00:15:5d:00:fa:10 or 00155d00fa10.
    .PARAMETER Lease
        A lease (Get-OADUCDhcpLease) made a reservation: its address and client.
    .PARAMETER Name
        The name of the reservation (of the client); the host name of the lease by default. ISC
        dhcpd: the name of its host, a word.
    .PARAMETER Description
        Its description.
    .PARAMETER Type
        The clients it answers: Dhcp (by default), Bootp or Both (Windows).
    .EXAMPLE
        $scope | Add-OADUCDhcpReservation -IPAddress 192.168.250.110 -ClientId 00-15-5d-00-fa-10 -Name printer-2nd-floor
    .EXAMPLE
        $scope | Get-OADUCDhcpLease | Where-Object HostName -EQ pc-042 | Add-OADUCDhcpReservation
    .OUTPUTS
        OADUCDhcpReservation
    .LINK
        https://jm2k69.github.io/OADUC/en/reference/commands/add-oaducdhcpreservation/
    .LINK
        Set-OADUCDhcpReservation
    .LINK
        Remove-OADUCDhcpReservation
    #>
    [CmdletBinding(SupportsShouldProcess, DefaultParameterSetName = 'Address')]
    [OutputType([OADUCDhcpReservation])]
    param(
        [Parameter(Mandatory, Position = 0, ValueFromPipeline, ParameterSetName = 'Address')]
        [OADUCDhcpScope]$Scope,

        [Parameter(Mandatory, ParameterSetName = 'Address')]
        [string]$IPAddress,

        [Parameter(Mandatory, ParameterSetName = 'Address')]
        [string]$ClientId,

        [Parameter(Mandatory, ValueFromPipeline, ParameterSetName = 'Lease')]
        [OADUCDhcpLease]$Lease,

        [string]$Name,

        [string]$Description,

        [ValidateSet('Dhcp', 'Bootp', 'Both')]
        [string]$Type = 'Dhcp'
    )

    process {
        try {
            if ($Lease) {
                $server = Get-OADUCDhcpObjectServer -InputObject $Lease
                if ($Lease.State -eq 'Reserved') { throw "$($Lease.IPAddress) is a reservation already." }
                $found = Resolve-OADUCDhcpScope -DhcpServer $server -ScopeId $Lease.ScopeId
                $address = $Lease.IPAddress
                $client = $Lease.ClientId
                if (-not $PSBoundParameters.ContainsKey('Name')) { $Name = ("$($Lease.HostName)" -split '\.')[0] }
            } else {
                $server = Get-OADUCDhcpObjectServer -InputObject $Scope
                $found = Resolve-OADUCDhcpScope -DhcpServer $server -ScopeId $Scope.ScopeId
                $address = $IPAddress.Trim()
                $client = $ClientId
            }
            $reservation = [OADUCDhcpReservation]::new()
            $reservation.IPAddress = $address
            $reservation.ClientId = if (ConvertTo-OADUCDhcpClientId -ClientId $client) { ConvertTo-OADUCDhcpClientId -ClientId $client } else { $client }
            $reservation.Name = $Name
            $reservation.Description = $Description
            $reservation.Type = $Type
            $problem = Test-OADUCDhcpReservation -Scope $found -Reservation $reservation
            if ($problem) { throw $problem }
            foreach ($each in $server.ReadReservations($found)) {
                if ($each.IPAddress -eq $reservation.IPAddress) { throw "$($reservation.IPAddress) is reserved already ($($each.ClientId) $($each.Name))." }
                if ($each.ClientId -eq $reservation.ClientId) { throw "The client $($reservation.ClientId) has a reservation already: $($each.IPAddress)." }
            }
            if (-not $PSCmdlet.ShouldProcess("$($server.Name) $($reservation.IPAddress)", "Reserve the address for $($reservation.ClientId) $($reservation.Name)".TrimEnd())) { return }
            $server.SetReservation($found, $null, $reservation)
        } catch {
            $PSCmdlet.WriteError([System.Management.Automation.ErrorRecord]::new([System.InvalidOperationException]::new($_.Exception.GetBaseException().Message, $_.Exception), 'OADUCAddDhcpReservation', 'WriteError', $(if ($Lease) { $Lease } else { $Scope })))
        }
    }
}
