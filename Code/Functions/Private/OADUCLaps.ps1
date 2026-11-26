<#
    LAPS: the password of the local administrator of a computer, read from the directory, and when
    it expires. Windows LAPS keeps it in msLAPS-Password (a JSON object: "n" the account, "t" the
    time of the update as a hexadecimal FILETIME, "p" the password) or encrypted in
    msLAPS-EncryptedPassword (DPAPI-NG), its expiration in msLAPS-PasswordExpirationTime; legacy
    Microsoft LAPS in ms-Mcs-AdmPwd and ms-Mcs-AdmPwdExpirationTime. The passwords are confidential
    attributes: an account without the right reads nothing, as if the computer had none. The
    expirations are not: they are read with the computers (Get-OADUCObject).

    A read that gives a password goes to the audit log (ReadLapsPassword), and a new expiration
    (SetLapsPasswordExpiration); never the password.
#>

# The LAPS attributes of a computer: the expirations are read with the objects, the passwords apart.
$script:OADUCLapsExpirationAttribute = @{ Windows = 'msLAPS-PasswordExpirationTime'; Legacy = 'ms-Mcs-AdmPwdExpirationTime' }
$script:OADUCLapsPasswordAttribute = @(
    'name', 'msLAPS-Password', 'msLAPS-EncryptedPassword', 'msLAPS-EncryptedPasswordHistory', 'msLAPS-EncryptedDSRMPassword',
    'msLAPS-EncryptedDSRMPasswordHistory', 'msLAPS-PasswordExpirationTime', 'ms-Mcs-AdmPwd', 'ms-Mcs-AdmPwdExpirationTime'
)
# The attributes that hold a LAPS password: never given with the other attributes of an object (its
# properties), even to an account that may read them, so that each read goes through
# ReadLapsPassword and the audit log.
$script:OADUCLapsSecretAttribute = @(
    'msLAPS-Password', 'msLAPS-EncryptedPassword', 'msLAPS-EncryptedPasswordHistory', 'msLAPS-EncryptedDSRMPassword',
    'msLAPS-EncryptedDSRMPasswordHistory', 'ms-Mcs-AdmPwd'
)

# A text as a secure string, read only.
function ConvertTo-OADUCLapsSecureString {
    [CmdletBinding()]
    [OutputType([securestring])]
    param([Parameter(Mandatory)] [AllowEmptyString()] [string]$Text)

    $secure = [securestring]::new()
    foreach ($character in $Text.ToCharArray()) { $secure.AppendChar($character) }
    $secure.MakeReadOnly()
    , $secure
}

# The LAPS kind and expiration of a computer from its expiration attributes (FILETIME texts):
# Windows LAPS first, else legacy LAPS; none without either.
function Set-OADUCComputerLapsExpiration {
    [CmdletBinding()]
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '', Justification = 'The properties of an object in memory.')]
    param(
        [Parameter(Mandatory)] [OADUCComputer]$Computer,
        [AllowNull()] [AllowEmptyString()] [string]$Windows,
        [AllowNull()] [AllowEmptyString()] [string]$Legacy
    )

    $Computer.LapsKind = if ($Windows) { 'Windows' } elseif ($Legacy) { 'Legacy' } else { '' }
    $Computer.LapsExpirationTime = if ($Windows) { ConvertFrom-OADUCFileTime $Windows } elseif ($Legacy) { ConvertFrom-OADUCFileTime $Legacy } else { $null }
}

