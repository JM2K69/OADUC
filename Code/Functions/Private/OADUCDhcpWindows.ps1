<#
    The DHCP server of Windows Server over its own RPC ([MS-DHCPM]), with the identity of the user
    (Kerberos), as the DHCP console of Windows reads and writes it:

    - Windows: dhcpsapi.dll, the client of the system (there without the RSAT);
    - Linux: the RPC client of Samba (python3-samba), the requests encoded by OADUC
      (OADUCDhcpRpc.ps1).

    Both give the same answers (OADUCDhcpApi*): the scopes (subnets) and their info, their elements
    (the range, the exclusions, the reservations), their clients (the leases, and the names and
    descriptions of the reservations), the options of the server, of a scope, of a reservation.
    The addresses are numbers in the order of the protocol (DHCP_IP_ADDRESS: 192.168.250.0 is
    0xC0A8FA00). 64-bit processes only.
#>

$script:OADUCDhcpApiSource = @'
using System;
using System.Collections.Generic;
using System.ComponentModel;
using System.Runtime.InteropServices;
using System.Text;

public class OADUCDhcpApiSubnet { public uint Address; public uint Mask; public string Name; public string Comment; public int State; }
public class OADUCDhcpApiRange { public uint Start; public uint End; }
public class OADUCDhcpApiReservation { public uint Address; public byte[] ClientUid; public byte Types; }
public class OADUCDhcpApiClient { public uint Address; public uint Mask; public byte[] HardwareAddress; public string Name; public string Comment; public long Expires; public byte ClientType; public byte AddressState; }
public class OADUCDhcpApiOption { public uint Id; public int Type; public string[] Values; }

public class OADUCDhcpApiException : Exception {
    public uint Code;
    public OADUCDhcpApiException(uint code, string message) : base(message) { Code = code; }
}

public static class OADUCDhcpApi {
    const uint ERROR_MORE_DATA = 234, ERROR_NO_MORE_ITEMS = 259;

    [StructLayout(LayoutKind.Sequential)] struct DHCP_IP_ARRAY { public uint NumElements; public IntPtr Elements; }
    [StructLayout(LayoutKind.Sequential)] struct DHCP_HOST_INFO { public uint IpAddress; public IntPtr NetBiosName; public IntPtr HostName; }
    [StructLayout(LayoutKind.Sequential)] struct DHCP_SUBNET_INFO { public uint SubnetAddress; public uint SubnetMask; public IntPtr SubnetName; public IntPtr SubnetComment; public DHCP_HOST_INFO PrimaryHost; public int SubnetState; }
    [StructLayout(LayoutKind.Sequential)] struct DHCP_ELEMENT_ARRAY { public uint NumElements; public IntPtr Elements; }
    [StructLayout(LayoutKind.Sequential)] struct DHCP_SUBNET_ELEMENT_DATA_V5 { public int ElementType; public IntPtr Element; }
    [StructLayout(LayoutKind.Sequential)] struct DHCP_BOOTP_IP_RANGE { public uint StartAddress; public uint EndAddress; public uint BootpAllocated; public uint MaxBootpAllowed; }
    [StructLayout(LayoutKind.Sequential)] struct DHCP_IP_RANGE { public uint StartAddress; public uint EndAddress; }
    [StructLayout(LayoutKind.Sequential)] struct DHCP_BINARY_DATA { public uint DataLength; public IntPtr Data; }
    [StructLayout(LayoutKind.Sequential)] struct DHCP_IP_RESERVATION_V4 { public uint ReservedIpAddress; public IntPtr ReservedForClient; public byte bAllowedClientTypes; }
    [StructLayout(LayoutKind.Sequential)] struct DATE_TIME { public uint dwLowDateTime; public uint dwHighDateTime; }
    [StructLayout(LayoutKind.Sequential)] struct DHCP_CLIENT_INFO_V5 { public uint ClientIpAddress; public uint SubnetMask; public DHCP_BINARY_DATA ClientHardwareAddress; public IntPtr ClientName; public IntPtr ClientComment; public DATE_TIME ClientLeaseExpires; public DHCP_HOST_INFO OwnerHost; public byte bClientType; public byte AddressState; }
    [StructLayout(LayoutKind.Sequential)] struct DHCP_CLIENT_INFO_V4 { public uint ClientIpAddress; public uint SubnetMask; public DHCP_BINARY_DATA ClientHardwareAddress; public IntPtr ClientName; public IntPtr ClientComment; public DATE_TIME ClientLeaseExpires; public DHCP_HOST_INFO OwnerHost; public byte bClientType; }
    // The union of DHCP_SEARCH_INFO, of DHCP_OPTION_SCOPE_INFO and of DHCP_OPTION_DATA_ELEMENT
    // starts at 8 in a 64-bit process: the address in the low half of the first IntPtr.
    [StructLayout(LayoutKind.Sequential)] struct DHCP_SEARCH_INFO { public int SearchType; public IntPtr Union0; public IntPtr Union1; }
    [StructLayout(LayoutKind.Sequential)] struct DHCP_OPTION_SCOPE_INFO { public int ScopeType; public IntPtr Union; }
    [StructLayout(LayoutKind.Sequential)] struct DHCP_OPTION_DATA_ELEMENT { public int OptionType; public IntPtr Union0; public IntPtr Union1; }
    [StructLayout(LayoutKind.Sequential)] struct DHCP_OPTION_DATA { public uint NumElements; public IntPtr Elements; }
    [StructLayout(LayoutKind.Sequential)] struct DHCP_OPTION_VALUE { public uint OptionID; public DHCP_OPTION_DATA Value; }
    [StructLayout(LayoutKind.Sequential)] struct DHCP_OPTION { public uint OptionID; public IntPtr OptionName; public IntPtr OptionComment; public DHCP_OPTION_DATA DefaultValue; public int OptionType; }

