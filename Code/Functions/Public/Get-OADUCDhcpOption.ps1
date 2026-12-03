function Get-OADUCDhcpOption {
    <#
    .SYNOPSIS
        The options a DHCP server gives its clients: of the server (every scope), of a scope, of a
        reservation.
    .DESCRIPTION
        The options set at one level, by their code: their name as the DHCP console of Windows gives
        it (Router, DNS Servers, DNS Domain Name...), their type and values. A client gets those of
        its reservation, then of its scope, then of the server. The lease duration is a property of
        the scope (Get-OADUCDhcpScope), not an option here. Kea: the option-data of the global
        configuration, of a subnet, of a reservation. ISC dhcpd: the option statements of
        dhcpd.conf.
    .PARAMETER DhcpServer
        The options of the server (Get-OADUCDhcpServer).
    .PARAMETER Scope
        The options of a scope (Get-OADUCDhcpScope).
    .PARAMETER Reservation
        The options of a reservation (Get-OADUCDhcpReservation).
    .PARAMETER OptionId
        Only these options, by their code: 3 (Router), 6 (DNS Servers), 15 (DNS Domain Name).
    .EXAMPLE
        Get-OADUCDhcpServer -ComputerName dhcp1.contoso.com | Get-OADUCDhcpOption
    .EXAMPLE
        $scope | Get-OADUCDhcpOption -OptionId 3, 6
    .OUTPUTS
        OADUCDhcpOption
    .LINK
        https://jm2k69.github.io/OADUC/en/reference/commands/get-oaducdhcpoption/
    .LINK
        Set-OADUCDhcpOption
    #>
    [CmdletBinding(DefaultParameterSetName = 'Server')]
    [OutputType([OADUCDhcpOption])]
    param(
        [Parameter(Mandatory, Position = 0, ValueFromPipeline, ParameterSetName = 'Server')]
        [OADUCDhcpServer]$DhcpServer,

        [Parameter(Mandatory, Position = 0, ValueFromPipeline, ParameterSetName = 'Scope')]
        [OADUCDhcpScope]$Scope,

        [Parameter(Mandatory, Position = 0, ValueFromPipeline, ParameterSetName = 'Reservation')]
        [OADUCDhcpReservation]$Reservation,

        [int[]]$OptionId
    )

    process {
        try {
            $options = switch ($PSCmdlet.ParameterSetName) {
                'Server' { $DhcpServer.ReadOptions($null, '') }
                'Scope' { (Get-OADUCDhcpObjectServer -InputObject $Scope).ReadOptions($Scope, '') }
                'Reservation' {
                    $server = Get-OADUCDhcpObjectServer -InputObject $Reservation
                    $server.ReadOptions((Resolve-OADUCDhcpScope -DhcpServer $server -ScopeId $Reservation.ScopeId), $Reservation.IPAddress)
                }
            }
            foreach ($option in @($options)) {
                if ($OptionId -and $option.OptionId -notin $OptionId) { continue }
                $option
            }
        } catch {
            $PSCmdlet.WriteError([System.Management.Automation.ErrorRecord]::new([System.InvalidOperationException]::new($_.Exception.GetBaseException().Message, $_.Exception), 'OADUCGetDhcpOption', 'ReadError', $null))
        }
    }
}
