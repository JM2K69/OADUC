function New-OADUCDnsZone {
    <#
    .SYNOPSIS
        Creates a DNS zone integrated in Active Directory, as the New Zone Wizard of the DNS Manager.
    .DESCRIPTION
        A primary zone integrated in Active Directory, written over LDAP for Windows and Samba AD
        domains alike: the dnsZone object in its partition (DomainDnsZones: every DNS server of the
        domain, by default; ForestDnsZones: of the forest; Legacy: every domain controller of the
        domain), its properties (its dynamic updates, secure only by default; the aging of its
        records off), and the node @ of its start of authority (SOA: the domain controller as its
        primary server, hostmaster.<zone> as its mailbox, the serial 1) and its name server (NS).
        A reverse zone is created by its network: -NetworkId 10.0.2.0/24 gives 2.0.10.in-addr.arpa.

        The DNS servers of the domain controllers serve the zone once they read the directory
        again. The creation is asked first to the add-ons, then written to the audit log
        (NewDnsZone). -WhatIf says what would be created.
    .PARAMETER Name
        The name of the zone: contoso.com, 2.0.10.in-addr.arpa.
    .PARAMETER NetworkId
        A reverse zone by its network: 10.0.2.0/24 (8, 16 or 24 bits), fd00:10::/64 (a multiple of 4).
    .PARAMETER Partition
        Where it is replicated: Domain (by default), Forest, Legacy.
    .PARAMETER DynamicUpdate
        Secure (by default: the computers of the domain only), NonsecureAndSecure, None.
    .PARAMETER PrimaryServer
        The primary server of its SOA and its name server: the domain controller read by default.
    .PARAMETER PassThru
        Gives the zone created.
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
        New-OADUCDnsZone -Name apps.corp.contoso.com
    .EXAMPLE
        New-OADUCDnsZone -NetworkId 10.0.2.0/24 -PassThru
    .OUTPUTS
        OADUCDnsZone
    .LINK
        https://jm2k69.github.io/OADUC/en/reference/commands/new-oaducdnszone/
    .LINK
        Set-OADUCDnsZone
    .LINK
        Remove-OADUCDnsZone
    #>
    [CmdletBinding(SupportsShouldProcess, DefaultParameterSetName = 'Domain')]
    [OutputType([OADUCDnsZone])]
    param(
        [Parameter(Position = 0)]
        [string]$Name,

        [string]$NetworkId,

        [ValidateSet('Domain', 'Forest', 'Legacy')]
        [string]$Partition = 'Domain',

        [ValidateSet('None', 'NonsecureAndSecure', 'Secure')]
        [string]$DynamicUpdate = 'Secure',

        [string]$PrimaryServer,

        [switch]$PassThru,

        [Parameter(Mandatory, ParameterSetName = 'Directory')]
        [OADUCDirectory]$Directory,

        [Parameter(ParameterSetName = 'Domain')]
        [string]$Server,

        [Parameter(ParameterSetName = 'Domain')]
        [pscredential]$Credential,

        [Parameter(ParameterSetName = 'Domain')]
        [switch]$UseSsl
    )

    if ([bool]$Name -eq [bool]$NetworkId) { throw 'Give the name of the zone (-Name), or the network of a reverse zone (-NetworkId).' }
    $zoneName = if ($NetworkId) { Get-OADUCDnsReverseZoneName -NetworkId $NetworkId } else { $Name.Trim().TrimEnd('.') }
    foreach ($label in $zoneName -split '\.') { if (-not $label -or $label.Length -gt 63 -or $label -match '[\s,;"<>\\]') { throw "'$zoneName' is not a name of a zone." } }
    $Directory = Resolve-OADUCCommandDirectory -Directory $Directory -BoundParameters $PSBoundParameters
    $primary = if ($PrimaryServer) { $PrimaryServer } else { Get-OADUCDnsPrimaryServer -Directory $Directory }
    $zone = [OADUCDnsZone]@{ Name = $zoneName; Partition = $Partition; Kind = Get-OADUCDnsZoneKind -Name $zoneName; DynamicUpdate = $DynamicUpdate }
    if (-not $PSCmdlet.ShouldProcess($zoneName, "Create the DNS zone, replicated to $(Get-OADUCDnsPartitionText -Partition $Partition)")) { return }
    try { $created = $Directory.NewDnsZone($zone, $primary) }
    catch { $PSCmdlet.ThrowTerminatingError([System.Management.Automation.ErrorRecord]::new([System.InvalidOperationException]::new($_.Exception.GetBaseException().Message, $_.Exception), 'OADUCNewDnsZone', 'WriteError', $zone)) }
    if ($PassThru) { $created }
    if (Test-OADUCWindowsDnsServer -Directory $Directory) { Write-Warning (Get-OADUCText 'The DNS servers of Windows answer the change once they read the directory again, within 3 minutes by default.') }
}
