<#
    The well-known accounts of Windows and of Active Directory ([MS-DTYP] 2.4.2.4): the SIDs every
    computer knows (Everyone, NT AUTHORITY, BUILTIN...), and the accounts every domain has by their
    RID (Domain Admins is <domain SID>-512). One table for the names shown and the names typed: the
    name of an English Windows, and the one of a French Windows (Administrateurs, Admins du domaine),
    so that a name of either is found whatever the language of the domain controller.
#>
class OADUCWellKnownSid {
    # S-1-5-32-544; an account of the domain by its RID, with a dash: -512
    [string]$Sid
    # What Windows writes before the name: NT AUTHORITY, BUILTIN, NT SERVICE...; empty for
    # Everyone or CREATOR OWNER; DOMAIN for an account of the domain (its NetBIOS name then)
    [string]$Authority
    [string]$Name
    [string]$FrenchName

    OADUCWellKnownSid([string]$Sid, [string]$Authority, [string]$Name, [string]$FrenchName) {
        $this.Sid = $Sid
        $this.Authority = $Authority
        $this.Name = $Name
        $this.FrenchName = $FrenchName
    }

    [bool] IsDomainAccount() { return $this.Sid.StartsWith('-') }

    # Its SID in a domain (an account of the domain needs the SID of the domain; $null without it).
    [string] GetSid([string]$DomainSid) {
        if (-not $this.IsDomainAccount()) { return $this.Sid }
        if (-not $DomainSid) { return $null }
        return $DomainSid + $this.Sid
    }

    # BUILTIN\Administrators, NT AUTHORITY\SYSTEM, Everyone, CONTOSO\Domain Admins (its domain when given).
    [string] GetQualifiedName([string]$Domain) {
        $Prefix = if ($this.IsDomainAccount()) { $Domain } else { $this.Authority }
        if ($Prefix) { return "$Prefix\$($this.Name)" }
        return $this.Name
    }

