#Requires -Modules @{ ModuleName = 'Pester'; ModuleVersion = '5.5.0' }

# The DHCP servers (OADUCDhcp*.ps1, the *-OADUCDhcp* commands): the addresses, masks, ranges and
# options checked; the servers in memory of the sample; Kea over its REST API answered by a Kea
# simulated here (its configuration and leases, config-test refusing what the real one refuses);
# ISC dhcpd from a dhcpd.conf and a dhcpd.leases, its changes over OMAPI to an OMAPI server
# simulated on the loopback (signatures checked, dhcpd.leases written as dhcpd writes it); the
# DHCP servers authorized in a domain and those of its configuration.
#
# Against the labs, each when its variable names it:
#   OADUC_TEST_KEA_URI=http://10.0.0.51:8000/ OADUC_TEST_KEA_PASSWORD_FILE=~/.config/oaduc/kea-lab-password
#       (the user of the API: OADUC_TEST_KEA_USER, kea-api by default)
#   OADUC_TEST_DHCP_WINDOWS=172.19.0.1 (Windows, with an identity of the domain: runas /netonly)
#       Linux, through a tunnel to the lab (its ticket by kinit, its KDC through the tunnel too):
#       OADUC_TEST_DHCP_WINDOWS=adds.powershell.labo
#       OADUC_TEST_DHCP_RPC_BINDING='ncacn_ip_tcp:127.0.0.1[13500,seal,target_hostname=adds.powershell.labo]'
#   OADUC_TEST_ISC_HOST=127.0.0.1 OADUC_TEST_ISC_KEY_FILE=... OADUC_TEST_ISC_CONFIGURATION=... OADUC_TEST_ISC_LEASES=...
#   OADUC_TEST_LDAP_SERVER=dc.hardenbox.labo (the authorization of a DHCP server in the domain)
# Each works in the scope 192.168.250.0/24 of its lab (no machine is on it) and puts back what it
# changed.
BeforeDiscovery {
    $ModuleManifest = Join-Path $PSScriptRoot '..' '..' 'OADUC' 'OADUC.psd1'
    Get-Module OADUC | Remove-Module -Force
    Import-Module $ModuleManifest -Force
}

