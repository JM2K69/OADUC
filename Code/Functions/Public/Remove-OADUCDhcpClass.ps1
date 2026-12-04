function Remove-OADUCDhcpClass {
    <#
    .SYNOPSIS
        Deletes a user or vendor class of a DHCP server of Windows.
    .DESCRIPTION
        As "Define User Classes > Remove" of the DHCP console of Windows. A class the conditions of
        a policy name is refused: change the policy first. The deletion is asked to the add-ons of
        the domain, made on the server and written to the audit log.
    .PARAMETER Class
        The class (Get-OADUCDhcpClass).
    .EXAMPLE
        $server | Get-OADUCDhcpClass -Name 'IP Phones' | Remove-OADUCDhcpClass
    .LINK
        https://jm2k69.github.io/OADUC/en/reference/commands/remove-oaducdhcpclass/
    .LINK
        Add-OADUCDhcpClass
    #>
    [CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'High')]
    param(
        [Parameter(Mandatory, Position = 0, ValueFromPipeline)]
        [OADUCDhcpClass]$Class
    )

    process {
        try {
            $server = Get-OADUCDhcpObjectServer -InputObject $Class
            $old = @($server.ReadClasses() | Where-Object Name -EQ $Class.Name)[0]
            if (-not $old) { throw "$($server.Name) has no class $($Class.Name)." }
            if (-not $PSCmdlet.ShouldProcess("$($server.Name) $($old.Name)", "Delete the $($old.Type.ToLowerInvariant()) class")) { return }
            $null = $server.SetClass($old, $null)
        } catch {
            $PSCmdlet.WriteError([System.Management.Automation.ErrorRecord]::new([System.InvalidOperationException]::new($_.Exception.GetBaseException().Message, $_.Exception), 'OADUCRemoveDhcpClass', 'WriteError', $Class))
        }
    }
}