    [DllImport("dhcpsapi.dll", CharSet = CharSet.Unicode)] static extern uint DhcpGetVersion(string server, out uint major, out uint minor);
    [DllImport("dhcpsapi.dll", CharSet = CharSet.Unicode)] static extern uint DhcpEnumSubnets(string server, ref uint resume, uint preferred, out IntPtr info, out uint read, out uint total);
    [DllImport("dhcpsapi.dll", CharSet = CharSet.Unicode)] static extern uint DhcpGetSubnetInfo(string server, uint subnet, out IntPtr info);
    [DllImport("dhcpsapi.dll", CharSet = CharSet.Unicode)] static extern uint DhcpSetSubnetInfo(string server, uint subnet, ref DHCP_SUBNET_INFO info);
    [DllImport("dhcpsapi.dll", CharSet = CharSet.Unicode)] static extern uint DhcpCreateSubnet(string server, uint subnet, ref DHCP_SUBNET_INFO info);
    [DllImport("dhcpsapi.dll", CharSet = CharSet.Unicode)] static extern uint DhcpDeleteSubnet(string server, uint subnet, int force);
    [DllImport("dhcpsapi.dll", CharSet = CharSet.Unicode)] static extern uint DhcpEnumSubnetElementsV5(string server, uint subnet, int type, ref uint resume, uint preferred, out IntPtr info, out uint read, out uint total);
    [DllImport("dhcpsapi.dll", CharSet = CharSet.Unicode)] static extern uint DhcpAddSubnetElementV5(string server, uint subnet, ref DHCP_SUBNET_ELEMENT_DATA_V5 element);
    [DllImport("dhcpsapi.dll", CharSet = CharSet.Unicode)] static extern uint DhcpRemoveSubnetElementV5(string server, uint subnet, ref DHCP_SUBNET_ELEMENT_DATA_V5 element, int force);
    [DllImport("dhcpsapi.dll", CharSet = CharSet.Unicode)] static extern uint DhcpEnumSubnetClientsV5(string server, uint subnet, ref uint resume, uint preferred, out IntPtr info, out uint read, out uint total);
    [DllImport("dhcpsapi.dll", CharSet = CharSet.Unicode)] static extern uint DhcpGetClientInfoV4(string server, ref DHCP_SEARCH_INFO search, out IntPtr info);
    [DllImport("dhcpsapi.dll", CharSet = CharSet.Unicode)] static extern uint DhcpSetClientInfoV4(string server, ref DHCP_CLIENT_INFO_V4 info);
    [DllImport("dhcpsapi.dll", CharSet = CharSet.Unicode)] static extern uint DhcpDeleteClientInfo(string server, ref DHCP_SEARCH_INFO search);
    [DllImport("dhcpsapi.dll", CharSet = CharSet.Unicode)] static extern uint DhcpEnumOptionValues(string server, ref DHCP_OPTION_SCOPE_INFO scope, ref uint resume, uint preferred, out IntPtr values, out uint read, out uint total);
    [DllImport("dhcpsapi.dll", CharSet = CharSet.Unicode)] static extern uint DhcpSetOptionValue(string server, uint option, ref DHCP_OPTION_SCOPE_INFO scope, ref DHCP_OPTION_DATA value);
    [DllImport("dhcpsapi.dll", CharSet = CharSet.Unicode)] static extern uint DhcpRemoveOptionValue(string server, uint option, ref DHCP_OPTION_SCOPE_INFO scope);
    [DllImport("dhcpsapi.dll", CharSet = CharSet.Unicode)] static extern uint DhcpGetOptionInfo(string server, uint option, out IntPtr info);
    [DllImport("dhcpsapi.dll")] static extern void DhcpRpcFreeMemory(IntPtr buffer);

    [DllImport("kernel32.dll", CharSet = CharSet.Unicode)] static extern IntPtr LoadLibraryEx(string file, IntPtr reserved, uint flags);
    [DllImport("kernel32.dll", CharSet = CharSet.Unicode)] static extern int FormatMessage(uint flags, IntPtr source, uint id, uint language, StringBuilder buffer, int size, IntPtr arguments);

    // What an error of the DHCP server says (its messages are in dhcpsapi.dll), else of the system.
    static string Message(uint code) {
        var text = new StringBuilder(1024);
        IntPtr module = LoadLibraryEx("dhcpsapi.dll", IntPtr.Zero, 0x00000002);
        int length = FormatMessage(0x00000800 | 0x00001000 | 0x00000200, module, code, 0, text, text.Capacity, IntPtr.Zero);
        if (length > 0) return text.ToString().Trim();
        return new Win32Exception((int)code).Message;
    }

    static void Check(uint code, string what) {
        if (code != 0) throw new OADUCDhcpApiException(code, what + ": " + Message(code) + " (" + code + ")");
    }

    static void Assert64() {
        if (IntPtr.Size != 8) throw new PlatformNotSupportedException("The DHCP server of Windows is read by a 64-bit PowerShell only.");
    }

    static string Text(IntPtr p) { return p == IntPtr.Zero ? "" : Marshal.PtrToStringUni(p); }

    static byte[] Bytes(DHCP_BINARY_DATA data) {
        var bytes = new byte[data.DataLength];
        if (data.DataLength > 0 && data.Data != IntPtr.Zero) Marshal.Copy(data.Data, bytes, 0, (int)data.DataLength);
        return bytes;
    }

    internal static string Address(uint a) { return (a >> 24) + "." + ((a >> 16) & 255) + "." + ((a >> 8) & 255) + "." + (a & 255); }

    internal static uint ParseAddress(string text) {
        var parts = text.Trim().Split('.');
        if (parts.Length != 4) throw new FormatException(text + " is not an IPv4 address.");
        uint value = 0;
        foreach (var part in parts) value = (value << 8) | byte.Parse(part);
        return value;
    }

    public static string GetVersion(string server) {
        Assert64();
        uint major, minor;
        Check(DhcpGetVersion(server, out major, out minor), "The version of the DHCP server " + server);
        return major + "." + minor;
    }

    public static uint[] EnumSubnets(string server) {
        Assert64();
        var found = new List<uint>();
        uint resume = 0;
        while (true) {
            IntPtr info; uint read, total;
            uint code = DhcpEnumSubnets(server, ref resume, 0xFFFFFFFF, out info, out read, out total);
            if (code == ERROR_NO_MORE_ITEMS) break;
            if (code != 0 && code != ERROR_MORE_DATA) Check(code, "The scopes of " + server);
            if (info != IntPtr.Zero) {
                var array = (DHCP_IP_ARRAY)Marshal.PtrToStructure(info, typeof(DHCP_IP_ARRAY));
                for (int i = 0; i < array.NumElements; i++) found.Add((uint)Marshal.ReadInt32(array.Elements, i * 4));
                DhcpRpcFreeMemory(info);
            }
            if (code == 0) break;
        }
        return found.ToArray();
    }

