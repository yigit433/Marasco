// Deneme için iki küçük kurulum paketi üretir: gomulu.msi (dosyası cab içinde) ve
// yanda.msi (dosyası Yanda/ klasöründe). Kullanımı: CONTRIBUTING-tr.md
using System;
using System.IO;
using System.Runtime.InteropServices;

static class Msi
{
    const string Dll = "msi.dll";
    [DllImport(Dll, CharSet = CharSet.Unicode)] static extern uint MsiOpenDatabaseW(string path, IntPtr mode, out uint db);
    [DllImport(Dll, CharSet = CharSet.Unicode)] static extern uint MsiDatabaseOpenViewW(uint db, string sql, out uint view);
    [DllImport(Dll)] static extern uint MsiViewExecute(uint view, uint record);
    [DllImport(Dll)] static extern uint MsiCreateRecord(uint fields);
    [DllImport(Dll, CharSet = CharSet.Unicode)] static extern uint MsiRecordSetStreamW(uint record, uint field, string path);
    [DllImport(Dll, CharSet = CharSet.Unicode)] static extern uint MsiGetSummaryInformationW(uint db, string path, uint count, out uint info);
    [DllImport(Dll, CharSet = CharSet.Unicode)]
    static extern uint MsiSummaryInfoSetPropertyW(uint info, uint id, uint type, int number, IntPtr time, string text);
    [DllImport(Dll)] static extern uint MsiSummaryInfoPersist(uint info);
    [DllImport(Dll)] static extern uint MsiDatabaseCommit(uint db);
    [DllImport(Dll)] static extern uint MsiCloseHandle(uint handle);

    static void Check(uint code, string what) { if (code != 0) throw new Exception(what + ": " + code); }

    static void Run(uint db, string sql, uint record = 0)
    {
        uint view;
        Check(MsiDatabaseOpenViewW(db, sql, out view), sql);
        Check(MsiViewExecute(view, record), sql);
        MsiCloseHandle(view);
    }

    // Tek dosyalı, sıkıştırılmamış cab.
    static void WriteCab(string path, byte[] data)
    {
        const int block = 32768, fileHeader = 16 + 5;
        int blocks = (data.Length + block - 1) / block, start = 44 + fileHeader;
        using (var w = new BinaryWriter(File.Create(path)))
        {
            w.Write(0x4643534D); w.Write(0); w.Write(start + data.Length + blocks * 8); w.Write(0); w.Write(44); w.Write(0);
            w.Write((byte)3); w.Write((byte)1);
            foreach (var v in new ushort[] { 1, 1, 0, 1, 0 }) w.Write(v);
            w.Write(start); w.Write((ushort)blocks); w.Write((ushort)0);
            w.Write(data.Length); w.Write(0); w.Write((ushort)0); w.Write((ushort)0x5C21); w.Write((ushort)0); w.Write((ushort)0x20);
            w.Write(new[] { (byte)'d', (byte)'o', (byte)'s', (byte)'y', (byte)0 });
            for (int i = 0; i < data.Length; i += block)
            {
                int n = Math.Min(block, data.Length - i);
                w.Write(0);  // 0: sağlama toplamı yok
                w.Write((ushort)n); w.Write((ushort)n); w.Write(data, i, n);
            }
        }
    }

