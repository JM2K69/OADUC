# Tests

Les tests sont des tests [Pester](https://pester.dev) (5.5 ou plus récent ; la CI épingle la
6.2.0), dans `CI/tests`, lancés sur le module construit. `CI/Invoke-Tests.ps1` construit le module,
puis les lance :

```powershell
./CI/Invoke-Tests.ps1                                                   # construit, puis tous les tests
./CI/Invoke-Tests.ps1 -Path ./CI/tests/OADUC.Audit.tests.ps1 -NoBuild   # un fichier, le module déjà construit
./CI/Invoke-Tests.ps1 -NoBuild -OutputPath TestResults.xml              # les résultats en XML NUnit
```

Chaque fichier de tests importe le module construit : ne reconstruisez jamais pendant qu'une suite
tourne.

| Fichier | Couvre |
|---|---|
| `OADUC.AccessControl.tests.ps1` | les descripteurs de sécurité : lus et réécrits octet pour octet, leur SDDL, les SID en octets et retour |
| `OADUC.Account.tests.ps1` | les actions sur un compte : activé, désactivé, déverrouillé, son mot de passe réinitialisé (comme la stratégie du compte le demande, jamais écrit dans les journaux), en mémoire, en LDAP (les requêtes simulées) et par les commandes |
| `OADUC.AddOn.tests.ps1` | les [add-ons](add-ons.md) : trouvés et chargés une fois, refusés (un autre contrat, un autre OADUC), en échec ; leurs versions et les mises à jour d'OADUC ; les points d'accroche `BeforeChange` et `AuditEntry` ; la langue de l'interface |
| `OADUC.Audit.tests.ps1` | le journal d'audit : une modification écrite une fois acceptée par le domaine, le journal du système d'abord, le chaînage des lignes, la vérification du tier et du propriétaire, les lignes de HGPM laissées de côté, `Audit.Enabled`, l'export en CSV ; `Audit.Path` ; le journal central, un dossier par tier (les liaisons Python de Samba sous Linux, simulées) ; l'import du journal d'une console ; les permissions du partage |
| `OADUC.AvaloniaInstall.tests.ps1` | le runtime Avalonia : ses paquets et fichiers épinglés, où il est cherché, son installation (un paquet ou un fichier qui n'est pas celui épinglé, `OADUC_AVALONIA_NO_DOWNLOAD`, `OADUC_NUGET_SOURCE`, trois essais), les vérifications avant son chargement |
| `OADUC.Configuration.tests.ps1` | la configuration du domaine : les valeurs par défaut, les clés du domaine, une configuration laissée de côté et pourquoi, les réglages qu'une console plus récente a écrits, ceux des add-ons, enregistrée et relue, dans le partage SYSVOL ; un administrateur du domaine reconnu aux SID de ses groupes |
| `OADUC.GroupMember.tests.ps1` | les membres des groupes : les étendues, un groupe pas dans lui-même, le groupe principal gardé, en mémoire, en LDAP et par les commandes |
| `OADUC.Gui.tests.ps1` | les vraies fenêtres (`-OnShown`) : le lanceur (ses tuiles, une console dans un processus à elle, **À propos**, le thème de chaque fenêtre et d'un autre processus, la boucle de chaque fenêtre, sa langue), la console des utilisateurs et des ordinateurs (l'arborescence, la liste, la recherche, les propriétés, les menus d'un clic droit, Nouveau, Réinitialiser le mot de passe, Paramètres de mot de passe résultants, Déplacer, Supprimer, Renommer, Ajouter à un groupe, les membres dans les propriétés, les pages protection, LAPS et Sécurité, un annuaire en lecture seule), la console des paramètres de mot de passe (les PSO, leur menu, la fenêtre d'un PSO, Supprimer, les paramètres résultants d'un compte), la console de la délégation (les rôles et qui les détient, leur menu, la fenêtre d'un rôle, Déléguer ce rôle, qui détient quoi et sa dérive, Attribuer de nouveau les entrées manquantes, Retirer, un annuaire en lecture seule, le français), les rôles dans la fenêtre Délégation de contrôle, le Gestionnaire DNS (les zones, les dossiers d'une zone et d'une zone inverse, un dossier ouvert depuis la liste, Actualiser, le français), la fenêtre du journal d'audit, une erreur qu'aucun gestionnaire n'a traitée, les opérations en arrière-plan |
| `OADUC.Ldap.tests.ps1` | `smb.conf` et `krb5.conf`, la plateforme, l'annuaire lu en LDAP (à partir d'entrées, sans serveur : l'arbre des conteneurs, leur sorte, ce que le compte peut y créer), l'émulateur PDC, le service d'annuaire, les commandes du système, les erreurs LDAP ; et face à un contrôleur de domaine, ses modifications dans `OU=OADUC Tests` |
| `OADUC.Dns.tests.ps1` | le DNS : les enregistrements comme les écrivent les contrôleurs de domaine (A, AAAA, CNAME, NS, PTR, MX, SRV, TXT, SOA, un autre type ; des valeurs lues sur Samba AD et sur Windows), les propriétés des zones (leur type, leurs mises à jour dynamiques, le vieillissement, la longueur d'un nom ignorée), les zones et enregistrements de l'exemple, en LDAP simulé (les trois partitions, un nœud supprimé laissé de côté) ; les enregistrements écrits octet par octet comme les labos les ont écrits et relus, leurs vérifications, en mémoire (le numéro de série, les conflits, le pointeur d'un hôte) et en LDAP simulé (un nouveau nœud, un nœud ramené, une modification d'un coup, un nœud marqué supprimé avec son dernier enregistrement), les zones créées, modifiées (les propriétés inconnues gardées) et supprimées |
| `OADUC.Laps.tests.ps1` | LAPS : le type et l'expiration d'un ordinateur, le JSON de Windows LAPS, les mots de passe de chaque type en mémoire et en LDAP (simulé), le journal d'audit des lectures et des expirations (jamais le mot de passe), les commandes ; les mots de passe chiffrés : la dérivation des clés de groupe, l'accord de clé DH et ECDH, le déballage de clé (RFC 3394), des blobs chiffrés par OADUC comme le fait Windows puis déchiffrés, l'historique, GetKey simulé |
| `OADUC.Localization.tests.ps1` | les textes de l'interface : chaque texte du code et du XAML traduit dans chaque fichier de `Resources/Strings`, avec les mêmes valeurs, les fenêtres lues une fois traduites ; la langue choisie |
| `OADUC.Log.tests.ps1` | le journal technique (`Log.Level`, un fichier par jour, sa rétention, une commande qui échoue), le journal du système (les identifiants d'événement, `logger` sous Linux, `Log.SystemLog` désactivé), la rétention du journal d'audit |
| `OADUC.NewObject.tests.ps1` | les objets de Nouveau : leurs noms et noms d'ouverture de session, un nom ou un compte en double refusé, un utilisateur supprimé de nouveau quand son mot de passe est refusé, la protection contre la suppression accidentelle d'une unité d'organisation |
| `OADUC.Object.tests.ps1` | les objets d'un conteneur et d'une recherche, à partir d'entrées LDAP : leur classe, leur type tel qu'Utilisateurs et ordinateurs Active Directory le nomme, leur état |
| `OADUC.ObjectChange.tests.ps1` | Renommer, Déplacer, Supprimer et la protection contre la suppression accidentelle : l'arbre qui suit, un conteneur pas sous lui-même, un conteneur qui contient des objets supprimé avec `-Recursive` seulement, un objet protégé refusé |
| `OADUC.Password.tests.ps1` | le générateur : les caractères et les mots tirés, la complexité d'un domaine, les noms du compte écartés, les listes de mots, les réglages `Password.*` |
| `OADUC.PasswordPolicy.tests.ps1` | les stratégies de mot de passe : celle du domaine, les PSO et celle qui s'applique (directement, par les groupes, la règle de Windows et de Samba), la réponse du contrôleur de domaine ; les contrôles des paramètres d'un PSO, les PSO créés, modifiés et supprimés en mémoire et en LDAP (les requêtes simulées), et leurs commandes |
| `OADUC.Permission.tests.ps1` | les autorisations d'un objet : l'accès et ce à quoi il s'applique en mots (en anglais et en français), les noms du schéma et des comptes, les entrées décrites converties en ACE, les autorisations d'un annuaire en mémoire calculées comme le fait un contrôleur de domaine (héritage, héritage désactivé, protection contre la suppression accidentelle), en LDAP simulé (les noms de la forêt, d'où vient une entrée héritée) ; les modifications : une entrée ajoutée une fois et supprimée (jamais une entrée héritée), le propriétaire, l'héritage désactivé et réactivé, `-WhatIf`, la DACL écrite sans ses entrées héritées, les add-ons et le journal d'audit ; la délégation de contrôle : les tâches, leurs entrées accordées et reprises, celles de LAPS et de SELF, les délégations retrouvées accordées ou partielles ; les rôles (définis, modifiés, renommés, supprimés dans la configuration du domaine, refusés et pourquoi, attribués et retirés, retrouvés attribués ou partiels) ; ce qu'un compte gère (un objet, un conteneur, SELF, ses groupes), grisé ou masqué |
| `OADUC.Property.tests.ps1` | les pages des propriétés de chaque sorte d'objet, leurs valeurs, les membres d'un grand groupe lus par tranches |
| `OADUC.Public.tests.ps1` | le manifeste, les commandes exportées, `-WhatIf` et `-Confirm` sur les commandes qui écrivent, l'aide de chaque commande et sa page sur le site de la documentation |
| `OADUC.Release.tests.ps1` | la construction reproductible, le paquet d'une release (`SHA256SUMS`, signature, catalogue), les règles des workflows |
| `OADUC.StatusBar.tests.ps1` | les éléments de la barre d'état, la version d'OADUC et sa pastille |
| `OADUC.Update.tests.ps1` | les versions d'OADUC, `Test-OADUCUpdate` (la Gallery simulée), la vérification à l'import |
| `OADUC.WellKnownSid.tests.ps1` | les comptes bien connus : leur table, les noms saisis |
| `OADUC.WindowCode.tests.ps1` | le code des fenêtres : aucun contrôle nommé réaffecté dans une vue, où il est une variable de la fenêtre |

`Fixtures/LdapDirectory.ps1` fabrique des entrées LDAP sans serveur ; `OADUCTextKey.ps1` trouve les
textes du code et du XAML pour les tests de localisation.

`CI/Invoke-Tests.ps1` pose ce qui tient les tests à l'écart de l'ordinateur et de son utilisateur :

| Variable | Pourquoi |
|---|---|
| `OADUC_SKIP_UPDATE_CHECK=1` | l'import du module ne lit pas la PowerShell Gallery |
| `OADUC_NO_ADDON=1` | aucun add-on installé n'est chargé : `OADUC.AddOn.tests.ps1` a les siens |
| `OADUC_LOG_PATH`, `OADUC_SKIP_SYSTEM_LOG=1` | les erreurs que les tests font exprès vont dans un journal technique à eux, pas dans le journal du système |
| `OADUC_SETTINGS_PATH` | les paramètres des tests, pas ceux de l'utilisateur |

Les tests de l'interface ont besoin du runtime Avalonia : `./OADUC/Avalonia/Get-AvaloniaBinaries.ps1`
l'installe (le premier `Start-OADUC` aussi). Sans lui, ils sont sautés, avec un avertissement.

PSScriptAnalyzer tourne sur les sources, avec les réglages du dépôt :

```powershell
Invoke-ScriptAnalyzer -Path ./Code -Recurse -Settings ./PSScriptAnalyzerSettings.psd1
```

## Face à un contrôleur de domaine

Les tests *Get-OADUCDirectory against a domain controller* (`OADUC.Ldap.tests.ps1`) tournent quand
`OADUC_TEST_LDAP_SERVER` nomme un contrôleur de domaine. Ils lisent le domaine, et attendent un
administrateur du domaine : sous Windows l'identité de la session, sous Linux un ticket Kerberos.
Ils n'écrivent que sous l'unité d'organisation `OADUC Tests` du domaine (jamais un objet du
Tier 0) : chaque test y crée une unité d'organisation à lui, et la supprime une fois fini. Un PSO,
`oaduc-test-pso`, est créé dans le Password Settings Container, appliqué seulement à des comptes de
cette unité d'organisation, et supprimé à la fin. Un ordinateur de cette unité d'organisation reçoit
un mot de passe Windows LAPS écrit comme un client LAPS l'écrit (quand le schéma a Windows LAPS), lu
et expiré par OADUC, puis un mot de passe chiffré pour les Admins du domaine, déchiffré avec la clé du
contrôleur de domaine (un contrôleur Samba AD ne la sert pas : l'erreur qui le dit est vérifiée).

```powershell
$env:OADUC_TEST_LDAP_SERVER = 'dc.contoso.com'      # Windows : l'identité de la session
./CI/Invoke-Tests.ps1
```

### Sur un ordinateur Linux

Le dépôt copié sur l'ordinateur (une archive faite avec `tar`, ou `git`), les tests y tournent,
ceux de l'interface dans la session X de son bureau. Depuis une session SSH, `DISPLAY` et
`XAUTHORITY` donnent le serveur X de la session ouverte sur le bureau (Xwayland sur un bureau
GNOME) :

```bash
kinit administrator@HARDENBOX.LABO
export OADUC_TEST_LDAP_SERVER=dc.hardenbox.labo
export DISPLAY=:0
export XAUTHORITY=$(ls /run/user/$(id -u)/.mutter-Xwaylandauth.* | head -1)
pwsh -File CI/Invoke-Tests.ps1
```

### Face à des serveurs DHCP

Les tests des serveurs DHCP d'un labo (`OADUC.Dhcp.tests.ps1`) tournent quand leurs variables les
nomment. Ils travaillent dans l'étendue `192.168.250.0/24` (nommée *OADUC Tests*, sa réservation
`192.168.250.110`, un bail, l'option 3) ou, pour ISC dhcpd, dans sa première étendue, et remettent
ce qu'ils changent ; les secrets sont lus dans des fichiers, jamais dans une variable :

| Serveur | Variables |
|---|---|
| Kea | `OADUC_TEST_KEA_URI` (son API REST), `OADUC_TEST_KEA_USER` (`kea-api` par défaut), `OADUC_TEST_KEA_PASSWORD_FILE` |
| Windows Server | `OADUC_TEST_DHCP_WINDOWS` (son nom DNS) ; sous Linux un ticket Kerberos, et `OADUC_TEST_DHCP_RPC_BINDING` quand le serveur est joint par un tunnel (`ncacn_ip_tcp:127.0.0.1[13500,seal,target_hostname=adds.powershell.labo]`) |
| ISC dhcpd | `OADUC_TEST_ISC_HOST` (OMAPI), `OADUC_TEST_ISC_KEY_FILE` (le secret de `omapi_key`), `OADUC_TEST_ISC_CONFIGURATION` et `OADUC_TEST_ISC_LEASES` (ses fichiers) |

L'autorisation d'un serveur DHCP est vérifiée dans le domaine de `OADUC_TEST_LDAP_SERVER` : une
entrée `oaduc-test-dhcp.<domaine>` ajoutée à `CN=NetServices` de la configuration de la forêt, puis
retirée.

### Les labos

Les lots sont vérifiés sur deux labos, un domaine Samba AD et un domaine Windows Server, avec un
administrateur du domaine et avec un compte du Tier 1 :

| Labo | Comptes | Autorisations, délégation, rôles | LAPS | DNS |
|---|---|---|---|---|
| Samba AD 4.22 (`dc.hardenbox.labo`), depuis Linux | Administrator et TIERS1 (Tier 1), leurs tickets Kerberos | `OADUC.Ldap.tests.ps1` dans `OU=OADUC Tests` ; pour TIERS1, la console Délégation et rôles grise les délégations du Tier 2 | le schéma de Windows LAPS ajouté ; un mot de passe en clair lu et expiré ; un mot de passe chiffré refusé avec la raison (Samba ne sert pas de clé de groupe) | les zones `oaduc-tests.hardenbox.labo` et `0.99.10.in-addr.arpa` (un réseau d'aucun labo) créées, leurs enregistrements écrits, modifiés et supprimés (un pointeur avec son hôte), la zone modifiée, puis les deux supprimées ; `dig` répond aussitôt à chaque modification ; les enregistrements d'une zone délégués à TIERS1, qui les écrit alors (refusé avant, les propriétés de la zone toujours refusées) |
| Windows Server (`ADDS.powershell.labo`), depuis un membre | Administrator, dans sa session ; tiers1 (Tier 1, `runas`) | un script de vérifications dans `OU=OADUC Tests` : une entrée, le propriétaire, l'héritage, les tâches, ce qu'un groupe gère, un rôle attribué, partiel, attribué de nouveau, retiré, qui détient quoi ; les entrées des tâches de LAPS identiques à celles de `Set-LapsADReadPasswordPermission`, `Set-LapsADResetPasswordPermission` et `Set-LapsADComputerSelfPermission`, et celles-ci retrouvées accordées ; pour tiers1, ce qu'il gère, qui détient quoi grisé, et aucun mot de passe LAPS d'un ordinateur qu'il ne gère pas (en clair ou chiffré, celui du membre aussi) | le schéma de Windows LAPS et la clé racine KDS de la forêt : des mots de passe chiffrés par Windows (`NCryptProtectSecret`, comme le fait un client LAPS) et leur historique déchiffrés par OADUC comme le fait `Get-LapsADPassword`, la date de leur en-tête, un mot de passe en clair ; et un vrai client : une GPO de Windows LAPS faite avec HGPM pour le membre (Active Directory, chiffré, un historique), les ordinateurs autorisés à écrire leur propre mot de passe par OADUC seul, le mot de passe que le client a écrit déchiffré, vérifié sur le compte local, expiré par OADUC, changé par le client, son historique | les mêmes zones (`oaduc-tests.powershell.labo`) par un script : `Resolve-DnsName` répond une fois que le serveur DNS a relu l'annuaire (la nouvelle zone après 81 secondes, son SOA modifié après 3 minutes, sa suppression après 6), `Get-DnsServerZone` et `Get-DnsServerZoneAging` voient ce qu'OADUC a écrit ; les tâches du DNS déléguées à un groupe de test, les entrées lues par Windows sur la zone (`Get-Acl`) |

### Ce qu'un job doit lancer

`CI/Invoke-Tests.ps1 -RequireRun` nomme les blocs (`Describe`, `Context`, jokers) pour lesquels un
lancement existe : un de leurs tests sauté avec son bloc (un runtime d'Avalonia manquant, une
variable du domaine mal nommée) ou non lancé, ou aucun de leurs tests, fait échouer le lancement. Un
test qui se saute lui-même pour une autre plateforme (`-Skip:$IsWindows`) non. Avec `pwsh -File`,
les blocs sont un seul texte séparé par des virgules. Chaque lancement écrit un tableau de ses
fichiers (réussis, échoués, sautés, non lancés) dans le résumé de son job sur GitHub
(`GITHUB_STEP_SUMMARY`).

```powershell
./CI/Invoke-Tests.ps1 -NoBuild -RequireRun '* window', 'Errors of the windows', 'Operations in the background'
```

## CI

`.github/workflows/ci.yml` lance cinq jobs à chaque push sur `main` et à chaque pull request, et
pour le workflow de release (avec le seul droit de lire le dépôt ; les actions épinglées à un
commit, Pester et PSScriptAnalyzer à une version). Un nouveau push d'une pull request arrête le
lancement du précédent.

| Job | Lance |
|---|---|
| `build` | construit le module une fois (`CI/03_Build.ps1`, sous Ubuntu), vérifie que son manifeste est celui du dépôt, et le donne aux autres jobs (l'artefact `module`, sans le runtime Avalonia) : ils testent celui-là, et la release le publie |
| `test` | reconstruit le module sous Windows et vérifie qu'il a les mêmes octets (la construction est reproductible), PSScriptAnalyzer sur `Code/` (aucune erreur, aucun avertissement), prépare le runtime Avalonia (`Get-AvaloniaBinaries.ps1 -Rid win-x64`, en cache), puis tous les tests sur `windows-latest` ; les fenêtres doivent tourner (`-RequireRun '* window', 'Errors of the windows', 'Operations in the background'`) |
| `test-linux` | tous les tests sur `ubuntu-latest`, ceux de l'interface compris, sur un serveur X virtuel (Xvfb, 1920 x 1080), le runtime `linux-x64` préparé ; les fenêtres doivent tourner |
| `test-samba` | un contrôleur Samba AD provisionné sur la machine de la CI (`CI.TEST`, `dc.ci.test`) avec son serveur DNS (sur l'adresse de la machine, pour les tests du DNS), un ticket Kerberos de son administrateur, l'OU de test `OU=OADUC Tests` créée par LDAP (les tests qui écrivent créent leurs objets en dessous), le domaine lu une fois (une erreur claire d'abord), puis `OADUC.Ldap.tests.ps1` et `OADUC.Audit.tests.ps1` avec `OADUC_TEST_LDAP_SERVER=dc.ci.test` ; *Get-OADUCDirectory against a domain controller* doit tourner. Sur `ubuntu-24.04` et `ubuntu-26.04`, chacune avec son Samba |
| `test-dhcp` | Kea (son agent de contrôle, le hook `lease_cmds`, un bail ajouté par son API) et ISC dhcpd (OMAPI avec une clé à lui) sur deux interfaces factices de `ubuntu-24.04`, puis `OADUC.Dhcp.tests.ps1` avec leurs variables ; *Kea of the lab* et *ISC dhcpd of the lab* doivent tourner |

La page de chaque commande publique (`docs/<langue>/reference/commands/`, et son entrée dans le
menu) est écrite à partir de son aide par `CI/Update-CommandReference.ps1`, après
`CI/03_Build.ps1` ; le premier `.LINK` de l'aide d'une commande est sa page, que
`Get-Help <commande> -Online` ouvre. Un test vérifie que les pages sont celles de l'aide.

`.github/workflows/release.yml` publie le module sur la PowerShell Gallery pour un tag de version
(`v0.1.0-alpha`) seulement, jamais pour un commit. Il lance les jobs de la CI sur le commit tagué,
puis, sous Windows, avec les droits dont il a besoin et ceux-là seulement :

1. `CI/04_Publish.ps1` vérifie la version (le tag est la version du manifeste, `CHANGELOG.md` a sa
   section, la Gallery ne l'a pas encore) ;
2. `CI/05_Package.ps1` fait le paquet à partir du module que les tests ont exécuté (l'artefact
   `module`, jamais une construction à lui) : signé avec Authenticode, avec son catalogue
   `OADUC.cat`, quand les secrets `CODE_SIGNING_PFX` et `CODE_SIGNING_PASSWORD` sont donnés ; son
   archive, les [archives hors ligne](../getting-started/offline.md) avec le runtime Avalonia de
   chaque plateforme, et `SHA256SUMS` ;
3. `actions/attest` atteste chaque fichier de `SHA256SUMS` ;
4. `CI/04_Publish.ps1` publie le paquet avec le secret `PSGALLERY_API_KEY`, et la release GitHub
   est créée avec les notes de la version, les archives et `SHA256SUMS`.

Les secrets sont ceux de l'environnement `psgallery`, dont les règles de protection s'appliquent
avant qu'ils soient donnés.

La documentation est construite et publiée par `.github/workflows/docs.yml` : construite pour
chaque pull request qui la modifie (une page ou une configuration cassée la fait échouer), publiée
sur GitHub Pages depuis `main` seulement. Il fait la page Historique des versions à partir de
`CHANGELOG.md`, et met la version du module et le commit à partir duquel le site est construit en
pied de chaque page. Il récupère tout l'historique de git : chaque page dit ses auteurs
(`git-authors`, Zensical 0.1.5) et les dates de sa dernière modification et de sa création
(`git-revision-date-localized`).
