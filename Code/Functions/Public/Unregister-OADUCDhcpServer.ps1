function Unregister-OADUCDhcpServer {
    <#
    .SYNOPSIS
        Takes a Kea or ISC dhcpd server out of the DHCP servers of a domain.
    .DESCRIPTION
        The server is removed from the configuration of the domain (Dhcp.Servers of
        SYSVOL\<domain>\OADUC\Configuration.psd1), which only the administrators of the domain can
        write. The server itself is not changed.
    .PARAMETER Name
        The name of the server, as Register-OADUCDhcpServer wrote it.
    .PARAMETER Directory
        The domain (Get-OADUCDirectory, Import-OADUCDirectory), already read.
    .PARAMETER Server
        Domain controller to read the domain from and write to: its DNS name. By default, the
        domain of the computer.
    .PARAMETER Credential
        Account to read the domain with, instead of the current identity (Kerberos).
    .PARAMETER UseSsl
        LDAPS (port 636): the certificate of the server must be trusted by the system.
    .EXAMPLE
        Unregister-OADUCDhcpServer -Name 'Kea lab'
    .LINK
        https://jm2k69.github.io/OADUC/en/reference/commands/unregister-oaducdhcpserver/
    .LINK
        Register-OADUCDhcpServer
    #>
    [CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'Medium', DefaultParameterSetName = 'Domain')]
    param(
        [Parameter(Mandatory, Position = 0)]
        [string]$Name,

        [Parameter(Mandatory, ParameterSetName = 'Directory')]
        [OADUCDirectory]$Directory,

        [Parameter(ParameterSetName = 'Domain')]
        [string]$Server,

        [Parameter(ParameterSetName = 'Domain')]
        [pscredential]$Credential,

        [Parameter(ParameterSetName = 'Domain')]
        [switch]$UseSsl
    )

    try {
        $Directory = Resolve-OADUCCommandDirectory -Directory $Directory -BoundParameters $PSBoundParameters
        Use-OADUCDomainConfiguration -Directory $Directory
        $all = @((Get-OADUCConfigurationData).Dhcp.Servers | Where-Object { $null -ne $_ })
        $kept = @($all | Where-Object { -not ($_ -is [System.Collections.IDictionary] -and "$($_['Name'])".Trim() -eq $Name.Trim()) })
        if ($kept.Count -eq $all.Count) { throw "No DHCP server '$Name' in the configuration of the domain$(if ($all.Count) { ": $(@($all | ForEach-Object { $_['Name'] }) -join ', ')" } else { ' (Dhcp.Servers is empty)' })." }
        if (-not $PSCmdlet.ShouldProcess($Directory.GetConfigurationPath(), "Unregister the DHCP server $Name")) { return }
        Save-OADUCDhcpServerEntry -Directory $Directory -Entry $kept
    } catch {
        $PSCmdlet.ThrowTerminatingError([System.Management.Automation.ErrorRecord]::new([System.InvalidOperationException]::new($_.Exception.GetBaseException().Message, $_.Exception), 'OADUCUnregisterDhcpServer', 'WriteError', $Name))
    }
}
