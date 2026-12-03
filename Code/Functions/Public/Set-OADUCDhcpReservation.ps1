function Set-OADUCDhcpReservation {
    <#
    .SYNOPSIS
        Changes a reservation of a scope: its address, MAC address, name, description or type.
    .DESCRIPTION
        Only what is given changes. The reservation changed is checked, asked to the add-ons of the
        domain, written to the server and to the audit log (with what it was). Windows: a new
        address, MAC address or type deletes the reservation and adds it again, a new name or
        description changes its client. ISC dhcpd: its host is deleted and created again over
        OMAPI.
    .PARAMETER Reservation
        The reservation (Get-OADUCDhcpReservation).
    .PARAMETER IPAddress
        Its new address.
    .PARAMETER ClientId
        Its new MAC address.
    .PARAMETER Name
        Its new name.
    .PARAMETER Description
        Its new description.
    .PARAMETER Type
        The clients it answers: Dhcp, Bootp or Both (Windows).
    .PARAMETER PassThru
        Gives the reservation changed.
    .EXAMPLE
        $scope | Get-OADUCDhcpReservation 192.168.250.110 | Set-OADUCDhcpReservation -ClientId 00-15-5d-00-fa-11
    .OUTPUTS
        OADUCDhcpReservation
    .LINK
        https://jm2k69.github.io/OADUC/en/reference/commands/set-oaducdhcpreservation/
    .LINK
        Get-OADUCDhcpReservation
    #>
    [CmdletBinding(SupportsShouldProcess)]
    [OutputType([OADUCDhcpReservation])]
    param(
        [Parameter(Mandatory, Position = 0, ValueFromPipeline)]
        [OADUCDhcpReservation]$Reservation,

        [string]$IPAddress,

        [string]$ClientId,

        [string]$Name,

        [AllowEmptyString()]
        [string]$Description,

        [ValidateSet('Dhcp', 'Bootp', 'Both')]
        [string]$Type,

        [switch]$PassThru
    )

    process {
        try {
            $server = Get-OADUCDhcpObjectServer -InputObject $Reservation
            $scope = Resolve-OADUCDhcpScope -DhcpServer $server -ScopeId $Reservation.ScopeId
            $all = @($server.ReadReservations($scope))
            $old = @($all | Where-Object IPAddress -EQ $Reservation.IPAddress) | Select-Object -First 1
            if (-not $old) { throw "The scope $($scope.ScopeId) of $($server.Name) has no reservation $($Reservation.IPAddress) (any more)." }
            $new = Copy-OADUCDhcpItem -Item $old
            foreach ($key in 'IPAddress', 'Name', 'Description', 'Type') { if ($PSBoundParameters.ContainsKey($key)) { $new.$key = "$($PSBoundParameters[$key])".Trim() } }
            if ($PSBoundParameters.ContainsKey('ClientId')) { $new.ClientId = if (ConvertTo-OADUCDhcpClientId -ClientId $ClientId) { ConvertTo-OADUCDhcpClientId -ClientId $ClientId } else { $ClientId } }
            $problem = Test-OADUCDhcpReservation -Scope $scope -Reservation $new
            if ($problem) { throw $problem }
            foreach ($each in $all) {
                if ($each.IPAddress -eq $old.IPAddress) { continue }
                if ($each.IPAddress -eq $new.IPAddress) { throw "$($new.IPAddress) is reserved already ($($each.ClientId) $($each.Name))." }
                if ($each.ClientId -eq $new.ClientId) { throw "The client $($new.ClientId) has a reservation already: $($each.IPAddress)." }
            }
            $changed = @(foreach ($key in 'IPAddress', 'ClientId', 'Name', 'Description', 'Type') { if ("$($old.$key)" -cne "$($new.$key)") { $key } })
            if (-not $changed.Count) {
                if ($PassThru) { $old }
                return
            }
            if (-not $PSCmdlet.ShouldProcess("$($server.Name) $($old.IPAddress)", "Change the reservation: $($changed -join ', ')")) { return }
            $written = $server.SetReservation($scope, $old, $new)
            if ($PassThru) { $written }
        } catch {
            $PSCmdlet.WriteError([System.Management.Automation.ErrorRecord]::new([System.InvalidOperationException]::new($_.Exception.GetBaseException().Message, $_.Exception), 'OADUCSetDhcpReservation', 'WriteError', $Reservation))
        }
    }
}