    public static OADUCDhcpApiSubnet GetSubnetInfo(string server, uint subnet) {
        Assert64();
        IntPtr info;
        Check(DhcpGetSubnetInfo(server, subnet, out info), "The scope " + Address(subnet) + " of " + server);
        try {
            var s = (DHCP_SUBNET_INFO)Marshal.PtrToStructure(info, typeof(DHCP_SUBNET_INFO));
            return new OADUCDhcpApiSubnet { Address = s.SubnetAddress, Mask = s.SubnetMask, Name = Text(s.SubnetName), Comment = Text(s.SubnetComment), State = s.SubnetState };
        } finally { DhcpRpcFreeMemory(info); }
    }

    // Creates a scope ($create), or changes its name, description and state: the rest of its info
    // (its primary host) kept.
    public static void SetSubnetInfo(string server, uint subnet, uint mask, string name, string comment, int state, bool create) {
        Assert64();
        var s = new DHCP_SUBNET_INFO { SubnetAddress = subnet, SubnetMask = mask, SubnetState = state };
        IntPtr existing = IntPtr.Zero;
        if (!create) {
            Check(DhcpGetSubnetInfo(server, subnet, out existing), "The scope " + Address(subnet) + " of " + server);
            var old = (DHCP_SUBNET_INFO)Marshal.PtrToStructure(existing, typeof(DHCP_SUBNET_INFO));
            s.SubnetMask = old.SubnetMask;
            s.PrimaryHost = old.PrimaryHost;
        }
        s.SubnetName = Marshal.StringToHGlobalUni(name ?? "");
        s.SubnetComment = Marshal.StringToHGlobalUni(comment ?? "");
        try {
            if (create) Check(DhcpCreateSubnet(server, subnet, ref s), "Creating the scope " + Address(subnet) + " on " + server);
            else Check(DhcpSetSubnetInfo(server, subnet, ref s), "Changing the scope " + Address(subnet) + " on " + server);
        } finally {
            Marshal.FreeHGlobal(s.SubnetName);
            Marshal.FreeHGlobal(s.SubnetComment);
            if (existing != IntPtr.Zero) DhcpRpcFreeMemory(existing);
        }
    }

    public static void DeleteSubnet(string server, uint subnet, bool force) {
        Assert64();
        Check(DhcpDeleteSubnet(server, subnet, force ? 0 : 1), "Deleting the scope " + Address(subnet) + " on " + server);
    }

    // The elements of a scope of a type: 0 its ranges, 2 its reservations, 3 its exclusions.
    static List<DHCP_SUBNET_ELEMENT_DATA_V5> EnumElements(string server, uint subnet, int type, List<IntPtr> buffers) {
        var found = new List<DHCP_SUBNET_ELEMENT_DATA_V5>();
        uint resume = 0;
        int size = Marshal.SizeOf(typeof(DHCP_SUBNET_ELEMENT_DATA_V5));
        while (true) {
            IntPtr info; uint read, total;
            uint code = DhcpEnumSubnetElementsV5(server, subnet, type, ref resume, 0xFFFFFFFF, out info, out read, out total);
            if (code == ERROR_NO_MORE_ITEMS) break;
            if (code != 0 && code != ERROR_MORE_DATA) Check(code, "The elements of the scope " + Address(subnet) + " of " + server);
            if (info != IntPtr.Zero) {
                buffers.Add(info);
                var array = (DHCP_ELEMENT_ARRAY)Marshal.PtrToStructure(info, typeof(DHCP_ELEMENT_ARRAY));
                for (int i = 0; i < array.NumElements; i++) found.Add((DHCP_SUBNET_ELEMENT_DATA_V5)Marshal.PtrToStructure(array.Elements + i * size, typeof(DHCP_SUBNET_ELEMENT_DATA_V5)));
            }
            if (code == 0) break;
        }
        return found;
    }

    public static OADUCDhcpApiRange[] EnumRanges(string server, uint subnet, bool exclusions) {
        Assert64();
        var buffers = new List<IntPtr>();
        try {
            var found = new List<OADUCDhcpApiRange>();
            foreach (var element in EnumElements(server, subnet, exclusions ? 3 : 0, buffers)) {
                if (element.Element == IntPtr.Zero) continue;
                var range = (DHCP_IP_RANGE)Marshal.PtrToStructure(element.Element, typeof(DHCP_IP_RANGE));
                found.Add(new OADUCDhcpApiRange { Start = range.StartAddress, End = range.EndAddress });
            }
            return found.ToArray();
        } finally { foreach (var b in buffers) DhcpRpcFreeMemory(b); }
    }

    public static OADUCDhcpApiReservation[] EnumReservations(string server, uint subnet) {
        Assert64();
        var buffers = new List<IntPtr>();
        try {
            var found = new List<OADUCDhcpApiReservation>();
            foreach (var element in EnumElements(server, subnet, 2, buffers)) {
                if (element.Element == IntPtr.Zero) continue;
                var r = (DHCP_IP_RESERVATION_V4)Marshal.PtrToStructure(element.Element, typeof(DHCP_IP_RESERVATION_V4));
                byte[] uid = new byte[0];
                if (r.ReservedForClient != IntPtr.Zero) uid = Bytes((DHCP_BINARY_DATA)Marshal.PtrToStructure(r.ReservedForClient, typeof(DHCP_BINARY_DATA)));
                found.Add(new OADUCDhcpApiReservation { Address = r.ReservedIpAddress, ClientUid = uid, Types = r.bAllowedClientTypes });
            }
            return found.ToArray();
        } finally { foreach (var b in buffers) DhcpRpcFreeMemory(b); }
    }

    // Adds ($add) or removes an element of a scope: its range (DHCP only), an exclusion, a
    // reservation.
    static void ChangeElement(string server, uint subnet, int type, IntPtr element, bool add, string what) {
        var data = new DHCP_SUBNET_ELEMENT_DATA_V5 { ElementType = type, Element = element };
        if (add) Check(DhcpAddSubnetElementV5(server, subnet, ref data), what + " on " + server);
        else Check(DhcpRemoveSubnetElementV5(server, subnet, ref data, 1), what + " on " + server);
    }

    public static void ChangeRange(string server, uint subnet, uint start, uint end, bool exclusion, bool add) {
        Assert64();
        IntPtr p;
        if (exclusion) {
            p = Marshal.AllocHGlobal(Marshal.SizeOf(typeof(DHCP_IP_RANGE)));
            Marshal.StructureToPtr(new DHCP_IP_RANGE { StartAddress = start, EndAddress = end }, p, false);
        } else {
            p = Marshal.AllocHGlobal(Marshal.SizeOf(typeof(DHCP_BOOTP_IP_RANGE)));
            Marshal.StructureToPtr(new DHCP_BOOTP_IP_RANGE { StartAddress = start, EndAddress = end }, p, false);
        }
        try {
            string what = (add ? "Adding " : "Removing ") + (exclusion ? "the exclusion " : "the range ") + Address(start) + " - " + Address(end);
            // A range of DHCP clients only (DhcpIpRangesDhcpOnly), as the console makes it.
            ChangeElement(server, subnet, exclusion ? 3 : (add ? 5 : 0), p, add, what);
        } finally { Marshal.FreeHGlobal(p); }
    }

