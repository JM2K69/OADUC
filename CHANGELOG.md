# OADUC Release History

## Unreleased

### Added

* The foundation of OADUC, copied from HGPM and renamed: the platform, the LDAP access (Windows and Samba domain controllers, from Windows and Linux, Kerberos or LDAPS), SYSVOL, the configuration of the domain (`SYSVOL\<domain>\OADUC\Configuration.psd1`, `Get-OADUCConfiguration`), the technical log and the log of the system (`Register-OADUCEventSource`), the languages of the interface, the add-ons (`Register-OADUCAddOn`, `Get-OADUCAddOnConfiguration`, `Save-OADUCAddOnConfiguration`, `Get-OADUCInterfaceLanguage`) and the updates from the PowerShell Gallery (`Test-OADUCUpdate`)
* The directory of a domain in PowerShell classes (`OADUCDirectory`, `OADUCLdapDirectory`, `OADUCContainer`): `Get-OADUCDirectory` reads the domain, its organizational units, containers and builtin domain as Active Directory Users and Computers shows them, with the rights of the account; `Import-OADUCDirectory` reads one from a JSON file (`Samples/Directory.sample.json`)
