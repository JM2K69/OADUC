function Remove-OADUCDnsRecord {
    <#
    .SYNOPSIS
        Deletes records of a DNS zone integrated in Active Directory, as the DNS Manager does.
    .DESCRIPTION
        Each record (of Get-OADUCDnsRecord, piped) is removed from its node over LDAP; the node of
        its last record is tombstoned, as the DNS server does (dNSTombstoned: the deletion
        replicates, the server removes the node later). The serial of the zone is incremented.
        -RemovePtr removes too the pointer (PTR) of a host (A, AAAA) that gives this host in the
        reverse zone of its address.

        The DNS server of Windows answers the change once it reads the directory again (every 3
        minutes by default): a warning says so. Each deletion is asked first to the add-ons, then
        written to the audit log (RemoveDnsRecord). -WhatIf says what would be deleted; -Confirm
        asks for each record.
    .PARAMETER Record
        The records, of Get-OADUCDnsRecord, piped.
    .PARAMETER RemovePtr
        A, AAAA: their pointer (PTR) removed too.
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
        Get-OADUCDnsRecord -Zone corp.contoso.com -Name www | Remove-OADUCDnsRecord -RemovePtr
    .LINK
        https://jm2k69.github.io/OADUC/en/reference/commands/remove-oaducdnsrecord/
    .LINK
        Get-OADUCDnsRecord
    .LINK
        Add-OADUCDnsRecord
    #>
    [CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'Medium', DefaultParameterSetName = 'Domain')]
    param(
        [Parameter(Mandatory, Position = 0, ValueFromPipeline)]
        [OADUCDnsRecord]$Record,

        [switch]$RemovePtr,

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
            if ($Record.Type -eq 'SOA') { throw "The start of authority (SOA) of $($Record.Zone) is not deleted: it is the zone itself." }
            $found = Resolve-OADUCDnsZone -Directory $Directory -Zone $Record.Zone
            if (-not $PSCmdlet.ShouldProcess($Record.HostName, "Delete the record $($Record.Type) $($Record.Data)")) { return }
            $Directory.RemoveDnsRecord($found, $Record)
            $changed = $true
            if ($RemovePtr -and $Record.Type -in 'A', 'AAAA') { $null = Remove-OADUCDnsPointerRecord -Directory $Directory -Record $Record }
        } catch {
            $PSCmdlet.WriteError([System.Management.Automation.ErrorRecord]::new([System.InvalidOperationException]::new($_.Exception.GetBaseException().Message, $_.Exception), 'OADUCRemoveDnsRecord', 'WriteError', $Record))
        }
    }
    end {
        if ($changed -and (Test-OADUCWindowsDnsServer -Directory $Directory)) { Write-Warning (Get-OADUCText 'The DNS servers of Windows answer the change once they read the directory again, within 3 minutes by default.') }
    }
}