    public static void ChangeReservation(string server, uint subnet, uint address, byte[] clientUid, byte types, bool add) {
        Assert64();
        IntPtr bytes = Marshal.AllocHGlobal(clientUid.Length);
        IntPtr uid = Marshal.AllocHGlobal(Marshal.SizeOf(typeof(DHCP_BINARY_DATA)));
        IntPtr reservation = Marshal.AllocHGlobal(Marshal.SizeOf(typeof(DHCP_IP_RESERVATION_V4)));
        try {
            Marshal.Copy(clientUid, 0, bytes, clientUid.Length);
            Marshal.StructureToPtr(new DHCP_BINARY_DATA { DataLength = (uint)clientUid.Length, Data = bytes }, uid, false);
            Marshal.StructureToPtr(new DHCP_IP_RESERVATION_V4 { ReservedIpAddress = address, ReservedForClient = uid, bAllowedClientTypes = types }, reservation, false);
            ChangeElement(server, subnet, 2, reservation, add, (add ? "Adding" : "Removing") + " the reservation " + Address(address));
        } finally {
            Marshal.FreeHGlobal(reservation);
            Marshal.FreeHGlobal(uid);
            Marshal.FreeHGlobal(bytes);
        }
    }

    public static OADUCDhcpApiClient[] EnumClients(string server, uint subnet) {
        Assert64();
        var found = new List<OADUCDhcpApiClient>();
        uint resume = 0;
        while (true) {
            IntPtr info; uint read, total;
            uint code = DhcpEnumSubnetClientsV5(server, subnet, ref resume, 0xFFFFFFFF, out info, out read, out total);
            if (code == ERROR_NO_MORE_ITEMS) break;
            if (code != 0 && code != ERROR_MORE_DATA) Check(code, "The leases of the scope " + Address(subnet) + " of " + server);
            if (info != IntPtr.Zero) {
                try {
                    var array = (DHCP_ELEMENT_ARRAY)Marshal.PtrToStructure(info, typeof(DHCP_ELEMENT_ARRAY));
                    for (int i = 0; i < array.NumElements; i++) {
                        IntPtr each = Marshal.ReadIntPtr(array.Elements, i * IntPtr.Size);
                        if (each == IntPtr.Zero) continue;
                        var c = (DHCP_CLIENT_INFO_V5)Marshal.PtrToStructure(each, typeof(DHCP_CLIENT_INFO_V5));
                        found.Add(new OADUCDhcpApiClient {
                            Address = c.ClientIpAddress, Mask = c.SubnetMask, HardwareAddress = Bytes(c.ClientHardwareAddress),
                            Name = Text(c.ClientName), Comment = Text(c.ClientComment),
                            Expires = ((long)c.ClientLeaseExpires.dwHighDateTime << 32) | c.ClientLeaseExpires.dwLowDateTime,
                            ClientType = c.bClientType, AddressState = c.AddressState });
                    }
                } finally { DhcpRpcFreeMemory(info); }
            }
            if (code == 0) break;
        }
        return found.ToArray();
    }

    static DHCP_SEARCH_INFO ByAddress(uint address) {
        return new DHCP_SEARCH_INFO { SearchType = 0, Union0 = new IntPtr((long)address) };
    }

    // The name and the description of a client (of a reservation): its record read, changed, written.
    public static void SetClientName(string server, uint address, string name, string comment) {
        Assert64();
        var search = ByAddress(address);
        IntPtr info;
        Check(DhcpGetClientInfoV4(server, ref search, out info), "The client " + Address(address) + " of " + server);
        IntPtr newName = Marshal.StringToHGlobalUni(name ?? "");
        IntPtr newComment = Marshal.StringToHGlobalUni(comment ?? "");
        try {
            var c = (DHCP_CLIENT_INFO_V4)Marshal.PtrToStructure(info, typeof(DHCP_CLIENT_INFO_V4));
            c.ClientName = newName;
            c.ClientComment = newComment;
            Check(DhcpSetClientInfoV4(server, ref c), "Changing the client " + Address(address) + " on " + server);
        } finally {
            Marshal.FreeHGlobal(newName);
            Marshal.FreeHGlobal(newComment);
            DhcpRpcFreeMemory(info);
        }
    }

    public static void DeleteClient(string server, uint address) {
        Assert64();
        var search = ByAddress(address);
        Check(DhcpDeleteClientInfo(server, ref search), "Deleting the lease " + Address(address) + " on " + server);
    }

    // The level of an option: 1 the server, 2 a scope, 3 a reservation of a scope.
    static DHCP_OPTION_SCOPE_INFO Level(int level, uint subnet, uint reserved) {
        long union = level == 2 ? subnet : level == 3 ? (long)(((ulong)subnet << 32) | reserved) : 0;
        return new DHCP_OPTION_SCOPE_INFO { ScopeType = level, Union = new IntPtr(union) };
    }

    static string[] ElementValues(DHCP_OPTION_DATA data, out int type) {
        type = -1;
        var values = new List<string>();
        int size = Marshal.SizeOf(typeof(DHCP_OPTION_DATA_ELEMENT));
        for (int i = 0; i < data.NumElements; i++) {
            var e = (DHCP_OPTION_DATA_ELEMENT)Marshal.PtrToStructure(data.Elements + i * size, typeof(DHCP_OPTION_DATA_ELEMENT));
            type = e.OptionType;
            long u = e.Union0.ToInt64();
            switch (e.OptionType) {
                case 0: values.Add(((byte)u).ToString()); break;
                case 1: values.Add(((ushort)u).ToString()); break;
                case 2: values.Add(((uint)u).ToString()); break;
                case 3: values.Add((((ulong)(uint)u << 32) | (uint)(u >> 32)).ToString()); break;
                case 4: values.Add(Address((uint)u)); break;
                case 5: values.Add(Text(e.Union0)); break;
                default:
                    var bytes = Bytes(new DHCP_BINARY_DATA { DataLength = (uint)u, Data = e.Union1 });
                    values.Add(BitConverter.ToString(bytes));
                    break;
            }
        }
        return values.ToArray();
    }

