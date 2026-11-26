# Get-OADUCDelegationTask

The tasks the control of a container can be delegated for.

_L'aide de la commande, telle que `Get-Help Get-OADUCDelegationTask -Full` la donne (en anglais)._

## Syntaxe

```powershell
Get-OADUCDelegationTask [<CommonParameters>]
```

## Description

The common tasks of the Delegation of Control Wizard of Active Directory Users and Computers (Create, delete, and manage user accounts, Reset user passwords and force password change at next logon, Read all user information, Create, delete and manage groups, Modify the membership of a group, Manage Group Policy links, Generate Resultant Set of Policy, and those of inetOrgPerson), with Unlock user accounts and Create, delete, and manage computer accounts, and the tasks of LAPS: Read the LAPS passwords of the computers, Expire the LAPS passwords of the computers, Let the computers write their own LAPS password (for SELF, as Set-LapsADComputerSelfPermission). Their Name is what Grant-OADUCDelegation and Revoke-OADUCDelegation take; their Text is in the language of the interface.

## Exemples

### Exemple 1

```powershell
Get-OADUCDelegationTask | Format-Table Name, Text, IsLaps
```

## Sorties

- `OADUCDelegationTask`

## Voir aussi

- [Grant-OADUCDelegation](grant-oaducdelegation.md)
- [Toutes les commandes](../commands.md)