InModuleScope -ModuleName OADUC {
    # Evaluated during discovery, in the module scope.
    $KeaUri = $env:OADUC_TEST_KEA_URI
    $WindowsDhcp = $env:OADUC_TEST_DHCP_WINDOWS
    $IscHost = $env:OADUC_TEST_ISC_HOST
    $LdapServer = $env:OADUC_TEST_LDAP_SERVER
    # The RPC client of Samba: python3 and its bindings of Samba (python3-samba).
    $SambaPython = -not $IsWindows -and $null -ne (Get-Command -Name python3 -CommandType Application -ErrorAction SilentlyContinue) -and $(
        $null = & python3 -c 'import samba.dcerpc.base' 2>&1
        $LASTEXITCODE -eq 0)

    BeforeAll {
        $SamplePath = Join-Path $PSScriptRoot '..' '..' 'OADUC' 'Samples' 'Directory.sample.json'

        # A Kea simulated: its configuration (as config-get gives it), its hash, its leases; the
        # commands it was sent. config-test and config-set refuse what Kea 2.6 refuses.
        function New-TestKea {
            $configuration = [ordered]@{
                'valid-lifetime' = 7200
                'option-data' = @(
                    [ordered]@{ name = 'domain-name-servers'; code = 6; data = '192.168.250.1, 192.168.250.2'; 'csv-format' = $true; space = 'dhcp4'; 'always-send' = $false }
                )
                'subnet4' = @(
                    [ordered]@{
                        id = 1
                        subnet = '192.168.250.0/24'
                        'valid-lifetime' = 28800
                        'min-valid-lifetime' = 28800
                        'max-valid-lifetime' = 28800
                        pools = @(
                            [ordered]@{ pool = '192.168.250.100-192.168.250.149'; 'option-data' = @() }
                            [ordered]@{ pool = '192.168.250.160-192.168.250.200'; 'option-data' = @() }
                        )
                        'option-data' = @(
                            [ordered]@{ name = 'routers'; code = 3; data = '192.168.250.1'; 'csv-format' = $true; space = 'dhcp4' }
                        )
                        reservations = @(
                            [ordered]@{ 'hw-address' = '00:15:5d:00:fa:10'; 'ip-address' = '192.168.250.110'; hostname = 'oaduc-test-reservation'; 'option-data' = @(); 'client-classes' = @() }
                        )
                        'user-context' = [ordered]@{ name = 'OADUC Tests'; comment = 'The test subnet' }
                    }
                )
                'shared-networks' = @(
                    [ordered]@{
                        name = 'campus'
                        'valid-lifetime' = 3600
                        'subnet4' = @(
                            [ordered]@{ id = 5; subnet = '10.20.0.0/16'; pools = @([ordered]@{ pool = '10.20.1.0/24' }); 'user-context' = [ordered]@{ name = 'Campus' } }
                        )
                    }
                )
            }
            $script:TestKea = @{
                Configuration = ConvertTo-Json -InputObject $configuration -Depth 100
                Hash = 'hash-1'
                Version = 0
                Commands = [System.Collections.Generic.List[string]]::new()
                Written = [System.Collections.Generic.List[string]]::new()
                ChangeMeanwhile = $false
                Leases = [System.Collections.Generic.List[hashtable]]@(
                    @{ 'ip-address' = '192.168.250.120'; 'hw-address' = '00:15:5d:00:fa:20'; hostname = 'oaduc-test-lease'; 'subnet-id' = 1; 'valid-lft' = 3600; cltt = [DateTimeOffset]::UtcNow.ToUnixTimeSeconds(); state = 0 }
                    @{ 'ip-address' = '192.168.250.121'; 'hw-address' = '00:15:5d:00:fa:21'; hostname = 'oaduc-test-declined'; 'subnet-id' = 1; 'valid-lft' = 3600; cltt = [DateTimeOffset]::UtcNow.ToUnixTimeSeconds(); state = 1 }
                    @{ 'ip-address' = '192.168.250.122'; 'hw-address' = '00:15:5d:00:fa:22'; hostname = ''; 'subnet-id' = 1; 'valid-lft' = 3600; cltt = [DateTimeOffset]::UtcNow.AddDays(-1).ToUnixTimeSeconds(); state = 0 }
                )
            }
            [OADUCKeaDhcpServer]::new('http://kea.test:8000/', $null)
        }

        # What config-test of Kea 2.6 refuses, of a configuration as OADUC sends it (JSON).
        function Test-TestKeaConfiguration {
            param([string]$Json)
            if ($Json -match '"id":\s*\d+\.\d+') { throw "'id' parameter is not an integer" }
            $data = ConvertFrom-Json -InputObject $Json -AsHashtable -Depth 100
            $subnets = @($data['Dhcp4']['subnet4']) + @(foreach ($network in @($data['Dhcp4']['shared-networks'])) { if ($network) { @($network['subnet4']) } })
            foreach ($subnet in $subnets) {
                if (-not $subnet) { continue }
                foreach ($pool in @($subnet['pools'])) {
                    if ($pool -and "$($pool['pool'])" -notmatch '^\s*\d+\.\d+\.\d+\.\d+\s*(-\s*\d+\.\d+\.\d+\.\d+|/\d+)\s*$') { throw "Failed to parse pool definition: $($pool['pool'])" }
                }
                $valid = $subnet['valid-lifetime']
                if ($null -ne $valid) {
                    if ($null -ne $subnet['min-valid-lifetime'] -and [long]$valid -lt [long]$subnet['min-valid-lifetime']) { throw "the value of min-valid-lifetime ($($subnet['min-valid-lifetime'])) is greater than the (default) valid-lifetime ($valid)" }
                    if ($null -ne $subnet['max-valid-lifetime'] -and [long]$valid -gt [long]$subnet['max-valid-lifetime']) { throw "the value of (default) valid-lifetime ($valid) is greater than max-valid-lifetime ($($subnet['max-valid-lifetime']))" }
                }
            }
        }

        # The configuration Kea has now, and its subnet 1.
        function Get-TestKeaConfiguration { ConvertFrom-Json -InputObject $script:TestKea.Configuration -AsHashtable -Depth 100 }
        function Get-TestKeaSubnet { param([int]$Id = 1) @((Get-TestKeaConfiguration)['subnet4']) | Where-Object { $_['id'] -eq $Id } }

        # dhcpd.conf and dhcpd.leases of an ISC dhcpd.
        $IscConfiguration = @'
# OADUC tests
authoritative;
default-lease-time 3600;
max-lease-time 86400;
option domain-name "oaduc-tests.lab";
option domain-name-servers 192.168.252.1, 192.168.252.2;
omapi-port 7911;
key omapi_key { algorithm hmac-md5; secret "c2VjcmV0LW9mLW9hZHVjLXRlc3Rz"; }
omapi-key omapi_key;

# Workstations
subnet 192.168.252.0 netmask 255.255.255.0 {
    range 192.168.252.100 192.168.252.149;
    range 192.168.252.160 192.168.252.200;
    option routers 192.168.252.1;
    default-lease-time 7200;
    host printer1 {
        hardware ethernet 00:15:5D:00:FC:10;
        fixed-address 192.168.252.110;
        option host-name "printer1";
    }
}

shared-network campus {
    # Guests
    subnet 192.168.253.0 netmask 255.255.255.0 {
        pool {
            range 192.168.253.50 192.168.253.99;
        }
    }
}

host laptop1 { hardware ethernet 00:15:5d:00:fc:11; fixed-address 192.168.252.111; }
'@
        $IscLeases = @'
# The format of this file is documented in the dhcpd.leases(5) manual page.
# This lease file was written by isc-dhcp-4.4.3-P1

lease 192.168.252.120 {
  starts 3 2026/12/02 10:00:00;
  ends 5 2099/12/04 10:00:00;
  binding state active;
  next binding state free;
  hardware ethernet 00:15:5d:00:fc:20;
  uid "\001\000\025]\000\374 ";
  client-hostname "pc-120";
}
lease 192.168.252.121 {
  starts 1 2020/01/06 08:00:00;
  ends 1 2020/01/06 10:00:00;
  binding state expired;
  hardware ethernet 00:15:5d:00:fc:21;
}
lease 192.168.252.122 {
  ends never;
  binding state abandoned;
  hardware ethernet 00:15:5d:00:fc:22;
}
lease 192.168.252.123 {
  ends epoch 4102444800; # Fri Jan 01 00:00:00 2100
  binding state active;
  hardware ethernet 00:15:5d:00:fc:23;
}
lease 192.168.252.123 {
  binding state free;
}
lease 192.168.252.124 {
  ends 5 2099/12/04 10:00:00;
  binding state active;
  hardware ethernet 00:15:5d:00:fc:24;
}
lease 192.168.252.124 {
  ends 3 2026/12/02 11:00:00;
  binding state released;
  hardware ethernet 00:15:5d:00:fc:24;
}
lease 192.168.253.60 {
  ends 5 2099/12/04 10:00:00;
  binding state active;
  hardware ethernet 00:15:5d:00:fd:60;
}
host omapi1 {
  dynamic;
  hardware ethernet 00:15:5d:00:fc:30;
  fixed-address 192.168.252.130;
}
host laptop1 {
  dynamic;
  deleted;
}
'@
        # An OMAPI server simulated on the loopback, as ISC dhcpd answers: its key opened, the
        # messages after it signed (HMAC-MD5) or refused, hosts created and deleted, leases freed,
        # each change written to dhcpd.leases as dhcpd writes it.
        if (-not ('OADUCTestOmapiServer' -as [type])) {
            Add-Type -TypeDefinition @'
using System;
using System.Collections.Generic;
using System.IO;
using System.Linq;
using System.Net;
using System.Net.Sockets;
using System.Security.Cryptography;
using System.Text;
using System.Threading;

public class OADUCTestOmapiServer : IDisposable {
    const uint KeyHandle = 7;
    readonly TcpListener listener;
    readonly string keyName;
    readonly byte[] secret;
    readonly string leasesPath;
    readonly List<string> log = new List<string>();
    readonly Dictionary<string, uint> hosts = new Dictionary<string, uint>();
    readonly Dictionary<string, uint> leases = new Dictionary<string, uint>();
    readonly Dictionary<uint, string> handles = new Dictionary<uint, string>();
    uint nextHandle = 100;
    uint nextId = 5000;
    public int Port { get; private set; }

    public OADUCTestOmapiServer(string keyName, byte[] secret, string leasesPath, string[] hostNames, string[] leaseAddresses) {
        this.keyName = keyName;
        this.secret = secret;
        this.leasesPath = leasesPath;
        foreach (var name in hostNames) Add("host", name, hosts);
        foreach (var address in leaseAddresses) Add("lease", address, leases);
        listener = new TcpListener(IPAddress.Loopback, 0);
        listener.Start();
        Port = ((IPEndPoint)listener.LocalEndpoint).Port;
        var thread = new Thread(Run);
        thread.IsBackground = true;
        thread.Start();
    }

    public string[] Log() { lock (log) return log.ToArray(); }
    public void Dispose() { listener.Stop(); }

    uint Add(string kind, string key, Dictionary<string, uint> map) { uint handle = nextHandle++; map[key] = handle; handles[handle] = kind + ":" + key; return handle; }
    void Note(string text) { lock (log) log.Add(text); }

    void Run() {
        while (true) {
            TcpClient client;
            try { client = listener.AcceptTcpClient(); } catch { return; }
            try { using (client) Serve(client.GetStream()); } catch (Exception e) { Note("error " + e.Message); }
        }
    }

    static byte[] Read(Stream stream, int count) {
        var buffer = new byte[count];
        int read = 0;
        while (read < count) { int n = stream.Read(buffer, read, count - read); if (n <= 0) throw new EndOfStreamException(); read += n; }
        return buffer;
    }
    static uint Number(byte[] bytes, int offset) { return (uint)(bytes[offset] << 24 | bytes[offset + 1] << 16 | bytes[offset + 2] << 8 | bytes[offset + 3]); }
    static byte[] Bytes(uint value, int size) { var bytes = new byte[size]; for (int i = size - 1; i >= 0; i--) { bytes[i] = (byte)(value & 0xFF); value >>= 8; } return bytes; }
    static string Text(Dictionary<string, byte[]> values, string name) { return values.ContainsKey(name) ? Encoding.UTF8.GetString(values[name]) : ""; }

    static Dictionary<string, byte[]> Values(Stream stream, MemoryStream signed) {
        var values = new Dictionary<string, byte[]>();
        while (true) {
            var length = Read(stream, 2); signed.Write(length, 0, 2);
            int n = length[0] << 8 | length[1];
            if (n == 0) return values;
            var name = Read(stream, n); signed.Write(name, 0, n);
            var size = Read(stream, 4); signed.Write(size, 0, 4);
            var value = Read(stream, (int)Number(size, 0)); signed.Write(value, 0, value.Length);
            values[Encoding.ASCII.GetString(name)] = value;
        }
    }
    static void Put(MemoryStream stream, Dictionary<string, byte[]> values) {
        if (values != null) foreach (var pair in values) {
            var name = Encoding.ASCII.GetBytes(pair.Key);
            stream.Write(Bytes((uint)name.Length, 2), 0, 2); stream.Write(name, 0, name.Length);
            stream.Write(Bytes((uint)pair.Value.Length, 4), 0, 4); stream.Write(pair.Value, 0, pair.Value.Length);
        }
        stream.Write(new byte[2], 0, 2);
    }

    void Send(Stream stream, uint operation, uint handle, uint rid, Dictionary<string, byte[]> message, bool sign) {
        var body = new MemoryStream();
        body.Write(Bytes(sign ? 16u : 0u, 4), 0, 4);
        body.Write(Bytes(operation, 4), 0, 4);
        body.Write(Bytes(handle, 4), 0, 4);
        body.Write(Bytes(nextId++, 4), 0, 4);
        body.Write(Bytes(rid, 4), 0, 4);
        Put(body, message);
        Put(body, null);
        var bytes = body.ToArray();
        var packet = new MemoryStream();
        packet.Write(Bytes(sign ? KeyHandle : 0u, 4), 0, 4);
        packet.Write(bytes, 0, bytes.Length);
        if (sign) { using (var hmac = new HMACMD5(secret)) { var signature = hmac.ComputeHash(bytes); packet.Write(signature, 0, signature.Length); } }
        var all = packet.ToArray();
        stream.Write(all, 0, all.Length);
    }
    void Status(Stream stream, uint rid, uint result, string text, bool sign) {
        var message = new Dictionary<string, byte[]> { { "result", Bytes(result, 4) } };
        if (text != null) message["message"] = Encoding.UTF8.GetBytes(text);
        Send(stream, 5, 0, rid, message, sign);
    }
    void Write(string text) { if (!string.IsNullOrEmpty(leasesPath)) File.AppendAllText(leasesPath, text); }

    void Serve(Stream stream) {
        var hello = Read(stream, 8);
        Note("hello " + Number(hello, 0) + " " + Number(hello, 4));
        stream.Write(Bytes(100, 4), 0, 4);
        stream.Write(Bytes(24, 4), 0, 4);
        bool keyOpen = false;
        while (true) {
            byte[] header;
            try { header = Read(stream, 24); } catch (EndOfStreamException) { return; }
            var signed = new MemoryStream();
            signed.Write(header, 4, 20);
            uint authId = Number(header, 0), authLength = Number(header, 4), operation = Number(header, 8), handle = Number(header, 12), id = Number(header, 16);
            var message = Values(stream, signed);
            var obj = Values(stream, signed);
            bool valid = false;
            if (authLength > 0) {
                var signature = Read(stream, (int)authLength);
                using (var hmac = new HMACMD5(secret)) valid = authId == KeyHandle && hmac.ComputeHash(signed.ToArray()).SequenceEqual(signature);
                if (!valid) { Note("invalid signature"); Status(stream, id, 1, "invalid signature", false); continue; }
            }
            string type = Text(message, "type");
            Note("operation " + operation + " " + type + " signed " + valid);
            if (operation == 1 && type == "authenticator") {
                if (Text(obj, "name") != keyName || Text(obj, "algorithm") != "hmac-md5.SIG-ALG.REG.INT.") { Status(stream, id, 1, "key not found", false); continue; }
                keyOpen = true;
                Send(stream, 3, KeyHandle, id, null, false);
                continue;
            }
            if (!keyOpen || !valid) { Status(stream, id, 1, "not authorized", false); continue; }
            if (operation == 1 && type == "host") {
                string name = Text(obj, "name");
                if (message.ContainsKey("create") && Number(message["create"], 0) == 1) {
                    if (hosts.ContainsKey(name)) { Status(stream, id, 1, "already exists", true); continue; }
                    string mac = string.Join(":", obj["hardware-address"].Select(b => b.ToString("x2")));
                    string address = new IPAddress(obj["ip-address"]).ToString();
                    uint created = Add("host", name, hosts);
                    Write("\nhost " + name + " {\n  dynamic;\n  hardware ethernet " + mac + ";\n  fixed-address " + address + ";\n}\n");
                    Note("created " + name + " " + mac + " " + address + " type " + Number(obj["hardware-type"], 0));
                    Send(stream, 3, created, id, null, true);
                    continue;
                }
                if (!hosts.ContainsKey(name)) { Status(stream, id, 1, "not found", true); continue; }
                Send(stream, 3, hosts[name], id, null, true);
                continue;
            }
            if (operation == 6) {
                if (!handles.ContainsKey(handle) || !handles[handle].StartsWith("host:")) { Status(stream, id, 1, "invalid handle", true); continue; }
                string name = handles[handle].Substring(5);
                hosts.Remove(name);
                handles.Remove(handle);
                Write("\nhost " + name + " {\n  dynamic;\n  deleted;\n}\n");
                Note("deleted " + name);
                Status(stream, id, 0, null, true);
                continue;
            }
            if (operation == 1 && type == "lease") {
                string address = new IPAddress(obj["ip-address"]).ToString();
                if (!leases.ContainsKey(address)) { Status(stream, id, 1, "not found", true); continue; }
                Send(stream, 3, leases[address], id, null, true);
                continue;
            }
            if (operation == 3) {
                if (!handles.ContainsKey(handle) || !handles[handle].StartsWith("lease:")) { Status(stream, id, 1, "invalid handle", true); continue; }
                string address = handles[handle].Substring(6);
                uint state = Number(obj["state"], 0);
                Write("\nlease " + address + " {\n  binding state " + (state == 1 ? "free" : "active") + ";\n}\n");
                Note("lease " + address + " state " + state);
                Send(stream, 3, handle, id, null, true);
                continue;
            }
            Status(stream, id, 1, "not supported", true);
        }
    }
}
'@
        }
    }

    Describe 'Addresses, masks, ranges and options' {
        It 'Converts IPv4 addresses and their numbers, and refuses what is not one' {
            ConvertTo-OADUCDhcpAddressNumber -Address '192.168.250.0' | Should -Be ([uint32]3232299520)
            ConvertFrom-OADUCDhcpAddressNumber -Number 3232299520 | Should -Be '192.168.250.0'
            ConvertTo-OADUCDhcpAddressNumber -Address '255.255.255.255' | Should -Be ([uint32]::MaxValue)
            foreach ($wrong in '10.0.0', '10.0.0.256', 'dc.contoso.com', '', '::1') { ConvertTo-OADUCDhcpAddressNumber -Address $wrong | Should -BeNullOrEmpty }
        }

        It 'Converts subnet masks and prefix lengths, and refuses a mask with holes' {
            Get-OADUCDhcpPrefixLength -SubnetMask '255.255.255.0' | Should -Be 24
            Get-OADUCDhcpPrefixLength -SubnetMask '255.255.252.0' | Should -Be 22
            Get-OADUCDhcpPrefixLength -SubnetMask '255.255.255.255' | Should -Be 32
            Get-OADUCDhcpPrefixLength -SubnetMask '255.0.255.0' | Should -Be -1
            Get-OADUCDhcpSubnetMask -PrefixLength 26 | Should -Be '255.255.255.192'
            Get-OADUCDhcpSubnetMask -PrefixLength 0 | Should -Be '0.0.0.0'
        }

        It 'Writes a MAC address as Windows does, whatever its form' {
            foreach ($form in '00:15:5D:00:FA:10', '00-15-5d-00-fa-10', '00155d00fa10', '0015.5d00.fa10') { ConvertTo-OADUCDhcpClientId -ClientId $form | Should -Be '00-15-5d-00-fa-10' }
            ConvertTo-OADUCDhcpClientId -ClientId '00:15:5d:00:fa' | Should -BeNullOrEmpty
        }

        It 'Gives the addresses of a scope as pools, its exclusions left out, and back' {
            $Scope = [OADUCDhcpScope]@{ ScopeId = '192.168.250.0'; SubnetMask = '255.255.255.0'; StartRange = '192.168.250.100'; EndRange = '192.168.250.200' }
            $Scope.Exclusions = [OADUCDhcpRange[]]@([OADUCDhcpRange]::new('192.168.250.180', '192.168.250.181'), [OADUCDhcpRange]::new('192.168.250.150', '192.168.250.159'), [OADUCDhcpRange]::new('192.168.250.195', '192.168.250.200'))
            $Pools = ConvertTo-OADUCDhcpPool -Scope $Scope
            $Pools.Count | Should -Be 3
            @($Pools | ForEach-Object { "$_" }) | Should -Be @('192.168.250.100 - 192.168.250.149', '192.168.250.160 - 192.168.250.179', '192.168.250.182 - 192.168.250.194')
            $Back = ConvertFrom-OADUCDhcpPool -Pool $Pools
            $Back.StartRange | Should -Be '192.168.250.100'
            $Back.EndRange | Should -Be '192.168.250.194'
            @($Back.Exclusions | ForEach-Object { "$_" }) | Should -Be @('192.168.250.150 - 192.168.250.159', '192.168.250.180 - 192.168.250.181')
            (ConvertFrom-OADUCDhcpPool -Pool @()).StartRange | Should -BeNullOrEmpty
        }

        It 'Reads ranges given as text, one address as a range of one' {
            $Ranges = ConvertTo-OADUCDhcpRangeList -Value @('192.168.250.150-192.168.250.159', ' 192.168.250.180 - 192.168.250.181 ', '192.168.250.190', '')
            @($Ranges | ForEach-Object { "$_" }) | Should -Be @('192.168.250.150 - 192.168.250.159', '192.168.250.180 - 192.168.250.181', '192.168.250.190 - 192.168.250.190')
            (ConvertTo-OADUCDhcpRangeList -Value @()).Count | Should -Be 0
            { ConvertTo-OADUCDhcpRangeList -Value @('192.168.250.150-') } | Should -Not -Throw
            { ConvertTo-OADUCDhcpRangeList -Value @('192.168.250.150-nope') } | Should -Throw '*is not a range of IPv4 addresses*'
        }

        It 'Checks a scope before it is written' {
            $Good = [OADUCDhcpScope]@{ ScopeId = '192.168.250.0'; SubnetMask = '255.255.255.0'; StartRange = '192.168.250.100'; EndRange = '192.168.250.200'; LeaseDuration = [timespan]::FromHours(8) }
            Test-OADUCDhcpScope -Scope $Good | Should -BeNullOrEmpty
            $Wrong = Copy-OADUCDhcpItem -Item $Good
            $Wrong.ScopeId = '192.168.250.1'
            Test-OADUCDhcpScope -Scope $Wrong | Should -BeLike '*is not the address of a network*'
            $Wrong = Copy-OADUCDhcpItem -Item $Good
            $Wrong.EndRange = '192.168.250.255'
            Test-OADUCDhcpScope -Scope $Wrong | Should -BeLike '*not within the network*'
            $Wrong = Copy-OADUCDhcpItem -Item $Good
            $Wrong.Exclusions = [OADUCDhcpRange[]]@([OADUCDhcpRange]::new('192.168.250.90', '192.168.250.110'))
            Test-OADUCDhcpScope -Scope $Wrong | Should -BeLike '*is not within the range*'
            $Wrong = Copy-OADUCDhcpItem -Item $Good
            $Wrong.SubnetMask = '255.255.255.254'
            Test-OADUCDhcpScope -Scope $Wrong | Should -BeLike '*/8 to /30*'
            $Wrong = Copy-OADUCDhcpItem -Item $Good
            $Wrong.LeaseDuration = [timespan]::Zero
            Test-OADUCDhcpScope -Scope $Wrong | Should -BeLike '*lease duration*'
        }

        It 'Checks a reservation: its address in the scope, its MAC address' {
            $Scope = [OADUCDhcpScope]@{ ScopeId = '192.168.250.0'; SubnetMask = '255.255.255.0' }
            Test-OADUCDhcpReservation -Scope $Scope -Reservation ([OADUCDhcpReservation]@{ IPAddress = '192.168.250.110'; ClientId = '00:15:5d:00:fa:10' }) | Should -BeNullOrEmpty
            Test-OADUCDhcpReservation -Scope $Scope -Reservation ([OADUCDhcpReservation]@{ IPAddress = '192.168.251.110'; ClientId = '00:15:5d:00:fa:10' }) | Should -BeLike '*is not an address of the scope*'
            Test-OADUCDhcpReservation -Scope $Scope -Reservation ([OADUCDhcpReservation]@{ IPAddress = '192.168.250.255'; ClientId = '00:15:5d:00:fa:10' }) | Should -BeLike '*is not an address of the scope*'
            Test-OADUCDhcpReservation -Scope $Scope -Reservation ([OADUCDhcpReservation]@{ IPAddress = '192.168.250.110'; ClientId = 'nope' }) | Should -BeLike '*is not a MAC address*'
        }

        It 'Checks the values of an option as its type wants them' {
            $Dns = Get-OADUCDhcpOptionDefinition -Id 6
            $Dns.Kea | Should -Be 'domain-name-servers'
            (Get-OADUCDhcpOptionDefinition -KeaName 'routers').Id | Should -Be 3
            (Get-OADUCDhcpOptionDefinition -IscName 'bootfile-name').Id | Should -Be 67
            (Get-OADUCDhcpOptionDefinition -Id 252).Name | Should -Be 'Option 252'
            # Its values come as one array: the parentheses give them one by one to Should.
            (ConvertTo-OADUCDhcpOptionValue -Definition $Dns -Value @(' 10.0.0.10', '10.0.0.11 ')) | Should -Be @('10.0.0.10', '10.0.0.11')
            { ConvertTo-OADUCDhcpOptionValue -Definition $Dns -Value @('dns1') } | Should -Throw '*is not an IPv4 address*'
            { ConvertTo-OADUCDhcpOptionValue -Definition (Get-OADUCDhcpOptionDefinition -Id 15) -Value @('a', 'b') } | Should -Throw '*takes one value*'
            { ConvertTo-OADUCDhcpOptionValue -Definition (Get-OADUCDhcpOptionDefinition -Id 26) -Value @('70000') } | Should -Throw '*from 0 to 65535*'
            { ConvertTo-OADUCDhcpOptionValue -Definition $Dns -Value @() } | Should -Throw '*needs a value*'
            (ConvertTo-OADUCDhcpOptionValue -Definition (Get-OADUCDhcpOptionDefinition -Id 46) -Value @('8')) | Should -Be @('8')
        }
    }

    Describe 'DHCP servers in memory (the sample)' {
        BeforeEach {
            $Directory = Import-OADUCDirectory -Path $SamplePath
            $Windows = Get-OADUCDhcpServer -Directory $Directory | Where-Object Name -EQ 'dhcp01.corp.contoso.com'
            $Scope = $Windows | Get-OADUCDhcpScope 10.0.1.0
        }

        It 'Reads the servers, their scopes, reservations, leases and options' {
            @(Get-OADUCDhcpServer -Directory $Directory).Name | Should -Be @('dhcp01.corp.contoso.com', 'http://kea01.corp.contoso.com:8000/')
            $Windows.Version | Should -Be 'Windows Server 2025 (10.0)'
            $Scopes = @($Windows | Get-OADUCDhcpScope)
            $Scopes.ScopeId | Should -Be @('10.0.1.0', '10.0.2.0')
            $Scopes[1].State | Should -Be 'Inactive'
            $Scopes[1].LeaseDuration | Should -Be ([timespan]::FromHours(4))
            $Scope.Name | Should -Be 'Paris - Workstations'
            "$($Scope.Exclusions)" | Should -Be '10.0.1.200 - 10.0.1.219'
            @($Scope | Get-OADUCDhcpReservation).IPAddress | Should -Be @('10.0.1.60', '10.0.1.61')
            ($Scope | Get-OADUCDhcpReservation 10.0.1.60).Name | Should -Be 'par-prn-001'
            $Leases = @($Scope | Get-OADUCDhcpLease)
            ($Leases | Where-Object IPAddress -EQ 10.0.1.103).State | Should -Be 'Expired'
            @($Scope | Get-OADUCDhcpLease -State Declined).IPAddress | Should -Be @('10.0.1.104')
            @($Windows | Get-OADUCDhcpOption).OptionId | Should -Be @(6, 15)
            ($Windows | Get-OADUCDhcpOption -OptionId 6).Value | Should -Be @('10.0.0.10', '10.0.0.11')
            ($Scope | Get-OADUCDhcpReservation 10.0.1.60 | Get-OADUCDhcpOption).Value | Should -Be @('print.corp.contoso.com')
            { $Windows | Get-OADUCDhcpScope 10.0.9.0 -ErrorAction Stop } | Should -Throw '*no scope 10.0.9.0*'
        }

        It 'Creates, changes and deletes a scope' {
            $New = $Windows | New-OADUCDhcpScope -ScopeId 10.0.9.0 -PrefixLength 24 -StartRange 10.0.9.10 -EndRange 10.0.9.100 -Name 'Test' -Exclusion 10.0.9.50-10.0.9.59
            $New.SubnetMask | Should -Be '255.255.255.0'
            $New.LeaseDuration | Should -Be ([timespan]::FromDays(8))
            "$($New.Exclusions)" | Should -Be '10.0.9.50 - 10.0.9.59'
            $Changed = $New | Set-OADUCDhcpScope -Exclusion @() -LeaseDuration 1.00:00:00 -Description 'Floor 4' -PassThru
            $Changed.Exclusions.Count | Should -Be 0
            $Changed.LeaseDuration | Should -Be ([timespan]::FromDays(1))
            $Changed.Description | Should -Be 'Floor 4'
            $Changed.Name | Should -Be 'Test'
            { $Windows | New-OADUCDhcpScope -ScopeId 10.0.9.0 -PrefixLength 24 -StartRange 10.0.9.10 -EndRange 10.0.9.100 -ErrorAction Stop } | Should -Throw
            { $Windows | New-OADUCDhcpScope -ScopeId 10.0.8.0 -PrefixLength 24 -StartRange 10.0.7.10 -EndRange 10.0.8.100 -ErrorAction Stop } | Should -Throw '*not within the network*'
            $Changed | Remove-OADUCDhcpScope -Confirm:$false
            @($Windows | Get-OADUCDhcpScope).ScopeId | Should -Be @('10.0.1.0', '10.0.2.0')
        }

        It 'Supports -WhatIf: nothing changes' {
            $Windows | New-OADUCDhcpScope -ScopeId 10.0.9.0 -PrefixLength 24 -StartRange 10.0.9.10 -EndRange 10.0.9.100 -WhatIf
            $Scope | Remove-OADUCDhcpScope -WhatIf
            @($Windows | Get-OADUCDhcpScope).Count | Should -Be 2
        }

        It 'Adds, changes and deletes a reservation, and refuses one twice' {
            $Reservation = $Scope | Add-OADUCDhcpReservation -IPAddress 10.0.1.70 -ClientId 00:15:5D:01:02:70 -Name par-prn-003 -Description 'Printer, 4th floor'
            $Reservation.ClientId | Should -Be '00-15-5d-01-02-70'
            $Moved = $Reservation | Set-OADUCDhcpReservation -IPAddress 10.0.1.71 -PassThru
            $Moved.IPAddress | Should -Be '10.0.1.71'
            $Moved.Name | Should -Be 'par-prn-003'
            { $Scope | Add-OADUCDhcpReservation -IPAddress 10.0.1.60 -ClientId 00:15:5d:01:02:99 -ErrorAction Stop } | Should -Throw '*reserved already*'
            { $Scope | Add-OADUCDhcpReservation -IPAddress 10.0.1.72 -ClientId 00-15-5d-01-02-60 -ErrorAction Stop } | Should -Throw '*has a reservation already*'
            { $Scope | Add-OADUCDhcpReservation -IPAddress 10.0.2.72 -ClientId 00-15-5d-01-02-72 -ErrorAction Stop } | Should -Throw '*is not an address of the scope*'
            $Moved | Remove-OADUCDhcpReservation -Confirm:$false
            @($Scope | Get-OADUCDhcpReservation).IPAddress | Should -Be @('10.0.1.60', '10.0.1.61')
        }

        It 'Makes a lease a reservation, and deletes a lease' {
            $Reservation = $Scope | Get-OADUCDhcpLease | Where-Object IPAddress -EQ 10.0.1.101 | Add-OADUCDhcpReservation
            $Reservation.ClientId | Should -Be '00-15-5d-01-01-01'
            $Reservation.Name | Should -Be 'par-ws-001'
            $Scope | Get-OADUCDhcpLease -State Declined | Remove-OADUCDhcpLease -Confirm:$false
            @($Scope | Get-OADUCDhcpLease -State Declined).Count | Should -Be 0
        }

        It 'Sets and deletes options of the server, of a scope and of a reservation, their values checked' {
            $Set = $Scope | Set-OADUCDhcpOption -OptionId 6 -Value 10.0.1.10, 10.0.1.11 -PassThru
            $Set.Level | Should -Be 'Scope'
            $Set.Value | Should -Be @('10.0.1.10', '10.0.1.11')
            { $Scope | Set-OADUCDhcpOption -OptionId 6 -Value nope -ErrorAction Stop } | Should -Throw '*is not an IPv4 address*'
            { $Scope | Set-OADUCDhcpOption -OptionId 51 -Value 3600 -ErrorAction Stop } | Should -Throw '*Set-OADUCDhcpScope -LeaseDuration*'
            $Scope | Get-OADUCDhcpOption -OptionId 6 | Remove-OADUCDhcpOption -Confirm:$false
            @($Scope | Get-OADUCDhcpOption).OptionId | Should -Be @(3)
            $Scope | Get-OADUCDhcpReservation 10.0.1.61 | Set-OADUCDhcpOption -OptionId 12 -Value par-prn-002
            ($Scope | Get-OADUCDhcpReservation 10.0.1.61 | Get-OADUCDhcpOption -OptionId 12).Value | Should -Be @('par-prn-002')
            $Windows | Set-OADUCDhcpOption -OptionId 42 -Value 10.0.0.1
            @($Windows | Get-OADUCDhcpOption).OptionId | Should -Be @(6, 15, 42)
        }

        It 'Refuses a change on a server read only, an object made by hand' {
            $Windows.IsReadOnly = $true
            { $Scope | Set-OADUCDhcpScope -Name 'Other' -ErrorAction Stop } | Should -Throw '*read only*'
            $Windows.IsReadOnly = $false
            { [OADUCDhcpScope]@{ ScopeId = '10.0.1.0' } | Get-OADUCDhcpReservation -ErrorAction Stop } | Should -Throw '*was not read from a DHCP server*'
        }

        It 'Reads, authorizes and unauthorizes the DHCP servers of the domain' {
            @(Get-OADUCDhcpAuthorizedServer -Directory $Directory).DnsName | Should -Be @('dhcp01.corp.contoso.com')
            $Added = Add-OADUCDhcpAuthorizedServer -Directory $Directory -DnsName dhcp02.corp.contoso.com -IPAddress 10.0.0.13 -PassThru
            $Added.IPAddress | Should -Be '10.0.0.13'
            @(Get-OADUCDhcpAuthorizedServer -Directory $Directory).DnsName | Should -Be @('dhcp01.corp.contoso.com', 'dhcp02.corp.contoso.com')
            { Add-OADUCDhcpAuthorizedServer -Directory $Directory -DnsName dhcp03 -IPAddress nope -ErrorAction Stop } | Should -Throw
            Get-OADUCDhcpAuthorizedServer -Directory $Directory dhcp02* | Remove-OADUCDhcpAuthorizedServer -Directory $Directory -Confirm:$false
            @(Get-OADUCDhcpAuthorizedServer -Directory $Directory).DnsName | Should -Be @('dhcp01.corp.contoso.com')
        }

        It 'Reads and writes the value dhcpServers of an authorization as Windows Server 2025 writes it' {
            $Value = ConvertTo-OADUCDhcpServerValue -DnsName 'adds.powershell.labo' -IPAddress '172.19.0.1'
            $Value | Should -Be 'i172.19.0.1$rcn=adds.powershell.labo$f0x00000000$sadds.powershell.labo$'
            $Read = ConvertFrom-OADUCDhcpServerValue -Value $Value
            $Read.IPAddress | Should -Be '172.19.0.1'
            $Read.DnsName | Should -Be 'adds.powershell.labo'
        }
    }

    Describe 'Kea over its REST API (simulated)' {
        BeforeEach {
            $Kea = New-TestKea
            Mock Invoke-OADUCKeaCommand {
                $script:TestKea.Commands.Add($Command)
                $ok = { param($Arguments) @{ Result = 0; Text = ''; Arguments = $Arguments } }
                switch ($Command) {
                    'version-get' { return & $ok @{ extended = '2.6.3' } | ForEach-Object { $_.Text = '2.6.3'; $_ } }
                    'config-get' { return & $ok @{ Dhcp4 = (ConvertFrom-Json -InputObject $script:TestKea.Configuration -AsHashtable -Depth 100); hash = $script:TestKea.Hash } }
                    'config-hash-get' {
                        if ($script:TestKea.ChangeMeanwhile) { $script:TestKea.Hash = 'hash-other' }
                        return & $ok @{ hash = $script:TestKea.Hash }
                    }
                    'config-test' {
                        try { Test-TestKeaConfiguration -Json (ConvertTo-Json -InputObject $Arguments -Depth 100 -Compress) } catch { throw "Kea $($DhcpServer.Uri) refuses config-test: $($_.Exception.Message)" }
                        return & $ok $null
                    }
                    'config-set' {
                        $json = ConvertTo-Json -InputObject $Arguments -Depth 100 -Compress
                        Test-TestKeaConfiguration -Json $json
                        $script:TestKea.Configuration = ConvertTo-Json -InputObject (ConvertFrom-Json -InputObject $json -AsHashtable -Depth 100)['Dhcp4'] -Depth 100
                        $script:TestKea.Version++
                        $script:TestKea.Hash = "hash-$($script:TestKea.Version + 1)"
                        $script:TestKea.Written.Add($json)
                        return & $ok $null
                    }
                    'config-write' { return & $ok $null }
                    'lease4-get-all' {
                        $found = @($script:TestKea.Leases | Where-Object { $_['subnet-id'] -in @($Arguments['subnets']) })
                        if (-not $found.Count) {
                            if ($AllowEmpty) { return @{ Result = 3; Text = '0 IPv4 lease(s) found.'; Arguments = @{ leases = @() } } }
                            throw "Kea $($DhcpServer.Uri) refuses lease4-get-all: none"
                        }
                        return & $ok @{ leases = $found }
                    }
                    'lease4-del' {
                        $found = @($script:TestKea.Leases | Where-Object { $_['ip-address'] -eq $Arguments['ip-address'] })
                        if (-not $found.Count) { throw "Kea $($DhcpServer.Uri) refuses lease4-del: IPv4 lease not found." }
                        $null = $script:TestKea.Leases.Remove($found[0])
                        return & $ok $null
                    }
                    default { throw "Kea $($DhcpServer.Uri) does not know the command ${Command}" }
                }
            }
            $Scope = $Kea | Get-OADUCDhcpScope 192.168.250.0
        }

        It 'Reads its subnets as scopes: their pools as a range and exclusions, those of its shared networks' {
            $Kea.Version | Should -Be 'Kea 2.6.3'
            $Scopes = @($Kea | Get-OADUCDhcpScope)
            $Scopes.ScopeId | Should -Be @('10.20.0.0', '192.168.250.0')
            $Scope.Name | Should -Be 'OADUC Tests'
            $Scope.Description | Should -Be 'The test subnet'
            $Scope.SubnetId | Should -Be 1
            $Scope.StartRange | Should -Be '192.168.250.100'
            $Scope.EndRange | Should -Be '192.168.250.200'
            "$($Scope.Exclusions)" | Should -Be '192.168.250.150 - 192.168.250.159'
            $Scope.LeaseDuration | Should -Be ([timespan]::FromHours(8))
            $Scopes[0].SubnetMask | Should -Be '255.255.0.0'
            $Scopes[0].StartRange | Should -Be '10.20.1.0'
            $Scopes[0].EndRange | Should -Be '10.20.1.255'
            $Scopes[0].LeaseDuration | Should -Be ([timespan]::FromHours(1))
        }

        It 'Reads its reservations, leases and options' {
            $Reservation = $Scope | Get-OADUCDhcpReservation
            $Reservation.IPAddress | Should -Be '192.168.250.110'
            $Reservation.ClientId | Should -Be '00-15-5d-00-fa-10'
            $Reservation.Name | Should -Be 'oaduc-test-reservation'
            $Leases = @($Scope | Get-OADUCDhcpLease)
            $Leases.IPAddress | Should -Be @('192.168.250.110', '192.168.250.120', '192.168.250.121', '192.168.250.122')
            $Leases.State | Should -Be @('Reserved', 'Active', 'Declined', 'Expired')
            ($Kea | Get-OADUCDhcpOption).Value | Should -Be @('192.168.250.1', '192.168.250.2')
            ($Scope | Get-OADUCDhcpOption).OptionId | Should -Be 3
            @(Get-OADUCDhcpScope -DhcpServer $Kea 10.20.0.0 | Get-OADUCDhcpLease).Count | Should -Be 0
        }

        It 'Changes the exclusions of a scope as pools Kea reads, one pool by part of its range' {
            $Changed = $Scope | Set-OADUCDhcpScope -Exclusion 192.168.250.150-192.168.250.159, 192.168.250.180-192.168.250.181 -Description 'OADUC test' -PassThru
            "$($Changed.Exclusions)" | Should -Be '192.168.250.150 - 192.168.250.159 192.168.250.180 - 192.168.250.181'
            $Subnet = Get-TestKeaSubnet
            @($Subnet['pools'] | ForEach-Object { $_['pool'] }) | Should -Be @('192.168.250.100 - 192.168.250.149', '192.168.250.160 - 192.168.250.179', '192.168.250.182 - 192.168.250.200')
            $Subnet['user-context']['comment'] | Should -Be 'OADUC test'
            $Subnet['user-context']['name'] | Should -Be 'OADUC Tests'
            $Subnet['reservations'].Count | Should -Be 1
            $script:TestKea.Commands | Should -Contain 'config-test'
            $script:TestKea.Commands | Should -Contain 'config-write'
        }

        It 'Changes the lease duration of a scope, its bounds following it when it has none of its own' {
            $null = $Scope | Set-OADUCDhcpScope -LeaseDuration 2.00:00:00
            $Subnet = Get-TestKeaSubnet
            @($Subnet['valid-lifetime'], $Subnet['min-valid-lifetime'], $Subnet['max-valid-lifetime']) | Should -Be @(172800, 172800, 172800)
            $null = $Kea | Get-OADUCDhcpScope 192.168.250.0 | Set-OADUCDhcpScope -LeaseDuration 08:00:00
            $Subnet = Get-TestKeaSubnet
            @($Subnet['valid-lifetime'], $Subnet['min-valid-lifetime'], $Subnet['max-valid-lifetime']) | Should -Be @(28800, 28800, 28800)
        }

        It 'Widens the bounds of its own a lease duration is out of' {
            $Configuration = Get-TestKeaConfiguration
            $Configuration['subnet4'][0]['min-valid-lifetime'] = 3600
            $Configuration['subnet4'][0]['max-valid-lifetime'] = 86400
            $script:TestKea.Configuration = ConvertTo-Json -InputObject $Configuration -Depth 100
            $null = $Kea | Get-OADUCDhcpScope 192.168.250.0 | Set-OADUCDhcpScope -LeaseDuration 2.00:00:00
            $Subnet = Get-TestKeaSubnet
            @($Subnet['valid-lifetime'], $Subnet['min-valid-lifetime'], $Subnet['max-valid-lifetime']) | Should -Be @(172800, 3600, 172800)
            $null = $Kea | Get-OADUCDhcpScope 192.168.250.0 | Set-OADUCDhcpScope -LeaseDuration 00:30:00
            $Subnet = Get-TestKeaSubnet
            @($Subnet['valid-lifetime'], $Subnet['min-valid-lifetime'], $Subnet['max-valid-lifetime']) | Should -Be @(1800, 1800, 172800)
        }

        It 'Creates a subnet with the next id, an integer, and deletes it' {
            $New = $Kea | New-OADUCDhcpScope -ScopeId 192.168.251.0 -PrefixLength 24 -StartRange 192.168.251.10 -EndRange 192.168.251.20 -Exclusion 192.168.251.15 -Name 'OADUC Tests 2' -Description 'Second' -LeaseDuration 04:00:00
            $New.SubnetId | Should -Be 6
            $New.Name | Should -Be 'OADUC Tests 2'
            $New.Description | Should -Be 'Second'
            "$($New.Exclusions)" | Should -Be '192.168.251.15 - 192.168.251.15'
            $New.LeaseDuration | Should -Be ([timespan]::FromHours(4))
            $script:TestKea.Written[-1] | Should -Match '"id":6[,}]'
            $New | Remove-OADUCDhcpScope -Confirm:$false
            @($Kea | Get-OADUCDhcpScope).ScopeId | Should -Be @('10.20.0.0', '192.168.250.0')
            { $Kea | New-OADUCDhcpScope -ScopeId 192.168.250.0 -PrefixLength 24 -StartRange 192.168.250.10 -EndRange 192.168.250.20 -ErrorAction Stop } | Should -Throw '*has the scope 192.168.250.0 already*'
        }

        It 'Refuses what Kea does not do: an inactive subnet, a pool of its own settings' {
            { $Scope | Set-OADUCDhcpScope -State Inactive -ErrorAction Stop } | Should -Throw '*always active*'
            $Configuration = Get-TestKeaConfiguration
            $Configuration['subnet4'][0]['pools'][0]['client-class'] = 'printers'
            $script:TestKea.Configuration = ConvertTo-Json -InputObject $Configuration -Depth 100
            { $Kea | Get-OADUCDhcpScope 192.168.250.0 | Set-OADUCDhcpScope -Exclusion @() -ErrorAction Stop } | Should -Throw '*has its own settings (client-class)*'
            $script:TestKea.Written.Count | Should -Be 0
        }

        It 'Refuses a change when another changed the configuration meanwhile' {
            $script:TestKea.ChangeMeanwhile = $true
            { $Scope | Set-OADUCDhcpScope -Name 'Other' -ErrorAction Stop } | Should -Throw '*changed meanwhile*'
            $script:TestKea.Written.Count | Should -Be 0
        }

        It 'Adds, changes and deletes a reservation, its options kept' {
            $Added = $Scope | Add-OADUCDhcpReservation -IPAddress 192.168.250.111 -ClientId 00-15-5d-00-fa-11 -Name oaduc-r2 -Description 'Second'
            $Added.Description | Should -Be 'Second'
            (Get-TestKeaSubnet)['reservations'][-1]['hw-address'] | Should -Be '00:15:5d:00:fa:11'
            $Added | Set-OADUCDhcpOption -OptionId 15 -Value r2.oaduc-tests.lab
            $Moved = $Added | Set-OADUCDhcpReservation -IPAddress 192.168.250.112 -Name oaduc-r3 -PassThru
            $Moved.IPAddress | Should -Be '192.168.250.112'
            ($Moved | Get-OADUCDhcpOption).Value | Should -Be @('r2.oaduc-tests.lab')
            { $Scope | Add-OADUCDhcpReservation -IPAddress 192.168.250.113 -ClientId 00-15-5d-00-fa-11 -ErrorAction Stop } | Should -Throw '*has a reservation already*'
            { $Scope | Add-OADUCDhcpReservation -IPAddress 192.168.250.113 -ClientId 00-15-5d-00-fa-13 -Type Both -ErrorAction Stop } | Should -Throw '*DHCP clients only*'
            $Moved | Remove-OADUCDhcpReservation -Confirm:$false
            @($Scope | Get-OADUCDhcpReservation).IPAddress | Should -Be @('192.168.250.110')
        }

        It 'Sets and deletes options, refuses the option 51 and an option it does not name' {
            $null = $Scope | Set-OADUCDhcpOption -OptionId 6 -Value 192.168.250.1, 192.168.250.2
            ((Get-TestKeaSubnet)['option-data'] | Where-Object { $_['name'] -eq 'domain-name-servers' })['data'] | Should -Be '192.168.250.1, 192.168.250.2'
            $Scope | Get-OADUCDhcpOption -OptionId 6 | Remove-OADUCDhcpOption -Confirm:$false
            @((Get-TestKeaSubnet)['option-data']).Count | Should -Be 1
            { $Scope | Set-OADUCDhcpOption -OptionId 252 -Value 'http://wpad/wpad.dat' -ErrorAction Stop } | Should -Throw '*does not name the option 252*'
            { $Kea | Get-OADUCDhcpOption -OptionId 6 | Remove-OADUCDhcpOption -WhatIf } | Should -Not -Throw
            @((Get-TestKeaConfiguration)['option-data']).Count | Should -Be 1
        }

        It 'Deletes a lease (lease4-del), not a reservation no client holds' {
            $Scope | Get-OADUCDhcpLease | Where-Object IPAddress -EQ 192.168.250.120 | Remove-OADUCDhcpLease -Confirm:$false
            $script:TestKea.Leases.Count | Should -Be 2
            { $Scope | Get-OADUCDhcpLease -State Reserved | Remove-OADUCDhcpLease -Confirm:$false -ErrorAction Stop } | Should -Throw '*delete the reservation*'
        }
    }

    Describe 'ISC dhcpd: dhcpd.conf, dhcpd.leases and OMAPI' {
        BeforeEach {
            $ConfigurationPath = Join-Path $TestDrive 'dhcpd.conf'
            $LeasesPath = Join-Path $TestDrive 'dhcpd.leases'
            [System.IO.File]::WriteAllText($ConfigurationPath, $IscConfiguration)
            [System.IO.File]::WriteAllText($LeasesPath, $IscLeases)
            $Secret = 'c2VjcmV0LW9mLW9hZHVjLXRlc3Rz'
            $Omapi = [OADUCTestOmapiServer]::new('omapi_key', [System.Convert]::FromBase64String($Secret), $LeasesPath, [string[]]@('printer1', 'omapi1'), [string[]]@('192.168.252.120', '192.168.253.60'))
            $Key = [pscredential]::new('omapi_key', (ConvertTo-SecureString -String $Secret -AsPlainText -Force))
            $Isc = Get-OADUCDhcpServer -OmapiHost 127.0.0.1 -OmapiPort $Omapi.Port -OmapiKey $Key -ConfigurationPath $ConfigurationPath -LeasesPath $LeasesPath
            $Scope = $Isc | Get-OADUCDhcpScope 192.168.252.0
        }
        AfterEach { $Omapi.Dispose() }

        It 'Reads the words, strings and blocks of its files, comments left out' {
            $Statements = ConvertFrom-OADUCIscText -Text "# a comment`nhost a { option domain-name `"a b`"; } # after`nrange 10.0.0.1 10.0.0.9;"
            $Statements.Count | Should -Be 2
            $Statements[0].Words | Should -Be @('host', 'a')
            $Statements[0].Comment | Should -Be 'a comment'
            $Statements[0].Block[0].Words | Should -Be @('option', 'domain-name', 'a b')
            $Statements[1].Words | Should -Be @('range', '10.0.0.1', '10.0.0.9')
        }

        It 'Reads its subnets as scopes: their ranges, the comment before them as their name, their lease time' {
            $Scopes = @($Isc | Get-OADUCDhcpScope)
            $Scopes.ScopeId | Should -Be @('192.168.252.0', '192.168.253.0')
            $Isc.Version | Should -Be 'ISC dhcpd'
            $Scope.Name | Should -Be 'Workstations'
            $Scope.PrefixLength | Should -Be 24
            $Scope.StartRange | Should -Be '192.168.252.100'
            $Scope.EndRange | Should -Be '192.168.252.200'
            "$($Scope.Exclusions)" | Should -Be '192.168.252.150 - 192.168.252.159'
            $Scope.LeaseDuration | Should -Be ([timespan]::FromHours(2))
            $Scopes[1].Name | Should -Be 'Guests'
            $Scopes[1].StartRange | Should -Be '192.168.253.50'
            $Scopes[1].LeaseDuration | Should -Be ([timespan]::FromHours(1))
        }

        It 'Reads its reservations: the hosts of dhcpd.conf, those OMAPI made or deleted in dhcpd.leases' {
            $Reservations = @($Scope | Get-OADUCDhcpReservation)
            $Reservations.IPAddress | Should -Be @('192.168.252.110', '192.168.252.130')
            $Reservations.Name | Should -Be @('printer1', 'omapi1')
            $Reservations.ClientId | Should -Be @('00-15-5d-00-fc-10', '00-15-5d-00-fc-30')
            $Reservations.Description | Should -Be @('dhcpd.conf', 'OMAPI')
        }

        It 'Reads its leases: the last record of an address wins, free ones left out, its reservations no client holds' {
            $Leases = @($Scope | Get-OADUCDhcpLease)
            $Leases.IPAddress | Should -Be @('192.168.252.110', '192.168.252.120', '192.168.252.121', '192.168.252.122', '192.168.252.124', '192.168.252.130')
            $Leases.State | Should -Be @('Reserved', 'Active', 'Expired', 'Declined', 'Expired', 'Reserved')
            $Active = $Leases[1]
            $Active.HostName | Should -Be 'pc-120'
            $Active.ClientId | Should -Be '00-15-5d-00-fc-20'
            $Active.Expires | Should -Be ([datetime]::new(2099, 12, 4, 10, 0, 0, [System.DateTimeKind]::Utc).ToLocalTime())
            $Leases[3].Expires | Should -BeNullOrEmpty
            ConvertFrom-OADUCIscTime -Words @('epoch', '4102444800') | Should -Be ([datetime]::new(2100, 1, 1, 0, 0, 0, [System.DateTimeKind]::Utc).ToLocalTime())
        }

        It 'Reads its options: of the server, of a subnet, of a host' {
            $Server = @($Isc | Get-OADUCDhcpOption)
            $Server.OptionId | Should -Be @(6, 15)
            ($Server | Where-Object OptionId -EQ 6).Value | Should -Be @('192.168.252.1', '192.168.252.2')
            ($Server | Where-Object OptionId -EQ 15).Value | Should -Be @('oaduc-tests.lab')
            ($Scope | Get-OADUCDhcpOption).OptionId | Should -Be @(3)
            $Host12 = $Scope | Get-OADUCDhcpReservation 192.168.252.110 | Get-OADUCDhcpOption
            $Host12.OptionId | Should -Be 12
            $Host12.Value | Should -Be @('printer1')
        }

        It 'Encodes the numbers and values of OMAPI in the order of the network' {
            (ConvertTo-OADUCOmapiNumber -Value 100) | Should -Be @(0, 0, 0, 100)
            (ConvertTo-OADUCOmapiNumber -Value 3232299520) | Should -Be @(192, 168, 250, 0)
            (ConvertTo-OADUCOmapiNumber -Value 0xC0A8FA00) | Should -Be @(192, 168, 250, 0)
            (ConvertTo-OADUCOmapiNumber -Value -1 -Size 2) | Should -Be @(255, 255)
            (ConvertTo-OADUCOmapiNumber -Value 24 -Size 2) | Should -Be @(0, 24)
            ConvertFrom-OADUCOmapiNumber -Bytes ([byte[]]@(9, 192, 168, 250, 0)) -Offset 1 | Should -Be 3232299520
            ConvertFrom-OADUCOmapiNumber -Bytes ([byte[]]@(1)) | Should -Be 0
            $Values = ConvertTo-OADUCOmapiValueList -Values ([ordered]@{ type = 'host'; create = [int]1; 'ip-address' = [byte[]]@(192, 168, 252, 131) })
            $Values | Should -Be @(0, 4, 116, 121, 112, 101, 0, 0, 0, 4, 104, 111, 115, 116, 0, 6, 99, 114, 101, 97, 116, 101, 0, 0, 0, 4, 0, 0, 0, 1, 0, 10, 105, 112, 45, 97, 100, 100, 114, 101, 115, 115, 0, 0, 0, 4, 192, 168, 252, 131, 0, 0)
        }

        It 'Adds, changes and deletes a reservation over OMAPI, its messages signed with the key' {
            $Added = $Scope | Add-OADUCDhcpReservation -IPAddress 192.168.252.131 -ClientId 00:15:5D:00:FC:31 -Name omapi2
            $Added.Description | Should -Be 'OMAPI'
            $Added.ClientId | Should -Be '00-15-5d-00-fc-31'
            $Omapi.Log() | Should -Contain 'hello 100 24'
            $Omapi.Log() | Should -Contain 'created omapi2 00:15:5d:00:fc:31 192.168.252.131 type 1'
            @($Omapi.Log() | Where-Object { $_ -like 'operation * signed False' -and $_ -notlike '* authenticator *' }).Count | Should -Be 0
            $Moved = $Added | Set-OADUCDhcpReservation -IPAddress 192.168.252.132 -PassThru
            $Moved.IPAddress | Should -Be '192.168.252.132'
            $Omapi.Log() | Should -Contain 'deleted omapi2'
            $Moved | Remove-OADUCDhcpReservation -Confirm:$false
            @($Scope | Get-OADUCDhcpReservation).Name | Should -Be @('printer1', 'omapi1')
            { $Scope | Add-OADUCDhcpReservation -IPAddress 192.168.252.133 -ClientId 00:15:5D:00:FC:33 -Name 'two words' -ErrorAction Stop } | Should -Throw '*is a word*'
            { $Scope | Add-OADUCDhcpReservation -IPAddress 192.168.252.133 -ClientId 00:15:5D:00:FC:33 -Name printer1 -ErrorAction Stop } | Should -Throw '*already exists*'
        }

        It 'Frees a lease over OMAPI' {
            $Scope | Get-OADUCDhcpLease | Where-Object IPAddress -EQ 192.168.252.120 | Remove-OADUCDhcpLease -Confirm:$false
            $Omapi.Log() | Should -Contain 'lease 192.168.252.120 state 1'
            @($Scope | Get-OADUCDhcpLease).IPAddress | Should -Not -Contain '192.168.252.120'
            { $Scope | Get-OADUCDhcpLease | Where-Object IPAddress -EQ 192.168.252.121 | Remove-OADUCDhcpLease -Confirm:$false -ErrorAction Stop } | Should -Throw '*not found*'
        }

        It 'Is refused with a key it does not know, or a wrong secret' {
            $Other = Get-OADUCDhcpServer -OmapiHost 127.0.0.1 -OmapiPort $Omapi.Port -OmapiKey ([pscredential]::new('other_key', (ConvertTo-SecureString -String $Secret -AsPlainText -Force))) -ConfigurationPath $ConfigurationPath -LeasesPath $LeasesPath
            { $Other | Get-OADUCDhcpScope 192.168.252.0 | Add-OADUCDhcpReservation -IPAddress 192.168.252.133 -ClientId 00:15:5D:00:FC:33 -Name omapi3 -ErrorAction Stop } | Should -Throw '*key other_key is refused: key not found*'
            $Wrong = Get-OADUCDhcpServer -OmapiHost 127.0.0.1 -OmapiPort $Omapi.Port -OmapiKey ([pscredential]::new('omapi_key', (ConvertTo-SecureString -String 'd3Jvbmc=' -AsPlainText -Force))) -ConfigurationPath $ConfigurationPath -LeasesPath $LeasesPath
            { $Wrong | Get-OADUCDhcpScope 192.168.252.0 | Add-OADUCDhcpReservation -IPAddress 192.168.252.133 -ClientId 00:15:5D:00:FC:33 -Name omapi3 -ErrorAction Stop } | Should -Throw '*invalid signature*'
            @($Scope | Get-OADUCDhcpReservation).Count | Should -Be 2
        }

        It 'Refuses to change dhcpd.conf: its scopes and options' {
            { $Isc | New-OADUCDhcpScope -ScopeId 192.168.254.0 -PrefixLength 24 -StartRange 192.168.254.10 -EndRange 192.168.254.20 -ErrorAction Stop } | Should -Throw '*cannot change its scopes*'
            { $Scope | Set-OADUCDhcpScope -Name 'Other' -ErrorAction Stop } | Should -Throw '*cannot change its scopes*'
            { $Scope | Set-OADUCDhcpOption -OptionId 6 -Value 192.168.252.1 -ErrorAction Stop } | Should -Throw '*cannot change its options*'
        }

        It 'Says what is missing: dhcpd.conf, the key' {
            $NoFile = Get-OADUCDhcpServer -OmapiHost 127.0.0.1 -OmapiPort $Omapi.Port -OmapiKey $Key -ConfigurationPath (Join-Path $TestDrive 'none.conf')
            { $NoFile | Get-OADUCDhcpScope -ErrorAction Stop } | Should -Throw '*cannot be read*'
            $NoKey = Get-OADUCDhcpServer -OmapiHost 127.0.0.1 -OmapiPort $Omapi.Port -ConfigurationPath $ConfigurationPath -LeasesPath $LeasesPath
            { $NoKey | Get-OADUCDhcpScope 192.168.252.0 | Get-OADUCDhcpLease -State Active | Select-Object -First 1 | Remove-OADUCDhcpLease -Confirm:$false -ErrorAction Stop } | Should -Throw '*needs its key*'
        }
    }

    Describe 'DHCP servers of the configuration of a domain' {
        BeforeEach {
            $Directory = Import-OADUCDirectory -Path $SamplePath
            Use-OADUCDomainConfiguration -Directory $Directory -Force
        }
        AfterAll { Use-OADUCDomainConfiguration -Directory $null }

        It 'Checks the entries of Dhcp.Servers' {
            @(Test-OADUCDhcpServerData -Server @(@{ Name = 'kea1'; Kind = 'Kea'; Uri = 'http://kea1:8000/' }, @{ Name = 'isc1'; Kind = 'Isc'; Host = 'isc1'; Port = 7911; ConfigurationPath = '\\isc1\dhcp\dhcpd.conf' })).Count | Should -Be 0
            $Problems = @(Test-OADUCDhcpServerData -Server @(
                    @{ Name = 'kea1'; Kind = 'Kea'; Uri = 'kea1:8000' }
                    @{ Name = 'KEA1'; Kind = 'Kea'; Uri = 'http://kea1:8000/'; Password = 'x' }
                    @{ Name = 'isc1'; Kind = 'Isc'; Port = 70000 }
                    @{ Name = 'win1'; Kind = 'Windows' }
                    'text'
                ))
            $Problems | Should -Contain "The DHCP server 'kea1' of Dhcp.Servers needs the Uri of the API of Kea (http://dhcp1.contoso.com:8000/)."
            $Problems | Should -Contain "The DHCP server 'KEA1' of Dhcp.Servers is there twice."
            ($Problems -join ' ') | Should -BeLike '*has the setting Password, which OADUC does not know*never a secret*'
            ($Problems -join ' ') | Should -BeLike '*needs the Host of OMAPI*'
            ($Problems -join ' ') | Should -BeLike '*a Port from 1 to 65535*'
            ($Problems -join ' ') | Should -BeLike '*needs the ConfigurationPath*'
            ($Problems -join ' ') | Should -BeLike "*'win1'*has a Kind Kea or Isc*"
            ($Problems -join ' ') | Should -BeLike '*holds a table for each server*'
        }

        It 'Registers and unregisters a Kea and an ISC dhcpd server, without their secrets' {
            Register-OADUCDhcpServer -Directory $Directory -Name 'Kea lab' -KeaUri http://10.0.0.51:8000/ -UserName kea-api
            Register-OADUCDhcpServer -Directory $Directory -Name 'ISC lab' -OmapiHost 10.0.0.52 -ConfigurationPath '\\isc\dhcp\dhcpd.conf' -LeasesPath '\\isc\dhcp\dhcpd.leases'
            $Entries = @((Get-OADUCConfigurationData).Dhcp.Servers)
            $Entries.Name | Should -Be @('Kea lab', 'ISC lab')
            $Entries[0]['Uri'] | Should -Be 'http://10.0.0.51:8000/'
            $Entries[0]['UserName'] | Should -Be 'kea-api'
            $Entries[1]['Port'] | Should -Be 7911
            $Entries[1]['KeyName'] | Should -Be 'omapi_key'
            $Text = [System.Text.Encoding]::UTF8.GetString($Directory.ReadConfigurationFile())
            $Text | Should -Not -BeLike '*Password*'
            Register-OADUCDhcpServer -Directory $Directory -Name 'Kea lab' -KeaUri http://10.0.0.51:8001/
            @((Get-OADUCConfigurationData).Dhcp.Servers).Count | Should -Be 2
            (@((Get-OADUCConfigurationData).Dhcp.Servers) | Where-Object { $_['Name'] -eq 'Kea lab' })['Uri'] | Should -Be 'http://10.0.0.51:8001/'
            { Register-OADUCDhcpServer -Directory $Directory -Name 'Bad' -KeaUri 'ftp://kea/' -ErrorAction Stop } | Should -Throw '*needs the Uri*'
            Unregister-OADUCDhcpServer -Directory $Directory -Name 'Kea lab' -Confirm:$false
            @((Get-OADUCConfigurationData).Dhcp.Servers).Name | Should -Be @('ISC lab')
            { Unregister-OADUCDhcpServer -Directory $Directory -Name 'None' -Confirm:$false -ErrorAction Stop } | Should -Throw
        }

        It 'Makes a server of an entry, its secret kept for the session' {
            $Credential = [pscredential]::new('kea-api', (ConvertTo-SecureString -String 'x' -AsPlainText -Force))
            $Kea = New-OADUCDhcpServerFromEntry -Entry @{ Name = 'Kea test'; Kind = 'Kea'; Uri = 'http://kea.test:8000/'; UserName = 'kea-api' } -Directory $Directory -Credential $Credential
            $Kea.Name | Should -Be 'Kea test'
            $Kea.Uri | Should -Be 'http://kea.test:8000/'
            (New-OADUCDhcpServerFromEntry -Entry @{ Name = 'Kea test'; Kind = 'Kea'; Uri = 'http://kea.test:8000/' } -Directory $Directory).Credential.UserName | Should -Be 'kea-api'
            $Isc = New-OADUCDhcpServerFromEntry -Entry @{ Name = 'ISC test'; Kind = 'Isc'; Host = 'isc.test'; ConfigurationPath = 'dhcpd.conf' } -Directory $Directory
            $Isc.OmapiPort | Should -Be 7911
            $Isc.ReadOnlyParts | Should -Be @('Scopes', 'Options')
        }
    }

    Describe 'MS-DHCPM over RPC, the requests and answers of OADUC (Linux)' {
        BeforeAll {
            Initialize-OADUCDhcpApi
            $Subnet = ConvertTo-OADUCDhcpAddressNumber -Address '192.168.250.0'
            $Mask = ConvertTo-OADUCDhcpAddressNumber -Address '255.255.255.0'
            function ConvertTo-TestNumber { param($Address) ConvertTo-OADUCDhcpAddressNumber -Address $Address }

            # The client of RPC of OADUC with a transport that writes down the requests (interface/opnum
            # and the stub in hexadecimal) and gives the answers (the stubs a writer of NDR made) by
            # interface/opnum.
            function New-TestRpc {
                param([hashtable]$Answers, [System.Collections.Generic.List[string]]$Requests)
                $transport = {
                    param($Interface, $Opnum, $Stub)
                    $Requests.Add("$Interface/$Opnum $([System.BitConverter]::ToString($Stub))")
                    $answer = $Answers["$Interface/$Opnum"]
                    if ($answer -is [OADUCNdrWriter]) { $answer = $answer.ToArray() }
                    , [byte[]]$answer
                }.GetNewClosure()
                [OADUCDhcpRpc]::new('dhcp1', [Func[int, int, byte[], byte[]]]$transport)
            }

            # The answer of a call that gives only its status.
            function New-TestStatus { param([uint32]$Code = 0) $w = [OADUCNdrWriter]::new(); $w.U32($Code); , $w }
        }

        AfterAll {
            foreach ($helper in @($script:OADUCDhcpRpcHelpers.Values)) { $helper.Dispose() }
            $script:OADUCDhcpRpcHelpers.Clear()
        }

        It 'Encodes the requests as MIDL marshals them: scopes, ranges, reservations, leases, options' {
            $requests = [System.Collections.Generic.List[string]]::new()
            $answers = @{}
            foreach ($key in '1/7', '1/12', '1/15', '1/19', '2/37', '2/39') { $answers[$key] = New-TestStatus }
            $answers['1/28'] = [OADUCNdrWriter]::new()
            $answers['1/28'].U32(10); $answers['1/28'].U32(0); $answers['1/28'].U32(0)
            $rpc = New-TestRpc -Answers $answers -Requests $requests

            $rpc.GetVersion() | Should -Be '10.0'
            $rpc.DeleteSubnet($Subnet, $true)
            $rpc.ChangeRange($Subnet, (ConvertTo-TestNumber 192.168.250.150), (ConvertTo-TestNumber 192.168.250.159), $true, $true)
            $rpc.ChangeRange($Subnet, (ConvertTo-TestNumber 192.168.250.100), (ConvertTo-TestNumber 192.168.250.200), $false, $false)
            $rpc.ChangeReservation($Subnet, (ConvertTo-TestNumber 192.168.250.110), [byte[]](0x00, 0x15, 0x5d, 0x00, 0xfa, 0x10), [byte]1, $true)
            $rpc.SetOptionValue(15, 3, $Subnet, (ConvertTo-TestNumber 192.168.250.110), 5, [string[]]@('a.lab'))
            $rpc.SetOptionValue(46, 1, 0, 0, 0, [string[]]@('8', '2'))
            $rpc.RemoveOptionValue(3, 2, $Subnet, 0)
            $rpc.DeleteClient((ConvertTo-TestNumber 192.168.250.120))

            $requests | Should -Be @(
                '1/28 00-00-00-00'
                '1/7 00-00-00-00-00-FA-A8-C0-00-00'
                '2/37 00-00-00-00-00-FA-A8-C0-03-00-03-00-04-00-02-00-96-FA-A8-C0-9F-FA-A8-C0'
                '2/39 00-00-00-00-00-FA-A8-C0-00-00-00-00-04-00-02-00-64-FA-A8-C0-C8-FA-A8-C0-00-00-00-00-00-00-00-00-01-00'
                '2/37 00-00-00-00-00-FA-A8-C0-02-00-02-00-04-00-02-00-6E-FA-A8-C0-08-00-02-00-01-00-00-00-06-00-00-00-0C-00-02-00-06-00-00-00-00-15-5D-00-FA-10'
                '1/12 00-00-00-00-0F-00-00-00-03-00-03-00-6E-FA-A8-C0-00-FA-A8-C0-01-00-00-00-04-00-02-00-01-00-00-00-05-00-05-00-08-00-02-00-06-00-00-00-00-00-00-00-06-00-00-00-61-00-2E-00-6C-00-61-00-62-00-00-00'
                '1/12 00-00-00-00-2E-00-00-00-01-00-01-00-02-00-00-00-04-00-02-00-02-00-00-00-00-00-00-00-08-00-00-00-00-00-00-00-02'
                '1/15 00-00-00-00-03-00-00-00-02-00-02-00-00-FA-A8-C0'
                '1/19 00-00-00-00-00-00-00-00-78-FA-A8-C0'
            )
        }

        It 'Decodes the answers: a scope, its range, reservations, leases and options' {
            $requests = [System.Collections.Generic.List[string]]::new()
            $answers = @{}

            $w = [OADUCNdrWriter]::new()
            $w.Pointer($true); $w.U32($Subnet); $w.U32($Mask); $w.Pointer($true); $w.Pointer($true)
            $w.U32(0); $w.Pointer($false); $w.Pointer($false); $w.U16(0)
            $w.WideString('OADUC Tests'); $w.WideString('A test scope'); $w.U32(0)
            $answers['1/2'] = $w

            # The reservations (DHCP_SUBNET_ELEMENT_DATA_V5, each its DHCP_IP_RESERVATION_V4 and
            # its DHCP_CLIENT_UID after the array).
            $w = [OADUCNdrWriter]::new()
            $w.U32(0); $w.Pointer($true); $w.U32(2); $w.Pointer($true); $w.U32(2)
            $w.U16(2); $w.U16(2); $w.Pointer($true)
            $w.U16(2); $w.U16(2); $w.Pointer($true)
            $w.U32((ConvertTo-TestNumber 192.168.250.110)); $w.Pointer($true); $w.U8(1)
            $w.U32(6); $w.Pointer($true); $w.Bytes([byte[]](0x00, 0x15, 0x5d, 0x00, 0xfa, 0x10))
            $w.U32((ConvertTo-TestNumber 192.168.250.111)); $w.Pointer($true); $w.U8(3)
            $w.U32(7); $w.Pointer($true); $w.Bytes([byte[]](0x01, 0x00, 0x15, 0x5d, 0x00, 0xfa, 0x11))
            $w.U32(2); $w.U32(2); $w.U32(0)
            $answers['2/38'] = $w

            $expires = [datetime]::new(2026, 12, 10, 8, 0, 0, [System.DateTimeKind]::Utc).ToFileTimeUtc()
            $w = [OADUCNdrWriter]::new()
            $w.U32(0); $w.Pointer($true); $w.U32(1); $w.Pointer($true); $w.U32(1); $w.Pointer($true)
            $w.U32((ConvertTo-TestNumber 192.168.250.120)); $w.U32($Mask); $w.U32(6); $w.Pointer($true); $w.Pointer($true); $w.Pointer($true)
            $w.U32([uint32]($expires % 4294967296)); $w.U32([uint32][math]::Floor($expires / 4294967296))
            $w.U32(0); $w.Pointer($false); $w.Pointer($false); $w.U8(1); $w.U8(1)
            $w.Bytes([byte[]](0x00, 0x15, 0x5d, 0x00, 0xfa, 0x20)); $w.WideString('pc-120'); $w.WideString('')
            $w.U32(1); $w.U32(1); $w.U32(0)
            $answers['2/0'] = $w

            # The options: 3 (two addresses), 15 (a string after the array), 46 (two bytes, each
            # element aligned on 4).
            $w = [OADUCNdrWriter]::new()
            $w.U32(0); $w.Pointer($true); $w.U32(3); $w.Pointer($true); $w.U32(3)
            $w.U32(3); $w.U32(2); $w.Pointer($true)
            $w.U32(15); $w.U32(1); $w.Pointer($true)
            $w.U32(46); $w.U32(2); $w.Pointer($true)
            $w.U32(2); $w.U16(4); $w.U16(4); $w.U32((ConvertTo-TestNumber 192.168.250.1)); $w.U16(4); $w.U16(4); $w.U32((ConvertTo-TestNumber 192.168.250.2))
            $w.U32(1); $w.U16(5); $w.U16(5); $w.Pointer($true); $w.WideString('oaduc-tests.lab')
            $w.U32(2); $w.U16(0); $w.U16(0); $w.U8(8); $w.Align(4); $w.U16(0); $w.U16(0); $w.U8(2)
            $w.U32(3); $w.U32(3); $w.U32(0)
            $answers['1/14'] = $w
            $rpc = New-TestRpc -Answers $answers -Requests $requests

            $info = $rpc.GetSubnetInfo($Subnet)
            $info.Name | Should -Be 'OADUC Tests'
            $info.Comment | Should -Be 'A test scope'
            ConvertFrom-OADUCDhcpAddressNumber -Number $info.Mask | Should -Be '255.255.255.0'

            $reservations = $rpc.EnumReservations($Subnet)
            @($reservations | ForEach-Object { ConvertFrom-OADUCDhcpAddressNumber -Number $_.Address }) | Should -Be @('192.168.250.110', '192.168.250.111')
            @($reservations | ForEach-Object { ConvertFrom-OADUCDhcpApiClientId -Bytes $_.ClientUid }) | Should -Be @('00-15-5d-00-fa-10', '00-15-5d-00-fa-11')
            @($reservations.Types) | Should -Be @(1, 3)
            $requests[-1] | Should -Be '2/38 00-00-00-00-00-FA-A8-C0-02-00-00-00-00-00-00-00-FF-FF-FF-FF'

            $clients = $rpc.EnumClients($Subnet)
            $clients.Count | Should -Be 1
            $clients[0].Name | Should -Be 'pc-120'
            $clients[0].Comment | Should -Be ''
            $clients[0].Expires | Should -Be $expires
            ConvertFrom-OADUCDhcpApiClientId -Bytes $clients[0].HardwareAddress | Should -Be '00-15-5d-00-fa-20'

            $options = $rpc.EnumOptionValues(2, $Subnet, 0)
            @($options.Id) | Should -Be @(3, 15, 46)
            $options[0].Values | Should -Be @('192.168.250.1', '192.168.250.2')
            $options[1].Values | Should -Be @('oaduc-tests.lab')
            $options[1].Type | Should -Be 5
            $options[2].Values | Should -Be @('8', '2')
        }

        It 'Gives the errors of the server, and refuses an answer it does not read' {
            $requests = [System.Collections.Generic.List[string]]::new()
            $answers = @{}
            $w = [OADUCNdrWriter]::new()
            $w.Pointer($false); $w.U32(20005)
            $answers['1/2'] = $w
            $w = [OADUCNdrWriter]::new()
            $w.U32(0); $w.Pointer($false); $w.U32(0); $w.U32(0); $w.U32(259)
            $answers['1/3'] = $w
            $rpc = New-TestRpc -Answers $answers -Requests $requests
            { $rpc.GetSubnetInfo($Subnet) } | Should -Throw '*The scope 192.168.250.0 of dhcp1: The scope does not exist*(20005)*'
            @($rpc.EnumSubnets()).Count | Should -Be 0

            $w.U32(1); $w.U32(2); $w.U32(3)
            { $rpc.EnumSubnets() } | Should -Throw '*not as OADUC reads it*'
            $answers['1/3'] = [byte[]](0, 0, 0, 0)
            { $rpc.EnumSubnets() } | Should -Throw '*ends at 4 bytes*'
        }

        It 'Names the binding of the RPC client of Samba: the port of the server, sealed, or the one given' {
            $server = [OADUCWindowsDhcpServer]::new('dhcp1.contoso.com')
            $script:OADUCDhcpRpcPorts['dhcp1.contoso.com'] = 49836
            try { Get-OADUCDhcpRpcBinding -DhcpServer $server | Should -Be 'ncacn_ip_tcp:dhcp1.contoso.com[49836,seal]' }
            finally { $script:OADUCDhcpRpcPorts.Remove('dhcp1.contoso.com') }
            $server.RpcBinding = 'ncacn_ip_tcp:127.0.0.1[13500,seal,target_hostname=dhcp1.contoso.com]'
            Get-OADUCDhcpRpcBinding -DhcpServer $server | Should -Be $server.RpcBinding
        }

        It 'Asks the endpoint mapper the TCP port of dhcpsrv, and says when the server is not registered' {
            # The tower of dhcpsrv 1.0 over NDR 2.0, connection-oriented RPC, TCP, IP.
            $tower = '05-00-13-00-0D-98-D0-FF-6B-12-A1-10-36-98-33-46-C3-F8-74-53-2D-01-00-02-00-00-00-13-00-0D-04-5D-88-8A-EB-1C-C9-11-9F-E8-08-00-2B-10-48-60-02-00-02-00-00-00-01-00-0B-02-00-00-00-01-00-07-02-00-00-00-01-00-09-04-00-00-00-00-00'
            $towerBytes = { param([string]$Hex) , [byte[]]@($Hex -split '-' | ForEach-Object { [Convert]::ToByte($_, 16) }) }
            $holder = @{ Answer = $null; Requests = [System.Collections.Generic.List[string]]::new() }
            $transport = [Func[int, int, byte[], byte[]]]{
                param($Interface, $Opnum, $Stub)
                $holder.Requests.Add("$Interface/$Opnum $([System.BitConverter]::ToString($Stub))")
                , [byte[]]$holder.Answer.ToArray()
            }.GetNewClosure()

            # The answer: no handle, one tower, its port 49836 (C2-AC) on 172.19.0.1.
            $w = [OADUCNdrWriter]::new()
            foreach ($i in 1..5) { $w.U32(0) }
            $w.U32(1); $w.U32(4); $w.U32(0); $w.U32(1); $w.Pointer($true)
            $answered = & $towerBytes ($tower -replace '07-02-00-00-00-01-00-09-04-00-00-00-00-00$', '07-02-00-C2-AC-01-00-09-04-00-AC-13-00-01')
            $w.U32($answered.Length); $w.U32($answered.Length); $w.Raw($answered); $w.U32(0)
            $holder.Answer = $w
            [OADUCDhcpRpc]::MapTcpPort('dhcp1', $transport) | Should -Be 49836
            $holder.Requests | Should -Be @("0/3 00-00-00-00-04-00-02-00-4B-00-00-00-4B-00-00-00-$tower-00-$((@('00') * 20) -join '-')-04-00-00-00")

            # Not registered: no tower, EPT_S_NOT_REGISTERED.
            $w = [OADUCNdrWriter]::new()
            foreach ($i in 1..5) { $w.U32(0) }
            $w.U32(0); $w.U32(4); $w.U32(0); $w.U32(0); $w.U32([uint32]0x16C9A0D6)
            $holder.Answer = $w
            { [OADUCDhcpRpc]::MapTcpPort('dhcp1', $transport) } | Should -Throw '*dhcp1 is not registered with its endpoint mapper*'
        }

        It 'Sends the requests to the RPC client of Samba, which gives back what it could not do' -Skip:(-not $SambaPython) {
            $server = [OADUCWindowsDhcpServer]::new('dhcp1.contoso.com')
            $server.RpcBinding = 'ncacn_ip_tcp:127.0.0.1[1,seal]'
            { Invoke-OADUCDhcpRpc -DhcpServer $server -Operation GetVersion } | Should -Throw '*ncacn_ip_tcp:127.0.0.1`[1,seal`]*'
            # The same client of Samba, kept: it answers the next request too.
            $script:OADUCDhcpRpcHelpers['ncacn_ip_tcp:127.0.0.1[1,seal]'].HasExited | Should -BeFalse
            { Invoke-OADUCDhcpRpc -DhcpServer $server -Operation EnumSubnets } | Should -Throw '*ncacn_ip_tcp:127.0.0.1`[1,seal`]*'
            # The port given by the endpoint mapper is forgotten once the server is not reached.
            $local = [OADUCWindowsDhcpServer]::new('127.0.0.1')
            $script:OADUCDhcpRpcPorts['127.0.0.1'] = 1
            { Invoke-OADUCDhcpRpc -DhcpServer $local -Operation GetVersion } | Should -Throw '*ncacn_ip_tcp:127.0.0.1`[1,seal`]*'
            $script:OADUCDhcpRpcPorts.ContainsKey('127.0.0.1') | Should -BeFalse
        }
    }

    Describe 'Kea of the lab' -Skip:(-not $KeaUri) {
        BeforeAll {
            # Against a lab an error stops the test: its message is the one shown.
            $PSDefaultParameterValues['*-OADUCDhcp*:ErrorAction'] = 'Stop'
            $User = if ($env:OADUC_TEST_KEA_USER) { $env:OADUC_TEST_KEA_USER } else { 'kea-api' }
            $Password = [System.IO.File]::ReadAllText(($env:OADUC_TEST_KEA_PASSWORD_FILE -replace '^~', $HOME)).Trim()
            $Kea = Get-OADUCDhcpServer -KeaUri $env:OADUC_TEST_KEA_URI -KeaCredential ([pscredential]::new($User, (ConvertTo-SecureString -String $Password -AsPlainText -Force)))
            $Password = $null
        }

        It 'Reads the scope 192.168.250.0, its reservations, leases and options' {
            $Scope = $Kea | Get-OADUCDhcpScope 192.168.250.0
            $Kea.Version | Should -BeLike 'Kea *'
            $Scope.Name | Should -Be 'OADUC Tests'
            @($Scope | Get-OADUCDhcpReservation).IPAddress | Should -Contain '192.168.250.110'
            @($Scope | Get-OADUCDhcpLease).Count | Should -BeGreaterThan 0
            @($Scope | Get-OADUCDhcpOption).OptionId | Should -Contain 3
        }

        It 'Adds and deletes a reservation and an option, and puts its scope back' {
            $Scope = $Kea | Get-OADUCDhcpScope 192.168.250.0
            $Before = @($Scope.Exclusions | ForEach-Object { "$($_.StartAddress)-$($_.EndAddress)" })
            try {
                $Reservation = $Scope | Add-OADUCDhcpReservation -IPAddress 192.168.250.190 -ClientId 00-15-5d-00-fa-90 -Name oaduc-test-190
                $Reservation | Set-OADUCDhcpOption -OptionId 15 -Value test190.oaduc-tests.lab
                ($Scope | Get-OADUCDhcpReservation 192.168.250.190 | Get-OADUCDhcpOption).Value | Should -Be @('test190.oaduc-tests.lab')
                $Changed = $Kea | Get-OADUCDhcpScope 192.168.250.0 | Set-OADUCDhcpScope -Exclusion ($Before + '192.168.250.185-192.168.250.186') -PassThru
                @($Changed.Exclusions).Count | Should -Be ($Before.Count + 1)
            } finally {
                $Kea | Get-OADUCDhcpScope 192.168.250.0 | Get-OADUCDhcpReservation | Where-Object IPAddress -EQ 192.168.250.190 | Remove-OADUCDhcpReservation -Confirm:$false
                $null = $Kea | Get-OADUCDhcpScope 192.168.250.0 | Set-OADUCDhcpScope -Exclusion $Before
            }
            @($Kea | Get-OADUCDhcpScope 192.168.250.0 | Get-OADUCDhcpReservation).IPAddress | Should -Not -Contain '192.168.250.190'
        }

        It 'Creates and deletes the scope 192.168.251.0' {
            try {
                $New = $Kea | New-OADUCDhcpScope -ScopeId 192.168.251.0 -PrefixLength 24 -StartRange 192.168.251.10 -EndRange 192.168.251.20 -Name 'OADUC Tests 2'
                $New.SubnetId | Should -BeGreaterThan 1
            } finally {
                $Kea | Get-OADUCDhcpScope | Where-Object ScopeId -EQ 192.168.251.0 | Remove-OADUCDhcpScope -Confirm:$false
            }
            @($Kea | Get-OADUCDhcpScope).ScopeId | Should -Not -Contain '192.168.251.0'
        }
    }

    Describe 'DHCP server of Windows of the lab' -Skip:(-not $WindowsDhcp) {
        BeforeAll {
            # Against a lab an error stops the test: its message is the one shown.
            $PSDefaultParameterValues['*-OADUCDhcp*:ErrorAction'] = 'Stop'
            $Windows = Get-OADUCDhcpServer -ComputerName $env:OADUC_TEST_DHCP_WINDOWS
            # Linux: the binding of the RPC client of Samba, through a tunnel to the lab.
            if ($env:OADUC_TEST_DHCP_RPC_BINDING) { $Windows.RpcBinding = $env:OADUC_TEST_DHCP_RPC_BINDING }
        }

        It 'Reads the scope 192.168.250.0, its reservations, leases and options' {
            $Scope = $Windows | Get-OADUCDhcpScope 192.168.250.0
            $Windows.Version | Should -BeLike 'Windows DHCP *'
            $Scope.Name | Should -Be 'OADUC Tests'
            $Scope.StartRange | Should -Be '192.168.250.100'
            $Scope.EndRange | Should -Be '192.168.250.200'
            "$($Scope.Exclusions)" | Should -Be '192.168.250.150 - 192.168.250.159'
            @($Scope | Get-OADUCDhcpReservation).IPAddress | Should -Contain '192.168.250.110'
            @($Scope | Get-OADUCDhcpLease).IPAddress | Should -Contain '192.168.250.120'
            @($Scope | Get-OADUCDhcpOption).OptionId | Should -Contain 3
        }

        It 'Adds, changes and deletes a reservation and an option, and puts its scope back' {
            $Scope = $Windows | Get-OADUCDhcpScope 192.168.250.0
            $Before = @{ Description = $Scope.Description; LeaseDuration = $Scope.LeaseDuration; Exclusions = @($Scope.Exclusions | ForEach-Object { "$($_.StartAddress)-$($_.EndAddress)" }) }
            try {
                $Reservation = $Scope | Add-OADUCDhcpReservation -IPAddress 192.168.250.191 -ClientId 00-15-5d-00-fa-91 -Name oaduc-test-191 -Description 'OADUC test'
                $Reservation.Description | Should -Be 'OADUC test'
                $Moved = $Reservation | Set-OADUCDhcpReservation -IPAddress 192.168.250.192 -PassThru
                $Moved.IPAddress | Should -Be '192.168.250.192'
                $Moved | Set-OADUCDhcpOption -OptionId 15 -Value test192.oaduc-tests.lab
                ($Scope | Get-OADUCDhcpReservation 192.168.250.192 | Get-OADUCDhcpOption -OptionId 15).Value | Should -Be @('test192.oaduc-tests.lab')
                $Changed = $Scope | Set-OADUCDhcpScope -Description 'OADUC test' -LeaseDuration 2.00:00:00 -Exclusion ($Before.Exclusions + '192.168.250.185-192.168.250.186') -PassThru
                $Changed.LeaseDuration | Should -Be ([timespan]::FromDays(2))
                @($Changed.Exclusions).Count | Should -Be ($Before.Exclusions.Count + 1)
            } finally {
                $Windows | Get-OADUCDhcpScope 192.168.250.0 | Get-OADUCDhcpReservation | Where-Object IPAddress -In 192.168.250.191, 192.168.250.192 | Remove-OADUCDhcpReservation -Confirm:$false
                $null = $Windows | Get-OADUCDhcpScope 192.168.250.0 | Set-OADUCDhcpScope -Description $Before.Description -LeaseDuration $Before.LeaseDuration -Exclusion $Before.Exclusions
            }
            $Scope = $Windows | Get-OADUCDhcpScope 192.168.250.0
            $Scope.LeaseDuration | Should -Be $Before.LeaseDuration
            @($Scope | Get-OADUCDhcpReservation).IPAddress | Should -Not -Contain '192.168.250.192'
        }
    }

    Describe 'ISC dhcpd of the lab' -Skip:(-not $IscHost) {
        BeforeAll {
            # Against a lab an error stops the test: its message is the one shown.
            $PSDefaultParameterValues['*-OADUCDhcp*:ErrorAction'] = 'Stop'
            $Secret = [System.IO.File]::ReadAllText(($env:OADUC_TEST_ISC_KEY_FILE -replace '^~', $HOME)).Trim()
            $Key = [pscredential]::new('omapi_key', (ConvertTo-SecureString -String $Secret -AsPlainText -Force))
            $Secret = $null
            $Isc = Get-OADUCDhcpServer -OmapiHost $env:OADUC_TEST_ISC_HOST -OmapiKey $Key -ConfigurationPath $env:OADUC_TEST_ISC_CONFIGURATION -LeasesPath $env:OADUC_TEST_ISC_LEASES
        }

        It 'Adds, changes and deletes a reservation over OMAPI, and frees a lease' {
            $Scope = @($Isc | Get-OADUCDhcpScope)[0]
            $Network = $Scope.ScopeId -replace '\.0$', ''
            try {
                $Added = $Scope | Add-OADUCDhcpReservation -IPAddress "$Network.193" -ClientId 00-15-5d-00-fa-93 -Name oaduc-test-193
                $Added.Description | Should -Be 'OMAPI'
                $Moved = $Added | Set-OADUCDhcpReservation -IPAddress "$Network.194" -PassThru
                $Moved.IPAddress | Should -Be "$Network.194"
            } finally {
                $Isc | Get-OADUCDhcpScope $Scope.ScopeId | Get-OADUCDhcpReservation | Where-Object Name -EQ oaduc-test-193 | Remove-OADUCDhcpReservation -Confirm:$false
            }
            @($Isc | Get-OADUCDhcpScope $Scope.ScopeId | Get-OADUCDhcpReservation).Name | Should -Not -Contain 'oaduc-test-193'
            $Lease = @($Isc | Get-OADUCDhcpScope $Scope.ScopeId | Get-OADUCDhcpLease -State Active) | Select-Object -First 1
            if ($Lease) {
                $Lease | Remove-OADUCDhcpLease -Confirm:$false
                @($Isc | Get-OADUCDhcpScope $Scope.ScopeId | Get-OADUCDhcpLease -State Active).IPAddress | Should -Not -Contain $Lease.IPAddress
            }
        }
    }

    Describe 'Authorization of a DHCP server in the domain of the lab' -Skip:(-not $LdapServer) {
        It 'Authorizes a DHCP server and takes its authorization out' {
            $Directory = Get-OADUCDirectory -Server $env:OADUC_TEST_LDAP_SERVER
            $Name = "oaduc-test-dhcp.$($Directory.DomainName)".ToLowerInvariant()
            try {
                $Added = Add-OADUCDhcpAuthorizedServer -Directory $Directory -DnsName $Name -IPAddress 192.168.250.2 -PassThru
                $Added.DistinguishedName | Should -BeLike "CN=$Name,CN=NetServices,CN=Services,CN=Configuration,*"
                @(Get-OADUCDhcpAuthorizedServer -Directory $Directory).DnsName | Should -Contain $Name
            } finally {
                Get-OADUCDhcpAuthorizedServer -Directory $Directory | Where-Object DnsName -EQ $Name | Remove-OADUCDhcpAuthorizedServer -Directory $Directory -Confirm:$false
            }
            @(Get-OADUCDhcpAuthorizedServer -Directory $Directory).DnsName | Should -Not -Contain $Name
        }
    }
}
