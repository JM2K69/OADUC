function Get-OADUCDhcpLease {
    <#
    .SYNOPSIS
        The leases of a scope: the addresses a DHCP server gave, to which client, until when.
    .DESCRIPTION
        The leases read from the server, by their address: the MAC address and the host name of
        the client, the state (Active, Expired, Declined: a client found the address in use), when
        it ends; and the reservations no client holds yet (Reserved), as the DHCP console of Windows
        lists them. Kea: with its hook lease_cmds. ISC dhcpd: dhcpd.leases, the last record of an
        address.
    .PARAMETER Scope
        The scope (Get-OADUCDhcpScope).
    .PARAMETER State
        Only the leases in these states: Active, Expired, Declined, Reserved.
    .EXAMPLE
        Get-OADUCDhcpServer -ComputerName dhcp1.contoso.com | Get-OADUCDhcpScope | Get-OADUCDhcpLease -State Active
    .OUTPUTS
        OADUCDhcpLease
    .LINK
        https://jm2k69.github.io/OADUC/en/reference/commands/get-oaducdhcplease/
    .LINK
        Remove-OADUCDhcpLease
    .LINK
        Add-OADUCDhcpReservation
    #>
    [CmdletBinding()]
    [OutputType([OADUCDhcpLease])]
    param(
        [Parameter(Mandatory, Position = 0, ValueFromPipeline)]
        [OADUCDhcpScope]$Scope,

        [ValidateSet('Active', 'Expired', 'Declined', 'Reserved')]
        [string[]]$State
    )

    process {
        try {
            $server = Get-OADUCDhcpObjectServer -InputObject $Scope
            foreach ($lease in $server.ReadLeases($Scope)) {
                if ($State -and $lease.State -notin $State) { continue }
                $lease
            }
        } catch {
            $PSCmdlet.WriteError([System.Management.Automation.ErrorRecord]::new([System.InvalidOperationException]::new($_.Exception.GetBaseException().Message, $_.Exception), 'OADUCGetDhcpLease', 'ReadError', $Scope))
        }
    }
}
