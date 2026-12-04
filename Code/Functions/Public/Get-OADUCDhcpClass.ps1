function Get-OADUCDhcpClass {
    <#
    .SYNOPSIS
        Gets the user and vendor classes of a DHCP server of Windows.
    .DESCRIPTION
        As "Define User Classes" and "Define Vendor Classes" of the DHCP console of Windows: a
        class names what a client sends as its user class (option 77) or its vendor class (option
        60); the conditions of the policies and the options of a vendor class name them. Its data
        as text when it is text, and in hexadecimal. Kea and ISC dhcpd have none: their policies
        test what the clients send.
    .PARAMETER DhcpServer
        The server (Get-OADUCDhcpServer).
    .PARAMETER Name
        Only the classes of these names (wildcards accepted).
    .PARAMETER Type
        Only the User or the Vendor classes.
    .EXAMPLE
        Get-OADUCDhcpServer -ComputerName dhcp1.contoso.com | Get-OADUCDhcpClass -Type Vendor
    .OUTPUTS
        OADUCDhcpClass
    .LINK
        https://jm2k69.github.io/OADUC/en/reference/commands/get-oaducdhcpclass/
    .LINK
        Add-OADUCDhcpClass
    #>
    [CmdletBinding()]
    [OutputType([OADUCDhcpClass])]
    param(
        [Parameter(Mandatory, Position = 0, ValueFromPipeline)]
        [OADUCDhcpServer]$DhcpServer,

        [string[]]$Name,

        [ValidateSet('User', 'Vendor')]
        [string]$Type
    )

    process {
        try {
            foreach ($class in @($DhcpServer.ReadClasses())) {
                if ($Type -and $class.Type -ne $Type) { continue }
                if ($Name -and -not @($Name | Where-Object { $class.Name -like $_ }).Count) { continue }
                $class
            }
        } catch {
            $PSCmdlet.WriteError([System.Management.Automation.ErrorRecord]::new([System.InvalidOperationException]::new($_.Exception.GetBaseException().Message, $_.Exception), 'OADUCGetDhcpClass', 'ReadError', $DhcpServer))
        }
    }
}
