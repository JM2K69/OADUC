function Get-OADUCDelegation {
    <#
    .SYNOPSIS
        The tasks the control of containers is delegated for, and to whom.
    .DESCRIPTION
        Read from the entries set on each container (not those it inherits): for each account they
        are set for, each task of Get-OADUCDelegationTask whose entries are all there (State
        Granted), or some of them (State Partial, Missing: how many are not). A delegation made with
        the Delegation of Control Wizard of Active Directory Users and Computers is found as well as
        one made by Grant-OADUCDelegation.
    .PARAMETER Identity
        The containers: an organizational unit, a container or the domain, by its distinguished
        name or name; the objects of Get-OADUCObject, piped.
    .PARAMETER Principal
        Only the delegations to these accounts: their name as the delegations give it (wildcards),
        their account name or their SID.
    .PARAMETER Directory
        The domain (Get-OADUCDirectory, Import-OADUCDirectory), already read.
    .PARAMETER Server
        Domain controller to read the domain from: its DNS name. By default, the domain of the
        computer.
    .PARAMETER Credential
        Account to read the domain with, instead of the current identity (Kerberos).
    .PARAMETER UseSsl
        LDAPS (port 636): the certificate of the server must be trusted by the system.
    .EXAMPLE
        Get-OADUCDelegation -Identity 'OU=Users,OU=Paris,OU=Sites,DC=corp,DC=contoso,DC=com'
    .OUTPUTS
        OADUCDelegation
    .LINK
        https://jm2k69.github.io/OADUC/en/reference/commands/get-oaducdelegation/
    .LINK
        Grant-OADUCDelegation
    #>
    [CmdletBinding(DefaultParameterSetName = 'Domain')]
    [OutputType([OADUCDelegation])]
    param(
        [Parameter(Mandatory, Position = 0, ValueFromPipeline, ValueFromPipelineByPropertyName)]
        [Alias('DistinguishedName')]
        [string]$Identity,

        [string[]]$Principal,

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
        Use-OADUCDomainConfiguration -Directory $Directory
    }
    process {
        try {
            $item = $Directory.FindObject($Identity)
            foreach ($delegation in Find-OADUCDelegation -Directory $Directory -DistinguishedName $item.DistinguishedName) {
                if ($Principal) {
                    $account = ($delegation.Principal -split '\\')[-1]
                    if (-not @($Principal | Where-Object { $delegation.Principal -like $_ -or $account -like $_ -or $delegation.Sid -eq $_ }).Count) { continue }
                }
                $delegation
            }
        } catch {
            $PSCmdlet.WriteError([System.Management.Automation.ErrorRecord]::new([System.InvalidOperationException]::new($_.Exception.GetBaseException().Message, $_.Exception), 'OADUCGetDelegation', 'ReadError', $Identity))
        }
    }
}