    static void Build(string name, char digit, string cab, long size)
    {
        Func<char, string> guid = c => "{" + digit + "0000000-0000-0000-0000-00000000000" + c + "}";
        string path = Path.GetFullPath(name.ToLowerInvariant() + ".msi");
        uint db, info;
        Check(MsiOpenDatabaseW(path, (IntPtr)3, out db), path);
        Run(db, "CREATE TABLE `Property` (`Property` CHAR(72) NOT NULL, `Value` LONGCHAR NOT NULL PRIMARY KEY `Property`)");
        Run(db, "CREATE TABLE `Directory` (`Directory` CHAR(72) NOT NULL, `Directory_Parent` CHAR(72), `DefaultDir` CHAR(255) NOT NULL PRIMARY KEY `Directory`)");
        Run(db, "CREATE TABLE `Component` (`Component` CHAR(72) NOT NULL, `ComponentId` CHAR(38), `Directory_` CHAR(72) NOT NULL, `Attributes` SHORT NOT NULL, `Condition` CHAR(255), `KeyPath` CHAR(72) PRIMARY KEY `Component`)");
        Run(db, "CREATE TABLE `Feature` (`Feature` CHAR(38) NOT NULL, `Feature_Parent` CHAR(38), `Title` CHAR(64), `Description` CHAR(255), `Display` SHORT, `Level` SHORT NOT NULL, `Directory_` CHAR(72), `Attributes` SHORT NOT NULL PRIMARY KEY `Feature`)");
        Run(db, "CREATE TABLE `FeatureComponents` (`Feature_` CHAR(38) NOT NULL, `Component_` CHAR(72) NOT NULL PRIMARY KEY `Feature_`, `Component_`)");
        Run(db, "CREATE TABLE `File` (`File` CHAR(72) NOT NULL, `Component_` CHAR(72) NOT NULL, `FileName` CHAR(255) NOT NULL, `FileSize` LONG NOT NULL, `Version` CHAR(72), `Language` CHAR(20), `Attributes` SHORT, `Sequence` SHORT NOT NULL PRIMARY KEY `File`)");
        Run(db, "CREATE TABLE `Media` (`DiskId` SHORT NOT NULL, `LastSequence` SHORT NOT NULL, `DiskPrompt` CHAR(64), `Cabinet` CHAR(255), `VolumeLabel` CHAR(32), `Source` CHAR(72) PRIMARY KEY `DiskId`)");
        foreach (var table in new[] { "InstallExecuteSequence", "InstallUISequence" })
            Run(db, "CREATE TABLE `" + table + "` (`Action` CHAR(72) NOT NULL, `Condition` CHAR(255), `Sequence` SHORT PRIMARY KEY `Action`)");

        foreach (var p in new[] { "ProductName=" + name, "ProductVersion=1.0.0", "Manufacturer=Marasco", "ProductLanguage=1033", "ProductCode=" + guid('1'), "ALLUSERS=1" })
            Run(db, "INSERT INTO `Property` (`Property`, `Value`) VALUES ('" + p.Replace("=", "', '") + "')");
        foreach (var d in new[] { "'TARGETDIR', '', 'SourceDir'", "'ProgramFiles64Folder', 'TARGETDIR', '.'", "'APP', 'ProgramFiles64Folder', '" + name + "'" })
            Run(db, "INSERT INTO `Directory` (`Directory`, `Directory_Parent`, `DefaultDir`) VALUES (" + d + ")");
        Run(db, "INSERT INTO `Component` (`Component`, `ComponentId`, `Directory_`, `Attributes`, `KeyPath`) VALUES ('c', '" + guid('2') + "', 'APP', 256, 'dosy')");
        Run(db, "INSERT INTO `Feature` (`Feature`, `Title`, `Display`, `Level`, `Attributes`) VALUES ('f', 'f', 1, 1, 0)");
        Run(db, "INSERT INTO `FeatureComponents` (`Feature_`, `Component_`) VALUES ('f', 'c')");
        Run(db, "INSERT INTO `File` (`File`, `Component_`, `FileName`, `FileSize`, `Attributes`, `Sequence`) VALUES ('dosy', 'c', 'program.exe', " + size + ", 0, 1)");
        if (cab != null)
        {
            uint record = MsiCreateRecord(1);
            Check(MsiRecordSetStreamW(record, 1, Path.GetFullPath(cab)), cab);
            Run(db, "INSERT INTO `_Streams` (`Name`, `Data`) VALUES ('a.cab', ?)", record);
            Run(db, "INSERT INTO `Media` (`DiskId`, `LastSequence`, `Cabinet`) VALUES (1, 1, '#a.cab')");
        }
        else Run(db, "INSERT INTO `Media` (`DiskId`, `LastSequence`) VALUES (1, 1)");
        foreach (var a in new[] { "CostInitialize', 800", "FileCost', 900", "CostFinalize', 1000", "InstallValidate', 1400", "InstallInitialize', 1500", "ProcessComponents', 1600", "RemoveFiles', 3500", "InstallFiles', 4000", "RegisterProduct', 6100", "PublishFeatures', 6300", "PublishProduct', 6400", "InstallFinalize', 6600" })
            Run(db, "INSERT INTO `InstallExecuteSequence` (`Action`, `Sequence`) VALUES ('" + a + ")");
        Run(db, "INSERT INTO `InstallUISequence` (`Action`, `Sequence`) VALUES ('ExecuteAction', 1300)");

        Check(MsiGetSummaryInformationW(db, null, 9, out info), "özet");
        Check(MsiSummaryInfoSetPropertyW(info, 7, 30, 0, IntPtr.Zero, "x64;1033"), "platform");
        Check(MsiSummaryInfoSetPropertyW(info, 9, 30, 0, IntPtr.Zero, guid('3')), "paket kodu");
        Check(MsiSummaryInfoSetPropertyW(info, 14, 3, 200, IntPtr.Zero, null), "sürüm");
        Check(MsiSummaryInfoSetPropertyW(info, 15, 3, cab != null ? 2 : 0, IntPtr.Zero, null), "kaynak türü");
        Check(MsiSummaryInfoPersist(info), "özet");
        MsiCloseHandle(info);
        Check(MsiDatabaseCommit(db), "kayıt");
        MsiCloseHandle(db);
        Console.WriteLine(path);
    }

    static void Main()
    {
        // Kurulan program, bu üreticinin kendisidir.
        byte[] data = File.ReadAllBytes(System.Reflection.Assembly.GetExecutingAssembly().Location);
        WriteCab("a.cab", data);
        Build("Gomulu", '1', "a.cab", data.Length);
        File.Delete("a.cab");
        Directory.CreateDirectory("Yanda");
        File.WriteAllBytes("Yanda/program.exe", data);
        Build("Yanda", '2', null, data.Length);
    }
}
