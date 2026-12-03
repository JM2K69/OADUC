function Set-OADUCDhcpScope {
    <#
    .SYNOPSIS
        Changes a scope of a DHCP server: its name, description, state, range, exclusions or lease
        duration.
    .DESCRIPTION
        Only what is given changes. The scope changed is checked first, asked to the add-ons of the
        domain, written to the server and to the audit log (what changed). Its network and mask do
        not change: a new scope is created instead. Kea: the subnet keeps its id, its pools are
        written again from the range and the exclusions; a scope of Kea is always active.
    .PARAMETER Scope
        The scope (Get-OADUCDhcpScope).
    .PARAMETER Name
        Its new name.
    .PARAMETER Description
        Its new description.
    .PARAMETER State
        Active, or Inactive: it gives no address (Windows).
    .PARAMETER StartRange
        The first address it gives.
    .PARAMETER EndRange
        The last address it gives.
    .PARAMETER Exclusion
        The addresses of its range it does not give, all of them ("192.168.250.150-192.168.250.159",
        or one address); an empty list removes them.
    .PARAMETER LeaseDuration
        How long a client keeps its address.
    .PARAMETER PassThru
        Gives the scope changed.
    .EXAMPLE
        Get-OADUCDhcpServer -ComputerName dhcp1.contoso.com | Get-OADUCDhcpScope 192.168.250.0 | Set-OADUCDhcpScope -LeaseDuration 1.00:00:00 -Exclusion 192.168.250.150-192.168.250.159, 192.168.250.199
    .EXAMPLE
        $scope | Set-OADUCDhcpScope -State Inactive -WhatIf
    .OUTPUTS
        OADUCDhcpScope
    .LINK
        https://jm2k69.github.io/OADUC/en/reference/commands/set-oaducdhcpscope/
    .LINK
        Get-OADUCDhcpScope
    #>
    [CmdletBinding(SupportsShouldProcess)]
    [OutputType([OADUCDhcpScope])]
    param(
        [Parameter(Mandatory, Position = 0, ValueFromPipeline)]
        [OADUCDhcpScope]$Scope,

        [string]$Name,

        [AllowEmptyString()]
        [string]$Description,

        [ValidateSet('Active', 'Inactive')]
        [string]$State,

        [string]$StartRange,

        [string]$EndRange,

        [AllowEmptyCollection()]
        [AllowEmptyString()]
        [string[]]$Exclusion,

        [timespan]$LeaseDuration,

        [switch]$PassThru
    )

    process {
        try {
            $server = Get-OADUCDhcpObjectServer -InputObject $Scope
            $old = Resolve-OADUCDhcpScope -DhcpServer $server -ScopeId $Scope.ScopeId
            $new = Copy-OADUCDhcpItem -Item $old
            foreach ($key in 'Name', 'Description', 'State', 'StartRange', 'EndRange', 'LeaseDuration') {
                if ($PSBoundParameters.ContainsKey($key)) { $new.$key = $PSBoundParameters[$key] }
            }
            if ($PSBoundParameters.ContainsKey('Exclusion')) { $new.Exclusions = ConvertTo-OADUCDhcpRangeList -Value $Exclusion }
            $problem = Test-OADUCDhcpScope -Scope $new
            if ($problem) { throw $problem }
            $changed = [OADUCDhcpServer]::ScopeChange($old, $new)
            if (-not $changed.Count) {
                Write-Verbose "The scope $($old.ScopeId) of $($server.Name) is as asked already."
                if ($PassThru) { $old }
                return
            }
            if (-not $PSCmdlet.ShouldProcess("$($server.Name) $($old.ScopeId)", "Change the scope: $(@($changed.Keys) -join ', ')")) { return }
            $written = $server.SetScope($old, $new)
            if ($PassThru) { $written }
        } catch {
            $PSCmdlet.WriteError([System.Management.Automation.ErrorRecord]::new([System.InvalidOperationException]::new($_.Exception.GetBaseException().Message, $_.Exception), 'OADUCSetDhcpScope', 'WriteError', $Scope))
        }
    }
}
