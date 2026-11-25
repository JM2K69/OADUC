function New-OADUCContact {
    <#
    .SYNOPSIS
        Creates a contact, as New Contact of Active Directory Users and Computers.
    .DESCRIPTION
        Makes a contact in a container: a person outside the domain, with no account (a supplier, a
        partner), its first and last names, display name and e-mail. Written to the domain
        controller the domain is read from, then to the audit log; an add-on may refuse it
        (BeforeChange).
    .PARAMETER Name
        The full name of the contact: the name of its object (CN) in the container.
    .PARAMETER Path
        The distinguished name of the container.
    .PARAMETER GivenName
        First name.
    .PARAMETER Surname
        Last name.
    .PARAMETER DisplayName
        Display name; the full name by default.
    .PARAMETER EmailAddress
        E-mail.
    .PARAMETER Description
        Description.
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
        New-OADUCContact -Path "OU=Users,OU=Paris,$($domain.Domain.DistinguishedName)" -Name 'Paul Lambert (supplier)' -GivenName Paul -Surname Lambert -EmailAddress paul.lambert@fabrikam.com
    .OUTPUTS
        OADUCContact
    .LINK
        https://jm2k69.github.io/OADUC/en/reference/commands/new-oaduccontact/
    #>
    [CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'Medium', DefaultParameterSetName = 'Domain')]
    [OutputType([OADUCContact])]
    param(
        [Parameter(Mandatory, Position = 0)]
        [string]$Name,

        [Parameter(Mandatory)]
        [string]$Path,

        [string]$GivenName,
        [string]$Surname,
        [string]$DisplayName,
        [string]$EmailAddress,
        [string]$Description,

        [Parameter(Mandatory, ParameterSetName = 'Directory')]
        [OADUCDirectory]$Directory,

        [Parameter(ParameterSetName = 'Domain')]
        [string]$Server,

        [Parameter(ParameterSetName = 'Domain')]
        [pscredential]$Credential,

        [Parameter(ParameterSetName = 'Domain')]
        [switch]$UseSsl
    )

    $Directory = Resolve-OADUCCommandDirectory -Directory $Directory -BoundParameters $PSBoundParameters
    Use-OADUCDomainConfiguration -Directory $Directory
    $contact = [OADUCContact]@{
        Name = $Name.Trim(); ObjectClass = 'contact'; GivenName = $GivenName; Surname = $Surname
        DisplayName = $(if ($DisplayName) { $DisplayName } else { $Name.Trim() }); Mail = $EmailAddress; Description = $Description
    }
    $target = 'CN={0},{1}' -f [OADUCDirectory]::EscapeRdnValue($contact.Name), $Path
    if (-not $PSCmdlet.ShouldProcess($target, 'Create the contact')) { return }
    try {
        $Directory.NewObject($Path, $contact, $null, $false)
    } catch {
        $PSCmdlet.WriteError([System.Management.Automation.ErrorRecord]::new([System.InvalidOperationException]::new($_.Exception.GetBaseException().Message, $_.Exception), 'OADUCNewContact', 'WriteError', $target))
    }
}