    public static OADUCDhcpApiOption[] EnumOptionValues(string server, int level, uint subnet, uint reserved) {
        Assert64();
        var found = new List<OADUCDhcpApiOption>();
        var scope = Level(level, subnet, reserved);
        uint resume = 0;
        int size = Marshal.SizeOf(typeof(DHCP_OPTION_VALUE));
        while (true) {
            IntPtr info; uint read, total;
            uint code = DhcpEnumOptionValues(server, ref scope, ref resume, 0xFFFFFFFF, out info, out read, out total);
            if (code == ERROR_NO_MORE_ITEMS) break;
            if (code != 0 && code != ERROR_MORE_DATA) Check(code, "The options of " + server);
            if (info != IntPtr.Zero) {
                try {
                    var array = (DHCP_ELEMENT_ARRAY)Marshal.PtrToStructure(info, typeof(DHCP_ELEMENT_ARRAY));
                    for (int i = 0; i < array.NumElements; i++) {
                        var v = (DHCP_OPTION_VALUE)Marshal.PtrToStructure(array.Elements + i * size, typeof(DHCP_OPTION_VALUE));
                        int type;
                        var values = ElementValues(v.Value, out type);
                        found.Add(new OADUCDhcpApiOption { Id = v.OptionID, Type = type, Values = values });
                    }
                } finally { DhcpRpcFreeMemory(info); }
            }
            if (code == 0) break;
        }
        return found.ToArray();
    }

    // The type of the values of an option the server defines (DHCP_OPTION_DATA_TYPE); -1 when it
    // does not define it.
    public static int GetOptionType(string server, uint option) {
        Assert64();
        IntPtr info;
        uint code = DhcpGetOptionInfo(server, option, out info);
        if (code != 0) return -1;
        try {
            var o = (DHCP_OPTION)Marshal.PtrToStructure(info, typeof(DHCP_OPTION));
            int type;
            ElementValues(o.DefaultValue, out type);
            return type;
        } finally { DhcpRpcFreeMemory(info); }
    }

    public static void SetOptionValue(string server, uint option, int level, uint subnet, uint reserved, int type, string[] values) {
        Assert64();
        var scope = Level(level, subnet, reserved);
        int size = Marshal.SizeOf(typeof(DHCP_OPTION_DATA_ELEMENT));
        IntPtr elements = Marshal.AllocHGlobal(size * Math.Max(1, values.Length));
        var strings = new List<IntPtr>();
        try {
            for (int i = 0; i < values.Length; i++) {
                var e = new DHCP_OPTION_DATA_ELEMENT { OptionType = type };
                switch (type) {
                    case 0: e.Union0 = new IntPtr(byte.Parse(values[i])); break;
                    case 1: e.Union0 = new IntPtr(ushort.Parse(values[i])); break;
                    case 2: e.Union0 = new IntPtr((long)uint.Parse(values[i])); break;
                    case 4: e.Union0 = new IntPtr((long)ParseAddress(values[i])); break;
                    case 5: { IntPtr s = Marshal.StringToHGlobalUni(values[i]); strings.Add(s); e.Union0 = s; break; }
                    default: throw new NotSupportedException("OADUC does not write the values of type " + type + " of the option " + option + ".");
                }
                Marshal.StructureToPtr(e, elements + i * size, false);
            }
            var data = new DHCP_OPTION_DATA { NumElements = (uint)values.Length, Elements = elements };
            Check(DhcpSetOptionValue(server, option, ref scope, ref data), "Setting the option " + option + " on " + server);
        } finally {
            foreach (var s in strings) Marshal.FreeHGlobal(s);
            Marshal.FreeHGlobal(elements);
        }
    }

    public static void RemoveOptionValue(string server, uint option, int level, uint subnet, uint reserved) {
        Assert64();
        var scope = Level(level, subnet, reserved);
        Check(DhcpRemoveOptionValue(server, option, ref scope), "Deleting the option " + option + " on " + server);
    }
}
'@

# The clients of the DHCP server of Windows of this process, compiled once: dhcpsapi.dll (Windows)
# and the requests of RPC for the client of Samba (Linux, OADUCDhcpRpc.ps1).
function Initialize-OADUCDhcpApi {
    [CmdletBinding()]
    param()

    if (-not ('OADUCDhcpApi' -as [type])) { Add-Type -TypeDefinition ($script:OADUCDhcpApiSource + $script:OADUCDhcpRpcSource) -ErrorAction Stop }
}

# A call to the DHCP server of Windows: dhcpsapi.dll on Windows, the RPC client of Samba on Linux.
# Its errors say what failed and why, as the server answers it.
function Invoke-OADUCDhcpApi {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)] [OADUCWindowsDhcpServer]$DhcpServer,
        [Parameter(Mandatory)] [string]$Operation,
        [object[]]$ArgumentList = @()
    )

    if (-not $IsWindows) { return Invoke-OADUCDhcpRpc -DhcpServer $DhcpServer -Operation $Operation -ArgumentList $ArgumentList }
    Initialize-OADUCDhcpApi
    try { [OADUCDhcpApi]::$Operation.Invoke([object[]](@($DhcpServer.Name) + $ArgumentList)) }
    catch {
        $base = $_.Exception.GetBaseException()
        throw $base.Message
    }
}

# A MAC address from the client id of a reservation or a lease: the 6 bytes of a MAC address, or
# the last 6 of 11 (the network of the scope, the type of hardware 1, the MAC address) as the
# server gives the reservations; in hexadecimal otherwise.
function ConvertFrom-OADUCDhcpApiClientId {
    [CmdletBinding()]
    [OutputType([string])]
    param([AllowEmptyCollection()] [byte[]]$Bytes)

    if (-not $Bytes -or -not $Bytes.Length) { return '' }
    $mac = if ($Bytes.Length -eq 11) { $Bytes[5..10] } elseif ($Bytes.Length -eq 7 -and $Bytes[0] -eq 1) { $Bytes[1..6] } else { $Bytes }
    ([System.BitConverter]::ToString([byte[]]$mac)).ToLowerInvariant()
}

# A time of the server (a FILETIME in UTC) as a local time; $null for never (0 or the infinite).
function ConvertFrom-OADUCDhcpApiTime {
    [CmdletBinding()]
    [OutputType([Nullable[datetime]])]
    param([long]$FileTime)

    if ($FileTime -le 0 -or $FileTime -ge 0x7FFFFFFFFFFFFFFF -or $FileTime -eq [long]0x7FFFFFFF7FFFFFFF) { return $null }
    try { [datetime]::FromFileTimeUtc($FileTime).ToLocalTime() } catch { $null }
}