    static [OADUCWellKnownSid[]] $All = @(
        # Every computer.
        [OADUCWellKnownSid]::new('S-1-1-0', '', 'Everyone', 'Tout le monde')
        [OADUCWellKnownSid]::new('S-1-3-0', '', 'CREATOR OWNER', 'CREATEUR PROPRIETAIRE')
        [OADUCWellKnownSid]::new('S-1-3-1', '', 'CREATOR GROUP', 'GROUPE CREATEUR')
        [OADUCWellKnownSid]::new('S-1-5-2', 'NT AUTHORITY', 'NETWORK', 'RESEAU')
        [OADUCWellKnownSid]::new('S-1-5-3', 'NT AUTHORITY', 'BATCH', 'TACHE')
        [OADUCWellKnownSid]::new('S-1-5-4', 'NT AUTHORITY', 'INTERACTIVE', 'INTERACTIF')
        [OADUCWellKnownSid]::new('S-1-5-6', 'NT AUTHORITY', 'SERVICE', 'SERVICE')
        [OADUCWellKnownSid]::new('S-1-5-7', 'NT AUTHORITY', 'ANONYMOUS LOGON', 'ANONYMOUS LOGON')
        [OADUCWellKnownSid]::new('S-1-5-9', 'NT AUTHORITY', 'ENTERPRISE DOMAIN CONTROLLERS', "CONTROLEURS DE DOMAINE D'ENTREPRISE")
        [OADUCWellKnownSid]::new('S-1-5-10', 'NT AUTHORITY', 'SELF', 'SELF')
        [OADUCWellKnownSid]::new('S-1-5-11', 'NT AUTHORITY', 'Authenticated Users', "Utilisateurs authentifi`u{E9}s")
        [OADUCWellKnownSid]::new('S-1-5-13', 'NT AUTHORITY', 'TERMINAL SERVER USER', 'UTILISATEUR TERMINAL SERVER')
        [OADUCWellKnownSid]::new('S-1-5-14', 'NT AUTHORITY', 'REMOTE INTERACTIVE LOGON', 'OUVERTURE DE SESSION INTERACTIVE A DISTANCE')
        [OADUCWellKnownSid]::new('S-1-5-17', 'NT AUTHORITY', 'IUSR', 'IUSR')
        [OADUCWellKnownSid]::new('S-1-5-18', 'NT AUTHORITY', 'SYSTEM', "Syst`u{E8}me")
        [OADUCWellKnownSid]::new('S-1-5-19', 'NT AUTHORITY', 'LOCAL SERVICE', 'SERVICE LOCAL')
        [OADUCWellKnownSid]::new('S-1-5-20', 'NT AUTHORITY', 'NETWORK SERVICE', "SERVICE R`u{C9}SEAU")
        [OADUCWellKnownSid]::new('S-1-5-113', 'NT AUTHORITY', 'Local account', 'Compte local')
        [OADUCWellKnownSid]::new('S-1-5-114', 'NT AUTHORITY', 'Local account and member of Administrators group', 'Compte local et membre du groupe Administrateurs')
        [OADUCWellKnownSid]::new('S-1-5-32-544', 'BUILTIN', 'Administrators', 'Administrateurs')
        [OADUCWellKnownSid]::new('S-1-5-32-545', 'BUILTIN', 'Users', 'Utilisateurs')
        [OADUCWellKnownSid]::new('S-1-5-32-546', 'BUILTIN', 'Guests', "Invit`u{E9}s")
        [OADUCWellKnownSid]::new('S-1-5-32-547', 'BUILTIN', 'Power Users', 'Utilisateurs avec pouvoir')
        [OADUCWellKnownSid]::new('S-1-5-32-548', 'BUILTIN', 'Account Operators', "Op`u{E9}rateurs de compte")
        [OADUCWellKnownSid]::new('S-1-5-32-549', 'BUILTIN', 'Server Operators', "Op`u{E9}rateurs de serveur")
        [OADUCWellKnownSid]::new('S-1-5-32-550', 'BUILTIN', 'Print Operators', "Op`u{E9}rateurs d'impression")
        [OADUCWellKnownSid]::new('S-1-5-32-551', 'BUILTIN', 'Backup Operators', "Op`u{E9}rateurs de sauvegarde")
        [OADUCWellKnownSid]::new('S-1-5-32-552', 'BUILTIN', 'Replicator', 'Duplicateurs')
        [OADUCWellKnownSid]::new('S-1-5-32-554', 'BUILTIN', 'Pre-Windows 2000 Compatible Access', "Acc`u{E8}s compatible pr`u{E9}-Windows 2000")
        [OADUCWellKnownSid]::new('S-1-5-32-555', 'BUILTIN', 'Remote Desktop Users', "Utilisateurs du Bureau `u{E0} distance")
        [OADUCWellKnownSid]::new('S-1-5-32-556', 'BUILTIN', 'Network Configuration Operators', "Op`u{E9}rateurs de configuration r`u{E9}seau")
        [OADUCWellKnownSid]::new('S-1-5-32-557', 'BUILTIN', 'Incoming Forest Trust Builders', "G`u{E9}n`u{E9}rateurs d'approbations de for`u{EA}t entrante")
        [OADUCWellKnownSid]::new('S-1-5-32-558', 'BUILTIN', 'Performance Monitor Users', "Utilisateurs de l'Analyseur de performances")
        [OADUCWellKnownSid]::new('S-1-5-32-559', 'BUILTIN', 'Performance Log Users', 'Utilisateurs du journal de performances')
        [OADUCWellKnownSid]::new('S-1-5-32-560', 'BUILTIN', 'Windows Authorization Access Group', "Groupe d'acc`u{E8}s d'autorisation Windows")
        [OADUCWellKnownSid]::new('S-1-5-32-561', 'BUILTIN', 'Terminal Server License Servers', 'Serveurs de licences des services Terminal Server')
        [OADUCWellKnownSid]::new('S-1-5-32-562', 'BUILTIN', 'Distributed COM Users', "Utilisateurs du mod`u{E8}le COM distribu`u{E9}")
        [OADUCWellKnownSid]::new('S-1-5-32-568', 'BUILTIN', 'IIS_IUSRS', 'IIS_IUSRS')
        [OADUCWellKnownSid]::new('S-1-5-32-569', 'BUILTIN', 'Cryptographic Operators', "Op`u{E9}rateurs de chiffrement")
        [OADUCWellKnownSid]::new('S-1-5-32-573', 'BUILTIN', 'Event Log Readers', "Lecteurs des journaux d'`u{E9}v`u{E9}nements")
        [OADUCWellKnownSid]::new('S-1-5-32-574', 'BUILTIN', 'Certificate Service DCOM Access', "Acc`u{E8}s DCOM service de certificats")
        [OADUCWellKnownSid]::new('S-1-5-32-575', 'BUILTIN', 'RDS Remote Access Servers', 'Serveurs RDS Remote Access')
        [OADUCWellKnownSid]::new('S-1-5-32-576', 'BUILTIN', 'RDS Endpoint Servers', 'Serveurs RDS Endpoint')
        [OADUCWellKnownSid]::new('S-1-5-32-577', 'BUILTIN', 'RDS Management Servers', 'Serveurs RDS Management')
        [OADUCWellKnownSid]::new('S-1-5-32-578', 'BUILTIN', 'Hyper-V Administrators', 'Administrateurs Hyper-V')
        [OADUCWellKnownSid]::new('S-1-5-32-579', 'BUILTIN', 'Access Control Assistance Operators', "Op`u{E9}rateurs d'assistance de contr`u{F4}le d'acc`u{E8}s")
        [OADUCWellKnownSid]::new('S-1-5-32-580', 'BUILTIN', 'Remote Management Users', "Utilisateurs de gestion `u{E0} distance")
        [OADUCWellKnownSid]::new('S-1-5-80-0', 'NT SERVICE', 'ALL SERVICES', 'TOUS LES SERVICES')
        [OADUCWellKnownSid]::new('S-1-5-83-0', 'NT VIRTUAL MACHINE', 'Virtual Machines', 'Ordinateurs virtuels')
        [OADUCWellKnownSid]::new('S-1-5-90-0', 'Window Manager', 'Window Manager Group', "Groupe Gestionnaire de fen`u{EA}tres")
        [OADUCWellKnownSid]::new('S-1-15-2-1', 'APPLICATION PACKAGE AUTHORITY', 'ALL APPLICATION PACKAGES', "TOUS LES PACKAGES D'APPLICATION")
        # Every domain, by RID. Enterprise Admins, Schema Admins, Enterprise Key Admins and the
        # Enterprise Read-only Domain Controllers are of the root domain of the forest.
        [OADUCWellKnownSid]::new('-498', 'DOMAIN', 'Enterprise Read-only Domain Controllers', "Contr`u{F4}leurs de domaine d'entreprise en lecture seule")
        [OADUCWellKnownSid]::new('-500', 'DOMAIN', 'Administrator', 'Administrateur')
        [OADUCWellKnownSid]::new('-501', 'DOMAIN', 'Guest', "Invit`u{E9}")
        [OADUCWellKnownSid]::new('-502', 'DOMAIN', 'krbtgt', 'krbtgt')
        [OADUCWellKnownSid]::new('-512', 'DOMAIN', 'Domain Admins', 'Admins du domaine')
        [OADUCWellKnownSid]::new('-513', 'DOMAIN', 'Domain Users', 'Utilisateurs du domaine')
        [OADUCWellKnownSid]::new('-514', 'DOMAIN', 'Domain Guests', "Invit`u{E9}s du domaine")
        [OADUCWellKnownSid]::new('-515', 'DOMAIN', 'Domain Computers', 'Ordinateurs du domaine')
        [OADUCWellKnownSid]::new('-516', 'DOMAIN', 'Domain Controllers', "Contr`u{F4}leurs de domaine")
        [OADUCWellKnownSid]::new('-517', 'DOMAIN', 'Cert Publishers', "`u{C9}diteurs de certificats")
        [OADUCWellKnownSid]::new('-518', 'DOMAIN', 'Schema Admins', "Administrateurs du sch`u{E9}ma")
        [OADUCWellKnownSid]::new('-519', 'DOMAIN', 'Enterprise Admins', "Administrateurs de l'entreprise")
        [OADUCWellKnownSid]::new('-520', 'DOMAIN', 'Group Policy Creator Owners', "Propri`u{E9}taires cr`u{E9}ateurs de la strat`u{E9}gie de groupe")
        [OADUCWellKnownSid]::new('-521', 'DOMAIN', 'Read-only Domain Controllers', "Contr`u{F4}leurs de domaine en lecture seule")
        [OADUCWellKnownSid]::new('-522', 'DOMAIN', 'Cloneable Domain Controllers', "Contr`u{F4}leurs de domaine clonables")
        [OADUCWellKnownSid]::new('-525', 'DOMAIN', 'Protected Users', 'Protected Users')
        [OADUCWellKnownSid]::new('-526', 'DOMAIN', 'Key Admins', "Administrateurs cl`u{E9}s")
        [OADUCWellKnownSid]::new('-527', 'DOMAIN', 'Enterprise Key Admins', "Administrateurs cl`u{E9}s Enterprise")
        [OADUCWellKnownSid]::new('-553', 'DOMAIN', 'RAS and IAS Servers', 'Serveurs RAS et IAS')
        [OADUCWellKnownSid]::new('-571', 'DOMAIN', 'Allowed RODC Password Replication Group', "Groupe de r`u{E9}plication dont le mot de passe RODC est autoris`u{E9}")
        [OADUCWellKnownSid]::new('-572', 'DOMAIN', 'Denied RODC Password Replication Group', "Groupe de r`u{E9}plication dont le mot de passe RODC est refus`u{E9}")
    )

