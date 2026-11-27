function Remove-OADUCDnsZone {
    <#
    .SYNOPSIS
        Deletes a DNS zone integrated in Active Directory with its records, as the DNS Manager does.
    .DESCRIPTION
        The dnsZone object of the zone is deleted over LDAP with its nodes (a tree delete), for
        Windows and Samba AD domains alike. The zone of the domain and _msdcs of the forest are
        what the domain needs to work: they are deleted only with -Force.

        The DNS servers of the domain controllers stop serving the zone once they read the
        directory again. The deletion is asked first to the add-ons, then written to the audit log
        (RemoveDnsZone). -WhatIf says what would be deleted; -Confirm is asked by default.
    .PARAMETER Zone
        The zone: its name, or a zone of Get-OADUCDnsZone, piped.
    .PARAMETER Force
        The zone of the domain or _msdcs of the forest deleted all the same.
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
        Remove-OADUCDnsZone -Zone apps.corp.contoso.com -Confirm:$false
    .LINK
        https://jm2k69.github.io/OADUC/en/reference/commands/remove-oaducdnszone/
    .LINK
        New-OADUCDnsZone
    #>
    [CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'High', DefaultParameterSetName = 'Domain')]
    param(
        [Parameter(Mandatory, Position = 0, ValueFromPipeline)]
        [object]$Zone,

        [switch]$Force,

        [Parameter(Mandatory, ParameterSetName = 'Directory')]
        [OADUCDirectory]$Directory,

        [Parameter(ParameterSetName = 'Domain')]
        [string]$Server,

        [Parameter(ParameterSetName = 'Domain')]
        [pscredential]$Credential,

        [Parameter(ParameterSetName = 'Domain')]
        [switch]$UseSsl
    )

    begin {
        $Directory = Resolve-OADUCCommandDirectory -Directory $Directory -BoundParameters $PSBoundParameters
        $changed = $false
    }
    process {
        try {
            $found = Resolve-OADUCDnsZone -Directory $Directory -Zone $Zone
            if ((Test-OADUCDnsCriticalZone -Directory $Directory -Zone $found) -and -not $Force) { throw "The zone $($found.Name) is what the domain needs to work: it is deleted only with -Force." }
            if ($PSCmdlet.ShouldProcess($found.Name, 'Delete the DNS zone with its records')) {
                $Directory.RemoveDnsZone($found)
                $changed = $true
            }
        } catch {
            $PSCmdlet.WriteError([System.Management.Automation.ErrorRecord]::new([System.InvalidOperationException]::new($_.Exception.GetBaseException().Message, $_.Exception), 'OADUCRemoveDnsZone', 'WriteError', $Zone))
        }
    }
    end {
        if ($changed -and (Test-OADUCWindowsDnsServer -Directory $Directory)) { Write-Warning (Get-OADUCText 'The DNS servers of Windows answer the change once they read the directory again, within 3 minutes by default.') }
    }
}