function Get-OADUCWindowsDhcpScope {
    [CmdletBinding()]
    [OutputType([OADUCDhcpScope])]
    param([Parameter(Mandatory)] [OADUCWindowsDhcpServer]$DhcpServer)

    if (-not $DhcpServer.Version) { $DhcpServer.Version = "Windows DHCP $(Invoke-OADUCDhcpApi -DhcpServer $DhcpServer -Operation GetVersion)" }
    foreach ($subnet in @(Invoke-OADUCDhcpApi -DhcpServer $DhcpServer -Operation EnumSubnets)) {
        $info = Invoke-OADUCDhcpApi -DhcpServer $DhcpServer -Operation GetSubnetInfo -ArgumentList @([uint32]$subnet)
        $scope = [OADUCDhcpScope]::new()
        $scope.ScopeId = ConvertFrom-OADUCDhcpAddressNumber -Number $info.Address
        $scope.SubnetMask = ConvertFrom-OADUCDhcpAddressNumber -Number $info.Mask
        $scope.PrefixLength = Get-OADUCDhcpPrefixLength -SubnetMask $scope.SubnetMask
        $scope.Name = $info.Name
        $scope.Description = $info.Comment
        # DhcpSubnetEnabled (0) and DhcpSubnetEnabledSwitched (2) are active.
        $scope.State = if ($info.State -in 0, 2) { 'Active' } else { 'Inactive' }
        $range = @(Invoke-OADUCDhcpApi -DhcpServer $DhcpServer -Operation EnumRanges -ArgumentList @([uint32]$subnet, $false))
        if ($range.Count) {
            $scope.StartRange = ConvertFrom-OADUCDhcpAddressNumber -Number $range[0].Start
            $scope.EndRange = ConvertFrom-OADUCDhcpAddressNumber -Number $range[0].End
        }
        $scope.Exclusions = [OADUCDhcpRange[]]@(foreach ($each in @(Invoke-OADUCDhcpApi -DhcpServer $DhcpServer -Operation EnumRanges -ArgumentList @([uint32]$subnet, $true))) {
                [OADUCDhcpRange]::new((ConvertFrom-OADUCDhcpAddressNumber -Number $each.Start), (ConvertFrom-OADUCDhcpAddressNumber -Number $each.End))
            })
        $lease = @(Invoke-OADUCDhcpApi -DhcpServer $DhcpServer -Operation EnumOptionValues -ArgumentList @(2, [uint32]$subnet, [uint32]0) | Where-Object Id -EQ 51)
        $scope.LeaseDuration = if ($lease.Count -and $lease[0].Values) { [timespan]::FromSeconds([double]$lease[0].Values[0]) } else { [timespan]::FromDays(8) }
        $scope
    }
}

# The reservations of a scope, their names and descriptions those of their clients.
function Get-OADUCWindowsDhcpReservation {
    [CmdletBinding()]
    [OutputType([OADUCDhcpReservation])]
    param([Parameter(Mandatory)] [OADUCWindowsDhcpServer]$DhcpServer, [Parameter(Mandatory)] [OADUCDhcpScope]$Scope)

    $subnet = [uint32](ConvertTo-OADUCDhcpAddressNumber -Address $Scope.ScopeId)
    $clients = @{}
    foreach ($each in @(Invoke-OADUCDhcpApi -DhcpServer $DhcpServer -Operation EnumClients -ArgumentList @($subnet))) { $clients[[uint32]$each.Address] = $each }
    foreach ($each in @(Invoke-OADUCDhcpApi -DhcpServer $DhcpServer -Operation EnumReservations -ArgumentList @($subnet))) {
        $reservation = [OADUCDhcpReservation]::new()
        $reservation.IPAddress = ConvertFrom-OADUCDhcpAddressNumber -Number $each.Address
        $reservation.ClientId = ConvertFrom-OADUCDhcpApiClientId -Bytes $each.ClientUid
        $reservation.Type = switch ([int]$each.Types) { 2 { 'Bootp' } 3 { 'Both' } default { 'Dhcp' } }
        $client = $clients[[uint32]$each.Address]
        if ($client) {
            $reservation.Name = $client.Name
            $reservation.Description = $client.Comment
        }
        $reservation
    }
}

# The leases of a scope: its clients, those of its reservations no client holds Reserved.
function Get-OADUCWindowsDhcpLease {
    [CmdletBinding()]
    [OutputType([OADUCDhcpLease])]
    param([Parameter(Mandatory)] [OADUCWindowsDhcpServer]$DhcpServer, [Parameter(Mandatory)] [OADUCDhcpScope]$Scope)

    $subnet = [uint32](ConvertTo-OADUCDhcpAddressNumber -Address $Scope.ScopeId)
    $reserved = @{}
    foreach ($each in @(Invoke-OADUCDhcpApi -DhcpServer $DhcpServer -Operation EnumReservations -ArgumentList @($subnet))) { $reserved[[uint32]$each.Address] = $true }
    $now = [datetime]::Now
    foreach ($each in @(Invoke-OADUCDhcpApi -DhcpServer $DhcpServer -Operation EnumClients -ArgumentList @($subnet))) {
        $lease = [OADUCDhcpLease]::new()
        $lease.IPAddress = ConvertFrom-OADUCDhcpAddressNumber -Number $each.Address
        $lease.ClientId = ConvertFrom-OADUCDhcpApiClientId -Bytes $each.HardwareAddress
        $lease.HostName = $each.Name
        $lease.Description = $each.Comment
        $lease.Expires = ConvertFrom-OADUCDhcpApiTime -FileTime $each.Expires
        # AddressState: the low 2 bits (0 offered, 1 active, 2 declined, 3 doomed).
        $state = [int]$each.AddressState -band 3
        $lease.State = if ($state -eq 2) { 'Declined' }
        elseif ($reserved.ContainsKey([uint32]$each.Address) -and ($null -eq $lease.Expires -or $state -ne 1)) { 'Reserved' }
        elseif ($null -ne $lease.Expires -and $lease.Expires -lt $now) { 'Expired' }
        else { 'Active' }
        if ($lease.State -eq 'Reserved') { $lease.Expires = $null }
        $lease
    }
}

