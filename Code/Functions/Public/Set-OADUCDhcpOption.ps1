function Set-OADUCDhcpOption {
    <#
    .SYNOPSIS
        Sets an option a DHCP server gives its clients: of the server, of a scope, of a
        reservation.
    .DESCRIPTION
        The values are checked as the option wants them (addresses for Router or DNS Servers, a
        number for a number), the change asked to the add-ons of the domain, written to the server
        and to the audit log. The values given replace those the option had at this level. Windows:
        the option must be defined on the server (the standard options are). Kea: the options it
        names (OADUC knows their names), the configuration written (config-write). The lease
        duration is changed with Set-OADUCDhcpScope -LeaseDuration. ISC dhcpd: its options are those
        of dhcpd.conf, changed in the file.
    .PARAMETER DhcpServer
        An option of the server, for every scope (Get-OADUCDhcpServer).
    .PARAMETER Scope
        An option of a scope (Get-OADUCDhcpScope).
    .PARAMETER Reservation
        An option of a reservation (Get-OADUCDhcpReservation).
    .PARAMETER OptionId
        The code of the option: 3 (Router), 6 (DNS Servers), 15 (DNS Domain Name), 42 (NTP
        Servers)...
    .PARAMETER Value
        Its values: several addresses for the options that take a list.
    .PARAMETER PassThru
        Gives the option set.
    .EXAMPLE
        $scope | Set-OADUCDhcpOption -OptionId 6 -Value 10.0.0.10, 10.0.0.11
    .EXAMPLE
        Get-OADUCDhcpServer -ComputerName dhcp1.contoso.com | Set-OADUCDhcpOption -OptionId 15 -Value corp.contoso.com
    .OUTPUTS
        OADUCDhcpOption
    .LINK
        https://jm2k69.github.io/OADUC/en/reference/commands/set-oaducdhcpoption/
    .LINK
        Remove-OADUCDhcpOption
    #>
    [CmdletBinding(SupportsShouldProcess, DefaultParameterSetName = 'Server')]
    [OutputType([OADUCDhcpOption])]
    param(
        [Parameter(Mandatory, ValueFromPipeline, ParameterSetName = 'Server')]
        [OADUCDhcpServer]$DhcpServer,

        [Parameter(Mandatory, ValueFromPipeline, ParameterSetName = 'Scope')]
        [OADUCDhcpScope]$Scope,

        [Parameter(Mandatory, ValueFromPipeline, ParameterSetName = 'Reservation')]
        [OADUCDhcpReservation]$Reservation,

        [Parameter(Mandatory, Position = 0)]
        [ValidateRange(1, 254)]
        [int]$OptionId,

        [Parameter(Mandatory, Position = 1)]
        [string[]]$Value,

        [switch]$PassThru
    )

    process {
        try {
            if ($OptionId -eq 51) { throw 'The lease duration is a property of the scope: Set-OADUCDhcpScope -LeaseDuration.' }
            $definition = Get-OADUCDhcpOptionDefinition -Id $OptionId
            $known = @($script:OADUCDhcpOptionDefinition | Where-Object Id -EQ $OptionId).Count -gt 0
            $values = if ($known) { ConvertTo-OADUCDhcpOptionValue -Definition $definition -Value $Value } else { [string[]]@($Value | ForEach-Object { "$_".Trim() } | Where-Object { $_ }) }
            if (-not @($values).Count) { throw "The option $OptionId needs a value." }
            $option = [OADUCDhcpOption]::new()
            $option.OptionId = $OptionId
            $option.Name = $definition.Name
            $option.Type = $definition.Type
            $option.Value = [string[]]$values
            $found = $null
            switch ($PSCmdlet.ParameterSetName) {
                'Server' { $server = $DhcpServer; $option.Level = 'Server'; $target = $server.Name }
                'Scope' {
                    $server = Get-OADUCDhcpObjectServer -InputObject $Scope
                    $found = Resolve-OADUCDhcpScope -DhcpServer $server -ScopeId $Scope.ScopeId
                    $option.Level = 'Scope'; $option.ScopeId = $found.ScopeId; $target = "$($server.Name) $($found.ScopeId)"
                }
                'Reservation' {
                    $server = Get-OADUCDhcpObjectServer -InputObject $Reservation
                    $found = Resolve-OADUCDhcpScope -DhcpServer $server -ScopeId $Reservation.ScopeId
                    $option.Level = 'Reservation'; $option.ScopeId = $found.ScopeId; $option.ReservationAddress = $Reservation.IPAddress; $target = "$($server.Name) $($Reservation.IPAddress)"
                }
            }
            if (-not $PSCmdlet.ShouldProcess($target, "Set the option $OptionId ($($definition.Name)) to $($values -join ', ')")) { return }
            $server.SetOption($found, $option, $false)
            if ($PassThru) { @($server.ReadOptions($found, $option.ReservationAddress) | Where-Object OptionId -EQ $OptionId) }
        } catch {
            $PSCmdlet.WriteError([System.Management.Automation.ErrorRecord]::new([System.InvalidOperationException]::new($_.Exception.GetBaseException().Message, $_.Exception), 'OADUCSetDhcpOption', 'WriteError', $null))
        }
    }
}
