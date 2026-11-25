function Get-OADUCDefaultPasswordPolicy {
    <#
    .SYNOPSIS
        The password policy of the domain: what applies to the accounts no PSO applies to.
    .DESCRIPTION
        The password and lockout settings of the domain object (minPwdLength, pwdHistoryLength,
        pwdProperties, minPwdAge, maxPwdAge, lockoutThreshold, lockoutDuration,
        lockOutObservationWindow), which the Default Domain Policy GPO sets. A fine-grained password
        policy (Get-OADUCFineGrainedPasswordPolicy) replaces them for the users it applies to.

        A MaxPasswordAge of zero means that the passwords never expire, a LockoutDuration of zero
        that a locked out account stays locked until an administrator unlocks it.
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
        Get-OADUCDefaultPasswordPolicy
    .OUTPUTS
        OADUC.DefaultPasswordPolicy
    .LINK
        https://jm2k69.github.io/OADUC/en/reference/commands/get-oaducdefaultpasswordpolicy/
    .LINK
        Get-OADUCFineGrainedPasswordPolicy
    .LINK
        Get-OADUCResultantPasswordPolicy
    #>
    [CmdletBinding(DefaultParameterSetName = 'Domain')]
    [OutputType('OADUC.DefaultPasswordPolicy')]
    param(
        [Parameter(Mandatory, ParameterSetName = 'Directory')]
        [OADUCDirectory]$Directory,

        [Parameter(ParameterSetName = 'Domain')]
        [string]$Server,

        [Parameter(ParameterSetName = 'Domain')]
        [pscredential]$Credential,

        [Parameter(ParameterSetName = 'Domain')]
        [switch]$UseSsl
    )

    if (-not $Directory) {
        $read = @{}
        foreach ($name in 'Server', 'Credential', 'UseSsl') { if ($PSBoundParameters.ContainsKey($name)) { $read[$name] = $PSBoundParameters[$name] } }
        $Directory = Get-OADUCDirectory @read -ErrorAction Stop
    }
    $store = Get-OADUCPasswordPolicyStore -Directory $Directory
    ConvertTo-OADUCPasswordPolicyOutput -Policy $store.DomainPolicy -Store $store
}
