<#
    The password of the local administrator of a computer, as LAPS keeps it in the directory:
    Windows LAPS (msLAPS-Password: a JSON object with the account, the time of the update and the
    password; msLAPS-EncryptedPassword: the same, encrypted with DPAPI-NG for the readers the
    policy names) or legacy Microsoft LAPS (ms-Mcs-AdmPwd: the password alone). The passwords are
    confidential attributes: only the accounts given the right read them, and a read goes to the
    audit log of OADUC.
#>

class OADUCLapsPassword {
    [string]$ComputerName
    [string]$DistinguishedName
    # WindowsLaps (clear), WindowsLapsEncrypted, LegacyLaps
    [string]$Source
    # The local account it is the password of; $null for legacy LAPS (the policy names it)
    [string]$Account
    # $null while an encrypted password is not decrypted
    [securestring]$Password
    # When the computer set it (Windows LAPS)
    [Nullable[datetime]]$PasswordUpdateTime
    # When it expires: the computer sets a new one at its next processing cycle once it is past
    [Nullable[datetime]]$ExpirationTime
    [bool]$IsEncrypted
    # The encrypted passwords kept before it (msLAPS-EncryptedPasswordHistory)
    [int]$HistoryCount
    # The value of msLAPS-EncryptedPassword, for its decryption
    hidden [byte[]]$EncryptedData

    [string] ToString() { return "$($this.ComputerName) ($($this.Source))" }
}