# The clear password of Windows LAPS (msLAPS-Password): its account, the time of its update, the
# password. An error for a text that is not one.
function ConvertFrom-OADUCLapsPasswordJson {
    [CmdletBinding()]
    [OutputType([hashtable])]
    param([Parameter(Mandatory)] [string]$Text)

    try { $data = $Text | ConvertFrom-Json -AsHashtable -ErrorAction Stop } catch { $data = $null }
    if ($data -isnot [hashtable] -or -not $data.ContainsKey('p')) { throw 'The Windows LAPS password is not the JSON object a LAPS client writes ("n", "t", "p").' }
    $updated = $null
    $ticks = [long]0
    if ($data.t -and [long]::TryParse("$($data.t)", [System.Globalization.NumberStyles]::HexNumber, [cultureinfo]::InvariantCulture, [ref]$ticks) -and $ticks -gt 0) {
        $updated = [datetime]::FromFileTimeUtc($ticks)
    }
    @{ Account = "$($data.n)"; Updated = $updated; Password = "$($data.p)" }
}

# The LAPS the schema of a domain has: Windows (msLAPS-PasswordExpirationTime), Legacy
# (ms-Mcs-AdmPwdExpirationTime).
function Read-OADUCLdapLapsSchema {
    [CmdletBinding()]
    [OutputType([string])]
    param([Parameter(Mandatory)] [OADUCLdapDirectory]$Directory)

    $connection = New-OADUCDirectoryConnection -Directory $Directory
    try {
        $root = Invoke-OADUCLdapSearch -Connection $connection -SearchBase '' -Scope Base -Attribute 'schemaNamingContext'
        $schema = Get-OADUCLdapValue $root 'schemaNamingContext'
        $found = @(Invoke-OADUCLdapSearch -Connection $connection -SearchBase $schema -Scope OneLevel `
                -Filter '(|(lDAPDisplayName=msLAPS-PasswordExpirationTime)(lDAPDisplayName=ms-Mcs-AdmPwdExpirationTime))' -Attribute 'lDAPDisplayName')
    } catch {
        Write-OADUCLogEntry -Level Error -Source 'LDAP' -Message "The LAPS of the schema of $($Directory.DomainName) cannot be read from $($Directory.Server)." -ErrorRecord $_
        throw
    } finally {
        $connection.Dispose()
    }
    $names = @($found | ForEach-Object { Get-OADUCLdapValue $_ 'lDAPDisplayName' })
    if ($names -contains 'msLAPS-PasswordExpirationTime') { 'Windows' }
    if ($names -contains 'ms-Mcs-AdmPwdExpirationTime') { 'Legacy' }
}

# Why no LAPS password of a computer is read: the schema of the domain has no LAPS, or the computer
# has none, or the account may not read it.
function Get-OADUCLapsMissingMessage {
    [CmdletBinding()]
    [OutputType([string])]
    param(
        [Parameter(Mandatory)] [OADUCDirectory]$Directory,
        [Parameter(Mandatory)] [OADUCComputer]$Computer
    )

    $schema = @()
    try { $schema = @($Directory.GetLapsSchema()) } catch { Write-Verbose "The LAPS of the schema are not read: $($_.Exception.GetBaseException().Message)" }
    if (-not $schema.Count) { return "No LAPS password of $($Computer.Name): the schema of $($Directory.DomainName) has no LAPS (Windows LAPS: Update-LapsADSchema)." }
    "No LAPS password of $($Computer.Name) is read: the computer has none, or the account $(if ($Directory.Account) { $Directory.Account } else { 'of the console' }) may not read it (a confidential attribute)."
}

# The LAPS password of a computer as the domain controller gives it: Windows LAPS encrypted (the
# password of a computer, or of the Directory Services Restore Mode of a domain controller),
# decrypted when the account may; else clear; else legacy LAPS; an error when none is read. A
# password read goes to the audit log.
function Read-OADUCLdapLapsPassword {
    [CmdletBinding()]
    [OutputType([OADUCLapsPassword])]
    param(
        [Parameter(Mandatory)] [OADUCLdapDirectory]$Directory,
        [Parameter(Mandatory)] [OADUCComputer]$Computer
    )

    $connection = New-OADUCDirectoryConnection -Directory $Directory
    try {
        $entry = @(Invoke-OADUCLdapBinarySearch -Connection $connection -SearchBase $Computer.DistinguishedName -Scope Base -Attribute $script:OADUCLapsPasswordAttribute) | Select-Object -First 1
    } catch {
        Write-OADUCLogEntry -Level Error -Source 'LDAP' -Message "The LAPS password of $($Computer.DistinguishedName) cannot be read from $($Directory.Server)." -ErrorRecord $_
        throw
    } finally {
        $connection.Dispose()
    }
    if (-not $entry) { throw "$($Computer.Name) is not in the directory." }
    $text = { param($Name) Get-OADUCLdapBinaryText -Entry $entry -Name $Name }
    $values = { param($Name) , @($entry.Values[$Name] | Where-Object { $_ } | ForEach-Object { , [byte[]]$_ }) }
    $laps = [OADUCLapsPassword]::new()
    $laps.ComputerName = $Computer.Name
    $laps.DistinguishedName = $Computer.DistinguishedName
    $encrypted = & $values 'msLAPS-EncryptedPassword'
    $history = & $values 'msLAPS-EncryptedPasswordHistory'
    $dsrm = & $values 'msLAPS-EncryptedDSRMPassword'
    if (-not $encrypted.Count -and $dsrm.Count) {
        $encrypted = $dsrm
        $history = & $values 'msLAPS-EncryptedDSRMPasswordHistory'
        $laps.IsDsrm = $true
    }
    $clear = & $text 'msLAPS-Password'
    $legacy = & $text 'ms-Mcs-AdmPwd'
    if ($encrypted.Count -or $clear) {
        $laps.ExpirationTime = ConvertFrom-OADUCFileTime (& $text 'msLAPS-PasswordExpirationTime')
        $laps.HistoryCount = $history.Count
        $laps.EncryptedHistory = $history
    }
    if ($encrypted.Count) {
        $laps.Source = 'WindowsLapsEncrypted'
        $laps.IsEncrypted = $true
        $laps.EncryptedData = [byte[]]$encrypted[0]
        try {
            $data = Unprotect-OADUCLapsPassword -Directory $Directory -Bytes ([byte[]]$encrypted[0])
        } catch {
            $laps.DecryptionError = $_.Exception.GetBaseException().Message
            try { $laps.PasswordUpdateTime = (ConvertFrom-OADUCLapsEncryptedBlob -Bytes ([byte[]]$encrypted[0])).Updated } catch { Write-Verbose "No time in the encrypted password: $($_.Exception.Message)" }
            Write-OADUCLogEntry -Level Warning -Source 'LAPS' -Message "The LAPS password of $($Computer.DistinguishedName) is not decrypted." -ErrorRecord $_
            return $laps
        }
        $laps.Account = $data.Account
        $laps.PasswordUpdateTime = $data.Updated
        $laps.Password = ConvertTo-OADUCLapsSecureString -Text $data.Password
    } elseif ($clear) {
        $data = ConvertFrom-OADUCLapsPasswordJson -Text $clear
        $laps.Source = 'WindowsLaps'
        $laps.Account = $data.Account
        $laps.PasswordUpdateTime = $data.Updated
        $laps.Password = ConvertTo-OADUCLapsSecureString -Text $data.Password
    } elseif ($legacy) {
        $laps.Source = 'LegacyLaps'
        $laps.ExpirationTime = ConvertFrom-OADUCFileTime (& $text 'ms-Mcs-AdmPwdExpirationTime')
        $laps.Password = ConvertTo-OADUCLapsSecureString -Text $legacy
    } else {
        throw (Get-OADUCLapsMissingMessage -Directory $Directory -Computer $Computer)
    }
    Write-OADUCAuditEntry -Directory $Directory -Action 'ReadLapsPassword' -Target $Computer.DistinguishedName -ObjectClass 'computer' -ObjectName $Computer.Name `
        -Details ([ordered]@{ Source = $laps.Source; Dsrm = $laps.IsDsrm; Account = $laps.Account; PasswordUpdateTime = $(if ($laps.PasswordUpdateTime) { $laps.PasswordUpdateTime.ToString('o') }) })
    $laps
}

# The passwords kept before the current encrypted Windows LAPS password of a computer, decrypted,
# newest first; the read goes to the audit log.
function Read-OADUCLdapLapsPasswordHistory {
    [CmdletBinding()]
    [OutputType([OADUCLapsPassword])]
    param(
        [Parameter(Mandatory)] [OADUCLdapDirectory]$Directory,
        [Parameter(Mandatory)] [OADUCLapsPassword]$Laps
    )

    $read = foreach ($value in @($Laps.EncryptedHistory)) {
        $old = [OADUCLapsPassword]::new()
        $old.ComputerName = $Laps.ComputerName
        $old.DistinguishedName = $Laps.DistinguishedName
        $old.Source = $Laps.Source
        $old.IsEncrypted = $true
        $old.IsDsrm = $Laps.IsDsrm
        $old.IsHistory = $true
        try {
            $data = Unprotect-OADUCLapsPassword -Directory $Directory -Bytes ([byte[]]$value)
            $old.Account = $data.Account
            $old.PasswordUpdateTime = $data.Updated
            $old.Password = ConvertTo-OADUCLapsSecureString -Text $data.Password
        } catch {
            $old.DecryptionError = $_.Exception.GetBaseException().Message
            try { $old.PasswordUpdateTime = (ConvertFrom-OADUCLapsEncryptedBlob -Bytes ([byte[]]$value)).Updated } catch { Write-Verbose "No time in the encrypted password: $($_.Exception.Message)" }
        }
        $old
    }
    $read = @($read | Sort-Object PasswordUpdateTime -Descending)
    $given = @($read | Where-Object Password).Count
    if ($given) {
        Write-OADUCAuditEntry -Directory $Directory -Action 'ReadLapsPassword' -Target $Laps.DistinguishedName -ObjectClass 'computer' -ObjectName $Laps.ComputerName `
            -Details ([ordered]@{ Source = $Laps.Source; Dsrm = $Laps.IsDsrm; History = $given })
    }
    $read
}

# The LAPS password of a computer of a directory in memory (its JSON description: laps); an
# encrypted one is decrypted when the description gives its password.
function Read-OADUCMemoryLapsPassword {
    [CmdletBinding()]
    [OutputType([OADUCLapsPassword])]
    param(
        [Parameter(Mandatory)] [OADUCDirectory]$Directory,
        [Parameter(Mandatory)] [OADUCComputer]$Computer
    )

    $data = $Computer.LapsData
    if (-not $data -or -not $Computer.LapsKind) { throw (Get-OADUCLapsMissingMessage -Directory $Directory -Computer $Computer) }
    $laps = [OADUCLapsPassword]::new()
    $laps.ComputerName = $Computer.Name
    $laps.DistinguishedName = $Computer.DistinguishedName
    $laps.ExpirationTime = $Computer.LapsExpirationTime
    if ($Computer.LapsKind -eq 'Legacy') {
        $laps.Source = 'LegacyLaps'
    } else {
        $laps.Source = if ($data.Encrypted) { 'WindowsLapsEncrypted' } else { 'WindowsLaps' }
        $laps.IsEncrypted = [bool]$data.Encrypted
        $laps.Account = $data.Account
        $laps.PasswordUpdateTime = $data.Updated
        $laps.HistoryCount = @($data.History).Count
        $laps.EncryptedHistory = @($data.History)
    }
    if ($data.Password) { $laps.Password = ConvertTo-OADUCLapsSecureString -Text "$($data.Password)" }
    else { $laps.DecryptionError = 'The description of the domain gives no password for it.' }
    $laps
}

# The passwords kept before the current LAPS password of a computer of a directory in memory, newest
# first.
function Read-OADUCMemoryLapsPasswordHistory {
    [CmdletBinding()]
    [OutputType([OADUCLapsPassword])]
    param(
        [Parameter(Mandatory)] [OADUCDirectory]$Directory,
        [Parameter(Mandatory)] [OADUCLapsPassword]$Laps
    )

    $read = foreach ($item in @($Laps.EncryptedHistory)) {
        $old = [OADUCLapsPassword]::new()
        $old.ComputerName = $Laps.ComputerName
        $old.DistinguishedName = $Laps.DistinguishedName
        $old.Source = $Laps.Source
        $old.IsEncrypted = $Laps.IsEncrypted
        $old.IsHistory = $true
        $old.Account = $Laps.Account
        $old.PasswordUpdateTime = $item.Updated
        $old.Password = ConvertTo-OADUCLapsSecureString -Text "$($item.Password)"
        $old
    }
    @($read | Sort-Object PasswordUpdateTime -Descending)
}

# A new expiration of the LAPS password of a computer, written to the domain controller: the
# attribute of the LAPS it has (Windows, Legacy), as the domain has it now; then to the audit log.
function Write-OADUCLdapLapsExpiration {
    [CmdletBinding()]
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '', Justification = 'Private: the commands that call it support -WhatIf.')]
    param(
        [Parameter(Mandatory)] [OADUCLdapDirectory]$Directory,
        [Parameter(Mandatory)] [OADUCComputer]$Computer,
        [Parameter(Mandatory)] [datetime]$When
    )

    $attribute = $script:OADUCLapsExpirationAttribute[$Computer.LapsKind]
    $value = $When.ToUniversalTime().ToFileTimeUtc().ToString([cultureinfo]::InvariantCulture)
    $connection = New-OADUCDirectoryConnection -Directory $Directory
    try {
        try {
            Invoke-OADUCLdapModify -Connection $connection -DistinguishedName $Computer.DistinguishedName -Replace ([ordered]@{ $attribute = $value })
        } catch {
            Write-OADUCLogEntry -Level Error -Source 'LDAP' -Message "The LAPS expiration of $($Computer.DistinguishedName) cannot be changed on $($Directory.Server)." -ErrorRecord $_
            throw (Get-OADUCLdapChangeErrorMessage -ErrorRecord $_ -Change "The LAPS expiration of $($Computer.Name)" -Directory $Directory)
        }
    } finally {
        $connection.Dispose()
    }
    Write-OADUCAuditEntry -Directory $Directory -Action 'SetLapsPasswordExpiration' -Target $Computer.DistinguishedName -ObjectClass 'computer' -ObjectName $Computer.Name `
        -Details ([ordered]@{ Kind = $Computer.LapsKind; Before = $(if ($Computer.LapsExpirationTime) { $Computer.LapsExpirationTime.ToString('o') }); After = $When.ToUniversalTime().ToString('o') })
}

# What the commands return of a LAPS password: the password as a secure string, or its text with
# -AsPlainText.
function ConvertTo-OADUCLapsPasswordOutput {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)] [OADUCLapsPassword]$Laps,
        [switch]$AsPlainText
    )

    $password = if ($Laps.Password -and $AsPlainText) { ConvertFrom-SecureString -SecureString $Laps.Password -AsPlainText } else { $Laps.Password }
    [pscustomobject][ordered]@{
        PSTypeName = 'OADUC.LapsPassword'
        ComputerName = $Laps.ComputerName
        Account = $Laps.Account
        Password = $password
        PasswordUpdateTime = $Laps.PasswordUpdateTime
        ExpirationTime = $Laps.ExpirationTime
        Source = $Laps.Source
        IsEncrypted = $Laps.IsEncrypted
        IsDsrm = $Laps.IsDsrm
        IsHistory = $Laps.IsHistory
        HistoryCount = $Laps.HistoryCount
        DistinguishedName = $Laps.DistinguishedName
    }
}