# The level of an option for the API: 1 the server, 2 a scope, 3 a reservation.
function Get-OADUCDhcpApiOptionLevel {
    [CmdletBinding()]
    [OutputType([object[]])]
    param([AllowNull()] [OADUCDhcpScope]$Scope, [string]$ReservationAddress)

    $subnet = if ($Scope) { [uint32](ConvertTo-OADUCDhcpAddressNumber -Address $Scope.ScopeId) } else { [uint32]0 }
    $reserved = if ($ReservationAddress) { [uint32](ConvertTo-OADUCDhcpAddressNumber -Address $ReservationAddress) } else { [uint32]0 }
    $level = if ($ReservationAddress) { 3 } elseif ($Scope) { 2 } else { 1 }
    , [object[]]@($level, $subnet, $reserved)
}

function Get-OADUCWindowsDhcpOption {
    [CmdletBinding()]
    [OutputType([OADUCDhcpOption])]
    param([Parameter(Mandatory)] [OADUCWindowsDhcpServer]$DhcpServer, [AllowNull()] [OADUCDhcpScope]$Scope, [string]$ReservationAddress)

    $level = Get-OADUCDhcpApiOptionLevel -Scope $Scope -ReservationAddress $ReservationAddress
    $types = @{ 0 = 'UInt8'; 1 = 'UInt16'; 2 = 'UInt32'; 3 = 'UInt64'; 4 = 'IPv4Address'; 5 = 'String' }
    foreach ($each in @(Invoke-OADUCDhcpApi -DhcpServer $DhcpServer -Operation EnumOptionValues -ArgumentList $level)) {
        # The lease duration of a scope is its own setting in the consoles, not an option.
        if ($Scope -and -not $ReservationAddress -and $each.Id -eq 51) { continue }
        $definition = Get-OADUCDhcpOptionDefinition -Id ([int]$each.Id)
        $option = [OADUCDhcpOption]::new()
        $option.OptionId = [int]$each.Id
        $option.Name = $definition.Name
        $option.Type = if ($types.ContainsKey([int]$each.Type)) { $types[[int]$each.Type] } else { 'Binary' }
        $option.Value = [string[]]@($each.Values)
        $option
    }
}

# A scope created, changed or deleted: its info (name, description, state), its range, its
# exclusions and its lease duration (option 51 of the scope), each as the server writes it.
function Set-OADUCWindowsDhcpScope {
    [CmdletBinding(SupportsShouldProcess)]
    param([Parameter(Mandatory)] [OADUCWindowsDhcpServer]$DhcpServer, [AllowNull()] [OADUCDhcpScope]$Old, [AllowNull()] [OADUCDhcpScope]$New)

    if ($New) {
        $problem = Test-OADUCDhcpScope -Scope $New
        if ($problem) { throw $problem }
        if ($Old -and ($New.ScopeId -ne $Old.ScopeId -or $New.SubnetMask -ne $Old.SubnetMask)) { throw 'The network and the mask of a scope do not change: create another scope.' }
    }
    $shown = if ($New) { $New } else { $Old }
    if (-not $PSCmdlet.ShouldProcess("$($DhcpServer.Name) $($shown.ScopeId)", 'Change the scope')) { return }
    $subnet = [uint32](ConvertTo-OADUCDhcpAddressNumber -Address $shown.ScopeId)
    $number = { param($Address) [uint32](ConvertTo-OADUCDhcpAddressNumber -Address $Address) }
    if (-not $New) {
        # Its leases and reservations deleted with it, as the console does.
        $null = Invoke-OADUCDhcpApi -DhcpServer $DhcpServer -Operation DeleteSubnet -ArgumentList @($subnet, $true)
        return
    }
    $state = if ($New.State -eq 'Inactive') { 1 } else { 0 }
    if (-not $Old) {
        $null = Invoke-OADUCDhcpApi -DhcpServer $DhcpServer -Operation SetSubnetInfo -ArgumentList @($subnet, (& $number $New.SubnetMask), $New.Name, $New.Description, $state, $true)
        try {
            $null = Invoke-OADUCDhcpApi -DhcpServer $DhcpServer -Operation ChangeRange -ArgumentList @($subnet, (& $number $New.StartRange), (& $number $New.EndRange), $false, $true)
            foreach ($each in @($New.Exclusions)) { $null = Invoke-OADUCDhcpApi -DhcpServer $DhcpServer -Operation ChangeRange -ArgumentList @($subnet, (& $number $each.StartAddress), (& $number $each.EndAddress), $true, $true) }
            $null = Invoke-OADUCDhcpApi -DhcpServer $DhcpServer -Operation SetOptionValue -ArgumentList @([uint32]51, 2, $subnet, [uint32]0, 2, [string[]]@("$([uint32]$New.LeaseDuration.TotalSeconds)"))
        } catch {
            # A scope half made is not left behind.
            try { $null = Invoke-OADUCDhcpApi -DhcpServer $DhcpServer -Operation DeleteSubnet -ArgumentList @($subnet, $true) } catch { Write-Verbose "The scope $($New.ScopeId) half made: $($_.Exception.Message)" }
            throw
        }
        return
    }
    if ($New.Name -cne $Old.Name -or $New.Description -cne $Old.Description -or $New.State -ne $Old.State) {
        $null = Invoke-OADUCDhcpApi -DhcpServer $DhcpServer -Operation SetSubnetInfo -ArgumentList @($subnet, (& $number $New.SubnetMask), $New.Name, $New.Description, $state, $false)
    }
    if ($New.StartRange -ne $Old.StartRange -or $New.EndRange -ne $Old.EndRange) {
        # The range replaced: the new one added replaces the one the scope has.
        $null = Invoke-OADUCDhcpApi -DhcpServer $DhcpServer -Operation ChangeRange -ArgumentList @($subnet, (& $number $New.StartRange), (& $number $New.EndRange), $false, $true)
    }
    $oldExclusions = @($Old.Exclusions | ForEach-Object { "$_" })
    $newExclusions = @($New.Exclusions | ForEach-Object { "$_" })
    foreach ($each in @($Old.Exclusions)) {
        if ($newExclusions -notcontains "$each") { $null = Invoke-OADUCDhcpApi -DhcpServer $DhcpServer -Operation ChangeRange -ArgumentList @($subnet, (& $number $each.StartAddress), (& $number $each.EndAddress), $true, $false) }
    }
    foreach ($each in @($New.Exclusions)) {
        if ($oldExclusions -notcontains "$each") { $null = Invoke-OADUCDhcpApi -DhcpServer $DhcpServer -Operation ChangeRange -ArgumentList @($subnet, (& $number $each.StartAddress), (& $number $each.EndAddress), $true, $true) }
    }
    if ($New.LeaseDuration -ne $Old.LeaseDuration) {
        $null = Invoke-OADUCDhcpApi -DhcpServer $DhcpServer -Operation SetOptionValue -ArgumentList @([uint32]51, 2, $subnet, [uint32]0, 2, [string[]]@("$([uint32]$New.LeaseDuration.TotalSeconds)"))
    }
}

