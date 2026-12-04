function Get-OADUCDhcpPolicy {
    <#
    .SYNOPSIS
        Gets the policies of a DHCP server or of a scope.
    .DESCRIPTION
        As the Policies of the DHCP console of Windows show them: the clients the conditions of a
        policy choose (their vendor or user class, MAC address, client identifier, name, relay
        agent) get its options, and in a scope the addresses of its ranges. By their processing
        order. Kea: its client classes, as policies; ISC dhcpd: its classes of dhcpd.conf, read only.
    .PARAMETER DhcpServer
        The policies of the server, for every scope (Get-OADUCDhcpServer).
    .PARAMETER Scope
        The policies of a scope (Get-OADUCDhcpScope).
    .PARAMETER Name
        Only the policies of these names (wildcards accepted).
    .EXAMPLE
        Get-OADUCDhcpServer -ComputerName dhcp1.contoso.com | Get-OADUCDhcpPolicy
    .EXAMPLE
        $scope | Get-OADUCDhcpPolicy -Name Phones | Get-OADUCDhcpOption
    .OUTPUTS
        OADUCDhcpPolicy
    .LINK
        https://jm2k69.github.io/OADUC/en/reference/commands/get-oaducdhcppolicy/
    .LINK
        New-OADUCDhcpPolicy
    #>
    [CmdletBinding(DefaultParameterSetName = 'Server')]
    [OutputType([OADUCDhcpPolicy])]
    param(
        [Parameter(Mandatory, Position = 0, ValueFromPipeline, ParameterSetName = 'Server')]
        [OADUCDhcpServer]$DhcpServer,

        [Parameter(Mandatory, Position = 0, ValueFromPipeline, ParameterSetName = 'Scope')]
        [OADUCDhcpScope]$Scope,

        [string[]]$Name
    )

    process {
        try {
            $policies = if ($PSCmdlet.ParameterSetName -eq 'Server') { $DhcpServer.ReadPolicies($null) } else { (Get-OADUCDhcpObjectServer -InputObject $Scope).ReadPolicies($Scope) }
            foreach ($policy in @($policies)) {
                if ($Name -and -not @($Name | Where-Object { $policy.Name -like $_ }).Count) { continue }
                $policy
            }
        } catch {
            $PSCmdlet.WriteError([System.Management.Automation.ErrorRecord]::new([System.InvalidOperationException]::new($_.Exception.GetBaseException().Message, $_.Exception), 'OADUCGetDhcpPolicy', 'ReadError', $null))
        }
    }
}