    # The entry of a SID: a well-known one, or an account of a domain by its RID (S-1-5-21-x-y-z-512);
    # $null when it is none of them.
    static [OADUCWellKnownSid] FindBySid([string]$Sid) {
        $Value = $Sid.TrimStart('*')
        $Rid = if ($Value -match '^S-1-5-21-\d+-\d+-\d+(-\d+)$') { $Matches[1] } else { $null }
        foreach ($Entry in [OADUCWellKnownSid]::All) {
            if ($Entry.Sid -eq $Value -or ($Rid -and $Entry.Sid -eq $Rid)) { return $Entry }
        }
        return $null
    }

    # The entry of a name, English or French, short or with what Windows writes before it
    # (BUILTIN\Administrateurs, NT AUTHORITY\SYSTEM, AUTORITE NT\Systeme, CONTOSO\Domain Admins);
    # $null when it is none of them. An account of the domain is found only when its domain may
    # be the one before its name (-DomainAccounts).
    static [OADUCWellKnownSid] FindByName([string]$Name, [bool]$DomainAccounts) {
        $Text = $Name.Trim()
        $Prefix = ''
        $Separator = $Text.LastIndexOf('\')
        if ($Separator -ge 0) { $Prefix = $Text.Substring(0, $Separator); $Text = $Text.Substring($Separator + 1) }
        foreach ($Entry in [OADUCWellKnownSid]::All) {
            if (-not ([string]::Equals($Entry.Name, $Text, [System.StringComparison]::OrdinalIgnoreCase) -or
                    [string]::Equals($Entry.FrenchName, $Text, [System.StringComparison]::OrdinalIgnoreCase))) { continue }
            if ($Entry.IsDomainAccount()) {
                if ($DomainAccounts) { return $Entry }
                continue
            }
            # BUILTIN\Users is not NT AUTHORITY\Users: the prefix, when there is one, is its own.
            if ($Prefix -and -not ([string]::Equals($Prefix, $Entry.Authority, [System.StringComparison]::OrdinalIgnoreCase) -or
                    ($Entry.Authority -eq 'NT AUTHORITY' -and $Prefix -eq 'AUTORITE NT'))) { continue }
            return $Entry
        }
        return $null
    }
}