# A reservation added, changed (deleted, then added again) or deleted; its name and description
# written in its client.
function Set-OADUCWindowsDhcpReservation {
    [CmdletBinding(SupportsShouldProcess)]
    param([Parameter(Mandatory)] [OADUCWindowsDhcpServer]$DhcpServer, [Parameter(Mandatory)] [OADUCDhcpScope]$Scope, [AllowNull()] [OADUCDhcpReservation]$Old, [AllowNull()] [OADUCDhcpReservation]$New)

    if ($New) {
        $problem = Test-OADUCDhcpReservation -Scope $Scope -Reservation $New
        if ($problem) { throw $problem }
    }
    $shown = if ($New) { $New } else { $Old }
    if (-not $PSCmdlet.ShouldProcess("$($DhcpServer.Name) $($shown.IPAddress)", 'Change the reservation')) { return }
    $subnet = [uint32](ConvertTo-OADUCDhcpAddressNumber -Address $Scope.ScopeId)
    $types = @{ Dhcp = [byte]1; Bootp = [byte]2; Both = [byte]3 }
    $macOf = { param($ClientId) [byte[]]@((ConvertTo-OADUCDhcpClientId -ClientId $ClientId).Split('-') | ForEach-Object { [System.Convert]::ToByte($_, 16) }) }
    $same = $Old -and $New -and $Old.IPAddress -eq $New.IPAddress -and (ConvertTo-OADUCDhcpClientId -ClientId $Old.ClientId) -eq (ConvertTo-OADUCDhcpClientId -ClientId $New.ClientId) -and $Old.Type -eq $New.Type
    if ($Old -and -not $same) {
        $current = @(Invoke-OADUCDhcpApi -DhcpServer $DhcpServer -Operation EnumReservations -ArgumentList @($subnet) | Where-Object { (ConvertFrom-OADUCDhcpAddressNumber -Number $_.Address) -eq $Old.IPAddress })
        if (-not $current.Count) { throw "The scope $($Scope.ScopeId) has no reservation $($Old.IPAddress)." }
        $null = Invoke-OADUCDhcpApi -DhcpServer $DhcpServer -Operation ChangeReservation -ArgumentList @($subnet, [uint32]$current[0].Address, [byte[]]$current[0].ClientUid, [byte]$current[0].Types, $false)
    }
    if (-not $New) { return }
    $address = [uint32](ConvertTo-OADUCDhcpAddressNumber -Address $New.IPAddress)
    if (-not $same) {
        $null = Invoke-OADUCDhcpApi -DhcpServer $DhcpServer -Operation ChangeReservation -ArgumentList @($subnet, $address, (& $macOf $New.ClientId), $types[$New.Type], $true)
    }
    if (-not $same -or $New.Name -cne $Old.Name -or $New.Description -cne $Old.Description) {
        $null = Invoke-OADUCDhcpApi -DhcpServer $DhcpServer -Operation SetClientName -ArgumentList @($address, "$($New.Name)", "$($New.Description)")
    }
}

function Remove-OADUCWindowsDhcpLease {
    [CmdletBinding(SupportsShouldProcess)]
    param([Parameter(Mandatory)] [OADUCWindowsDhcpServer]$DhcpServer, [Parameter(Mandatory)] [OADUCDhcpScope]$Scope, [Parameter(Mandatory)] [OADUCDhcpLease]$Lease)

    if ($Lease.State -eq 'Reserved') { throw "$($Lease.IPAddress) is a reservation no client holds: delete the reservation." }
    if (-not $PSCmdlet.ShouldProcess("$($DhcpServer.Name) $($Lease.IPAddress)", 'Delete the lease')) { return }
    $null = Invoke-OADUCDhcpApi -DhcpServer $DhcpServer -Operation DeleteClient -ArgumentList @([uint32](ConvertTo-OADUCDhcpAddressNumber -Address $Lease.IPAddress))
}

# An option set or deleted at its level, its values of the type the server defines for it.
function Set-OADUCWindowsDhcpOption {
    [CmdletBinding(SupportsShouldProcess)]
    param([Parameter(Mandatory)] [OADUCWindowsDhcpServer]$DhcpServer, [AllowNull()] [OADUCDhcpScope]$Scope, [Parameter(Mandatory)] [OADUCDhcpOption]$Option, [bool]$Remove)

    if (-not $PSCmdlet.ShouldProcess("$($DhcpServer.Name) $($Option.OptionId)", 'Change the option')) { return }
    $level = Get-OADUCDhcpApiOptionLevel -Scope $(if ($Option.Level -ne 'Server') { $Scope }) -ReservationAddress $(if ($Option.Level -eq 'Reservation') { $Option.ReservationAddress })
    if ($Remove) {
        $null = Invoke-OADUCDhcpApi -DhcpServer $DhcpServer -Operation RemoveOptionValue -ArgumentList (@([uint32]$Option.OptionId) + $level)
        return
    }
    $type = [int](Invoke-OADUCDhcpApi -DhcpServer $DhcpServer -Operation GetOptionType -ArgumentList @([uint32]$Option.OptionId))
    if ($type -lt 0) { throw "The DHCP server $($DhcpServer.Name) does not define the option $($Option.OptionId)." }
    $definition = Get-OADUCDhcpOptionDefinition -Id $Option.OptionId
    $typeName = @{ 0 = 'UInt8'; 1 = 'UInt16'; 2 = 'UInt32'; 4 = 'IPv4Address'; 5 = 'String' }[$type]
    if (-not $typeName) { throw "OADUC does not write the values of the option $($Option.OptionId) (its type $type)." }
    $checked = @{ Id = $definition.Id; Name = $definition.Name; Type = $typeName; Multiple = $true }
    $values = ConvertTo-OADUCDhcpOptionValue -Definition $checked -Value $Option.Value
    $null = Invoke-OADUCDhcpApi -DhcpServer $DhcpServer -Operation SetOptionValue -ArgumentList (@([uint32]$Option.OptionId) + $level + @($type, [string[]]$values))
}
