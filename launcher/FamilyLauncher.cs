using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.Drawing.Imaging;
using System.Drawing.Text;
using System.IO;
using System.IO.Compression;
using System.Net;
using System.Reflection;
using System.Runtime.InteropServices;
using System.Security.Cryptography;
using System.Text;
using System.Threading;
using System.Web.Script.Serialization;
using System.Windows.Forms;

[assembly: AssemblyTitle("Family Launcher")]
[assembly: AssemblyDescription("PC Launcher and Updater for Family")]
[assembly: AssemblyProduct("Family")]
[assembly: AssemblyCompany("Family Project")]
[assembly: AssemblyVersion("0.2.1.0")]
[assembly: AssemblyFileVersion("0.2.1.0")]

namespace FamilyLauncherApp
{
    internal static class Program
    {
        [DllImport("user32.dll")]
        private static extern bool SetProcessDPIAware();

        [STAThread]
        private static int Main(string[] args)
        {
            ServicePointManager.SecurityProtocol = (SecurityProtocolType)3072 | (SecurityProtocolType)12288;

            string previewOutPath = null;
            bool previewOptions = false;
            for (int i = 0; i < args.Length; i++)
            {
                if (string.Equals(args[i], "--self-test", StringComparison.OrdinalIgnoreCase))
                {
                    return RunSelfTest() ? 0 : 1;
                }
                if (string.Equals(args[i], "--render-preview", StringComparison.OrdinalIgnoreCase) && i + 1 < args.Length)
                {
                    previewOutPath = args[i + 1];
                }
                if (string.Equals(args[i], "--render-preview-options", StringComparison.OrdinalIgnoreCase) && i + 1 < args.Length)
                {
                    previewOutPath = args[i + 1];
                    previewOptions = true;
                }
            }

            try
            {
                SetProcessDPIAware();
            }
            catch
            {
            }

            Application.EnableVisualStyles();
            Application.SetCompatibleTextRenderingDefault(false);

            if (!string.IsNullOrEmpty(previewOutPath))
            {
                return RenderPreviewPng(previewOutPath, previewOptions) ? 0 : 1;
            }

            Application.Run(new LauncherForm(false, false));
            return 0;
        }

        private static bool RenderPreviewPng(string outPath, bool showOptions)
        {
            try
            {
                string dir = Path.GetDirectoryName(outPath);
                if (!string.IsNullOrEmpty(dir) && !Directory.Exists(dir))
                {
                    Directory.CreateDirectory(dir);
                }
                using (LauncherForm form = new LauncherForm(true, showOptions))
                {
                    form.StartPosition = FormStartPosition.Manual;
                    form.Location = new Point(-20000, -20000);
                    form.ShowInTaskbar = false;
                    form.Show();
                    Application.DoEvents();
                    using (Bitmap bmp = new Bitmap(form.Width, form.Height))
                    {
                        form.DrawToBitmap(bmp, new Rectangle(0, 0, form.Width, form.Height));
                        bmp.Save(outPath, ImageFormat.Png);
                    }
                    form.Hide();
                }
                return File.Exists(outPath);
            }
            catch (Exception ex)
            {
                Console.Error.WriteLine("Preview render failed: " + ex.Message);
                return false;
            }
        }

        private static bool RunSelfTest()
        {
            string tempDir = Path.Combine(Path.GetTempPath(), "FamilyLauncherSelfTest_" + Guid.NewGuid().ToString("N"));
            Directory.CreateDirectory(tempDir);
            try
            {
                string cfgPath = Path.Combine(tempDir, "launcher.cfg");
                LauncherConfig cfg = new LauncherConfig();
                cfg.PlayerName = "TestSurvivor";
                cfg.InstallDir = "C:/Games/Family House";
                cfg.InstalledVersion = "v0.2.0-pre-alpha";
                cfg.CloseOnLaunch = false;
                cfg.Save(cfgPath);

                LauncherConfig loaded = LauncherConfig.Load(cfgPath);
                if (loaded.PlayerName != cfg.PlayerName ||
                    loaded.InstallDir != cfg.InstallDir ||
                    loaded.InstalledVersion != cfg.InstalledVersion ||
                    loaded.CloseOnLaunch != cfg.CloseOnLaunch)
                {
                    Console.Error.WriteLine("Config round-trip mismatch.");
                    return false;
                }

                string sampleJson = "[{\"tag_name\":\"v0.2.0-pre-alpha\",\"html_url\":\"https://example.com/rel\",\"assets\":[{\"name\":\"Family-Windows-v0.2.0-pre-alpha.zip\",\"browser_download_url\":\"https://example.com/win.zip\"},{\"name\":\"FamilyLauncher.exe\",\"id\":849104740,\"size\":37888,\"digest\":\"sha256:AABBCCDD\",\"browser_download_url\":\"https://example.com/FamilyLauncher.exe\"}]}]";
                ReleaseInfo parsed = LauncherLogic.ParseLatestReleaseJson(sampleJson);
                if (parsed == null ||
                    parsed.TagName != "v0.2.0-pre-alpha" ||
                    parsed.ZipUrl != "https://example.com/win.zip" ||
                    parsed.LauncherSize != 37888 ||
                    parsed.LauncherSha256 != "aabbccdd")
                {
                    Console.Error.WriteLine("Release JSON parse failed.");
                    return false;
                }

                // Read-only launcher SHA-256 detection test
                string hashDir = Path.Combine(tempDir, "launcher_hash");
                Directory.CreateDirectory(hashDir);
                string curExe = Path.Combine(hashDir, "FamilyLauncher.exe");
                byte[] sampleBytes = new byte[4500];
                sampleBytes[0] = 77;
                sampleBytes[1] = 90;
                sampleBytes[10] = 1;
                File.WriteAllBytes(curExe, sampleBytes);

                string curHash = LauncherLogic.ComputeFileSha256(curExe);
                ReleaseInfo matchInfo = new ReleaseInfo();
                matchInfo.LauncherSize = sampleBytes.Length;
                matchInfo.LauncherSha256 = curHash;
                if (LauncherLogic.IsNewerLauncherAvailable(curExe, matchInfo))
                {
                    Console.Error.WriteLine("Launcher update check triggered unexpectedly when SHA-256 matched.");
                    return false;
                }

                ReleaseInfo diffInfo = new ReleaseInfo();
                diffInfo.LauncherSize = 4600;
                diffInfo.LauncherSha256 = "0000000000000000000000000000000000000000000000000000000000000000";
                if (!LauncherLogic.IsNewerLauncherAvailable(curExe, diffInfo))
                {
                    Console.Error.WriteLine("Launcher update check failed to detect SHA-256 difference.");
                    return false;
                }

                string gameDir = Path.Combine(tempDir, "game");
                string stagingDir = gameDir + "_staging";
                Directory.CreateDirectory(stagingDir);
                string zipPath = Path.Combine(tempDir, "test.zip");
                using (FileStream fs = new FileStream(zipPath, FileMode.Create))
                using (ZipArchive za = new ZipArchive(fs, ZipArchiveMode.Create))
                {
                    ZipArchiveEntry entry = za.CreateEntry("Family.exe");
                    using (StreamWriter sw = new StreamWriter(entry.Open()))
                    {
                        sw.Write("OK");
                    }
                }

                if (!LauncherLogic.ExtractZipToGameDir(zipPath, gameDir))
                {
                    Console.Error.WriteLine("Zip extraction failed.");
                    return false;
                }

                if (!File.Exists(Path.Combine(gameDir, "Family.exe")) || File.Exists(zipPath))
                {
                    Console.Error.WriteLine("Extracted file or zip cleanup check failed.");
                    return false;
                }

                // Shared settings.cfg section-preserving round-trip test
                string settingsPath = Path.Combine(tempDir, "settings.cfg");
                string seedCfg = "[gameplay]\r\n\r\nvoice_mode=\"open_mic\"\r\nrender_scale_preset=\"Low\"\r\nmic_threshold=-15.0\r\n\r\n[network]\r\n\r\nsignaling_url=\"wss://example.org\"\r\n";
                File.WriteAllText(settingsPath, seedCfg, new UTF8Encoding(false));

                SharedGameSettings sg = SharedGameSettings.Load(settingsPath);
                if (sg.RenderScalePreset != "Low" || sg.DisplayMode != 0 || !sg.VsyncEnabled)
                {
                    Console.Error.WriteLine("Shared settings initial load failed.");
                    return false;
                }

                sg.DisplayMode = 1;
                sg.VsyncEnabled = false;
                sg.RenderScalePreset = "High";
                sg.VhsPreset = "Light";
                sg.SavePreservingOtherKeys(settingsPath);

                SharedGameSettings sg2 = SharedGameSettings.Load(settingsPath);
                if (sg2.DisplayMode != 1 || sg2.VsyncEnabled || sg2.RenderScalePreset != "High" || sg2.VhsPreset != "Light")
                {
                    Console.Error.WriteLine("Shared settings save/reload mismatch.");
                    return false;
                }

                string rawSaved = File.ReadAllText(settingsPath, Encoding.UTF8);
                if (!rawSaved.Contains("voice_mode=\"open_mic\"") ||
                    !rawSaved.Contains("mic_threshold=-15.0") ||
                    !rawSaved.Contains("signaling_url=\"wss://example.org\""))
                {
                    Console.Error.WriteLine("Shared settings save clobbered unrelated keys.");
                    return false;
                }

                return true;
            }
            catch (Exception ex)
            {
                Console.Error.WriteLine("Self-test exception: " + ex.Message);
                return false;
            }
            finally
            {
                LauncherLogic.RemoveDirectoryRecursive(tempDir);
            }
        }
    }

    internal sealed class ReleaseInfo
    {
        public string TagName = "";
        public string HtmlUrl = "";
        public string ZipUrl = "";
        public long LauncherSize = 0;
        public string LauncherSha256 = "";
    }

    internal sealed class LauncherConfig
    {
        public string PlayerName = "";
        public string InstallDir = "";
        public string InstalledVersion = "";
        public bool CloseOnLaunch = true;

        public static LauncherConfig Load(string cfgPath)
        {
            LauncherConfig cfg = new LauncherConfig();
            if (!File.Exists(cfgPath))
            {
                return cfg;
            }

            try
            {
                string[] lines = File.ReadAllLines(cfgPath, Encoding.UTF8);
                bool inLauncher = false;
                for (int i = 0; i < lines.Length; i++)
                {
                    string trimmed = lines[i].Trim();
                    if (trimmed.Length == 0 || trimmed.StartsWith(";") || trimmed.StartsWith("#"))
                    {
                        continue;
                    }
                    if (trimmed.StartsWith("[") && trimmed.EndsWith("]"))
                    {
                        inLauncher = string.Equals(trimmed, "[launcher]", StringComparison.OrdinalIgnoreCase);
                        continue;
                    }
                    if (!inLauncher)
                    {
                        continue;
                    }
                    int eq = trimmed.IndexOf('=');
                    if (eq <= 0)
                    {
                        continue;
                    }
                    string key = trimmed.Substring(0, eq).Trim();
                    string rawVal = trimmed.Substring(eq + 1).Trim();
                    string val = UnquoteCfgValue(rawVal);
                    if (key == "player_name") cfg.PlayerName = val;
                    else if (key == "install_dir") cfg.InstallDir = val;
                    else if (key == "installed_version") cfg.InstalledVersion = val;
                    else if (key == "close_on_launch")
                    {
                        cfg.CloseOnLaunch = !string.Equals(val, "false", StringComparison.OrdinalIgnoreCase) && val != "0";
                    }
                }
            }
            catch
            {
            }
            return cfg;
        }

        public void Save(string cfgPath)
        {
            string dir = Path.GetDirectoryName(cfgPath);
            if (!string.IsNullOrEmpty(dir) && !Directory.Exists(dir))
            {
                Directory.CreateDirectory(dir);
            }
            StringBuilder sb = new StringBuilder();
            sb.AppendLine("[launcher]");
            sb.AppendLine();
            sb.Append("player_name=").AppendLine(QuoteCfgValue(PlayerName ?? ""));
            sb.Append("install_dir=").AppendLine(QuoteCfgValue((InstallDir ?? "").Replace('\\', '/')));
            sb.Append("installed_version=").AppendLine(QuoteCfgValue(InstalledVersion ?? ""));
            sb.Append("close_on_launch=").AppendLine(CloseOnLaunch ? "true" : "false");
            File.WriteAllText(cfgPath, sb.ToString(), new UTF8Encoding(false));
        }

        private static string QuoteCfgValue(string s)
        {
            return "\"" + s.Replace("\\", "\\\\").Replace("\"", "\\\"") + "\"";
        }

        private static string UnquoteCfgValue(string raw)
        {
            if (raw.Length >= 2 && raw[0] == '"' && raw[raw.Length - 1] == '"')
            {
                string inner = raw.Substring(1, raw.Length - 2);
                return inner.Replace("\\\"", "\"").Replace("\\\\", "\\");
            }
            return raw;
        }
    }

    internal sealed class SharedGameSettings
    {
        public int DisplayMode = 0;
        public bool VsyncEnabled = true;
        public string RenderScalePreset = "Normal";
        public string VhsPreset = "Normal";

        public static string GetSharedSettingsPath()
        {
            string appData = Environment.GetFolderPath(Environment.SpecialFolder.ApplicationData);
            return Path.Combine(Path.Combine(Path.Combine(Path.Combine(appData, "Godot"), "app_userdata"), "Family"), "settings.cfg");
        }

        public static SharedGameSettings Load(string path)
        {
            SharedGameSettings s = new SharedGameSettings();
            if (!File.Exists(path))
            {
                return s;
            }

            try
            {
                string[] lines = File.ReadAllLines(path, Encoding.UTF8);
                string section = "";
                for (int i = 0; i < lines.Length; i++)
                {
                    string trimmed = lines[i].Trim();
                    if (trimmed.Length == 0 || trimmed.StartsWith(";") || trimmed.StartsWith("#"))
                    {
                        continue;
                    }
                    if (trimmed.StartsWith("[") && trimmed.EndsWith("]"))
                    {
                        section = trimmed.Substring(1, trimmed.Length - 2).Trim().ToLowerInvariant();
                        continue;
                    }
                    int eq = trimmed.IndexOf('=');
                    if (eq <= 0)
                    {
                        continue;
                    }
                    string key = trimmed.Substring(0, eq).Trim();
                    string rawVal = trimmed.Substring(eq + 1).Trim();
                    string val = StripQuotes(rawVal);

                    if (section == "display")
                    {
                        if (key == "display_mode")
                        {
                            int modeVal;
                            if (int.TryParse(val, out modeVal) && modeVal >= 0 && modeVal <= 2)
                            {
                                s.DisplayMode = modeVal;
                            }
                        }
                        else if (key == "vsync_enabled")
                        {
                            s.VsyncEnabled = !string.Equals(val, "false", StringComparison.OrdinalIgnoreCase);
                        }
                    }
                    else if (section == "gameplay")
                    {
                        if (key == "render_scale_preset" && IsValidScalePreset(val))
                        {
                            s.RenderScalePreset = NormalizeScalePreset(val);
                        }
                        else if (key == "vhs_preset" && IsValidVhsPreset(val))
                        {
                            s.VhsPreset = NormalizeVhsPreset(val);
                        }
                    }
                }
            }
            catch
            {
            }
            return s;
        }

        public void SavePreservingOtherKeys(string path)
        {
            string dir = Path.GetDirectoryName(path);
            if (!string.IsNullOrEmpty(dir) && !Directory.Exists(dir))
            {
                Directory.CreateDirectory(dir);
            }

            Dictionary<string, string> displayUpdates = new Dictionary<string, string>(StringComparer.Ordinal);
            displayUpdates["display_mode"] = Math.Max(0, Math.Min(2, DisplayMode)).ToString();
            displayUpdates["vsync_enabled"] = VsyncEnabled ? "true" : "false";

            Dictionary<string, string> gameplayUpdates = new Dictionary<string, string>(StringComparer.Ordinal);
            gameplayUpdates["render_scale_preset"] = "\"" + NormalizeScalePreset(RenderScalePreset) + "\"";
            gameplayUpdates["vhs_preset"] = "\"" + NormalizeVhsPreset(VhsPreset) + "\"";

            List<string> lines = File.Exists(path)
                ? new List<string>(File.ReadAllLines(path, Encoding.UTF8))
                : new List<string>();

            UpdateOrInsertSection(lines, "gameplay", gameplayUpdates);
            UpdateOrInsertSection(lines, "display", displayUpdates);

            File.WriteAllLines(path, lines.ToArray(), new UTF8Encoding(false));
        }

        private static void UpdateOrInsertSection(List<string> lines, string targetSection, Dictionary<string, string> updates)
        {
            int secHeaderIdx = -1;
            int secEndIdx = lines.Count;
            for (int i = 0; i < lines.Count; i++)
            {
                string trimmed = lines[i].Trim();
                if (trimmed.StartsWith("[") && trimmed.EndsWith("]"))
                {
                    string name = trimmed.Substring(1, trimmed.Length - 2).Trim();
                    if (secHeaderIdx != -1)
                    {
                        secEndIdx = i;
                        break;
                    }
                    if (string.Equals(name, targetSection, StringComparison.OrdinalIgnoreCase))
                    {
                        secHeaderIdx = i;
                    }
                }
            }

            HashSet<string> handled = new HashSet<string>(StringComparer.Ordinal);
            if (secHeaderIdx != -1)
            {
                for (int i = secHeaderIdx + 1; i < secEndIdx; i++)
                {
                    string trimmed = lines[i].Trim();
                    if (trimmed.Length == 0 || trimmed.StartsWith(";") || trimmed.StartsWith("#"))
                    {
                        continue;
                    }
                    int eq = trimmed.IndexOf('=');
                    if (eq <= 0) continue;
                    string key = trimmed.Substring(0, eq).Trim();
                    string newVal;
                    if (updates.TryGetValue(key, out newVal))
                    {
                        lines[i] = key + "=" + newVal;
                        handled.Add(key);
                    }
                }

                int insertAt = secEndIdx;
                while (insertAt > secHeaderIdx + 1 && string.IsNullOrWhiteSpace(lines[insertAt - 1]))
                {
                    insertAt--;
                }
                foreach (KeyValuePair<string, string> kv in updates)
                {
                    if (!handled.Contains(kv.Key))
                    {
                        lines.Insert(insertAt, kv.Key + "=" + kv.Value);
                        insertAt++;
                    }
                }
            }
            else
            {
                if (lines.Count > 0 && !string.IsNullOrWhiteSpace(lines[lines.Count - 1]))
                {
                    lines.Add("");
                }
                lines.Add("[" + targetSection + "]");
                lines.Add("");
                foreach (KeyValuePair<string, string> kv in updates)
                {
                    lines.Add(kv.Key + "=" + kv.Value);
                }
            }
        }

        private static string StripQuotes(string raw)
        {
            if (raw.Length >= 2 && raw[0] == '"' && raw[raw.Length - 1] == '"')
            {
                return raw.Substring(1, raw.Length - 2);
            }
            return raw;
        }

        private static bool IsValidScalePreset(string v)
        {
            return string.Equals(v, "Native", StringComparison.OrdinalIgnoreCase)
                || string.Equals(v, "High", StringComparison.OrdinalIgnoreCase)
                || string.Equals(v, "Normal", StringComparison.OrdinalIgnoreCase)
                || string.Equals(v, "Low", StringComparison.OrdinalIgnoreCase);
        }

        private static string NormalizeScalePreset(string v)
        {
            if (string.Equals(v, "Native", StringComparison.OrdinalIgnoreCase)) return "Native";
            if (string.Equals(v, "High", StringComparison.OrdinalIgnoreCase)) return "High";
            if (string.Equals(v, "Low", StringComparison.OrdinalIgnoreCase)) return "Low";
            return "Normal";
        }

        private static bool IsValidVhsPreset(string v)
        {
            return string.Equals(v, "Off", StringComparison.OrdinalIgnoreCase)
                || string.Equals(v, "Light", StringComparison.OrdinalIgnoreCase)
                || string.Equals(v, "Normal", StringComparison.OrdinalIgnoreCase)
                || string.Equals(v, "Heavy", StringComparison.OrdinalIgnoreCase);
        }

        private static string NormalizeVhsPreset(string v)
        {
            if (string.Equals(v, "Off", StringComparison.OrdinalIgnoreCase)) return "Off";
            if (string.Equals(v, "Light", StringComparison.OrdinalIgnoreCase)) return "Light";
            if (string.Equals(v, "Heavy", StringComparison.OrdinalIgnoreCase)) return "Heavy";
            return "Normal";
        }
    }

    internal static class LauncherLogic
    {
        public const string GithubReleasesUrl = "https://api.github.com/repos/syzhn321-svg/family-game/releases?per_page=1";
        public const string ConfigFileName = "launcher.cfg";
        public const string DownloadZipName = "game_update.zip";
        public const string GameSubdir = "game";
        public const string GameExeName = "Family.exe";
        public const string LauncherExeName = "FamilyLauncher.exe";

        public static string ComputeFileSha256(string filePath)
        {
            using (SHA256 sha = SHA256.Create())
            using (FileStream fs = new FileStream(filePath, FileMode.Open, FileAccess.Read, FileShare.ReadWrite))
            {
                byte[] hash = sha.ComputeHash(fs);
                StringBuilder sb = new StringBuilder(hash.Length * 2);
                for (int i = 0; i < hash.Length; i++)
                {
                    sb.Append(hash[i].ToString("x2"));
                }
                return sb.ToString();
            }
        }

        public static bool IsNewerLauncherAvailable(string currentExePath, ReleaseInfo info)
        {
            if (info == null || string.IsNullOrEmpty(currentExePath) || !File.Exists(currentExePath))
            {
                return false;
            }
            if (!string.IsNullOrEmpty(info.LauncherSha256))
            {
                try
                {
                    string localHash = ComputeFileSha256(currentExePath);
                    return !string.Equals(localHash, info.LauncherSha256, StringComparison.OrdinalIgnoreCase);
                }
                catch
                {
                    return false;
                }
            }
            if (info.LauncherSize > 0)
            {
                try
                {
                    return new FileInfo(currentExePath).Length != info.LauncherSize;
                }
                catch
                {
                    return false;
                }
            }
            return false;
        }

        public static string GetBaseDir()
        {
            string exeDir = Path.GetDirectoryName(Application.ExecutablePath);
            return string.IsNullOrEmpty(exeDir) ? Environment.CurrentDirectory : exeDir;
        }

        public static string GetConfigPath()
        {
            string baseDir = GetBaseDir();
            string localCfg = Path.Combine(baseDir, ConfigFileName);
            if (File.Exists(localCfg))
            {
                return localCfg;
            }
            try
            {
                using (FileStream fs = File.Create(localCfg))
                {
                }
                File.Delete(localCfg);
                return localCfg;
            }
            catch
            {
                string appData = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.ApplicationData), "FamilyLauncher");
                return Path.Combine(appData, ConfigFileName);
            }
        }

        public static string GetInstallRootDir(string customInstallDir)
        {
            if (!string.IsNullOrEmpty(customInstallDir))
            {
                return customInstallDir;
            }
            return GetBaseDir();
        }

        public static string GetGameDir(string customInstallDir)
        {
            return Path.Combine(GetInstallRootDir(customInstallDir), GameSubdir);
        }

        public static string GetDownloadZipPath(string customInstallDir)
        {
            return Path.Combine(GetInstallRootDir(customInstallDir), DownloadZipName);
        }

        public static string GetGameExePath(string customInstallDir)
        {
            string direct = Path.Combine(GetGameDir(customInstallDir), GameExeName);
            if (File.Exists(direct))
            {
                return direct;
            }
            if (string.IsNullOrEmpty(customInstallDir))
            {
                string baseDir = GetBaseDir();
                string siblingWin = Path.Combine(Path.Combine(baseDir, "windows"), GameExeName);
                if (File.Exists(siblingWin))
                {
                    return siblingWin;
                }
                string devBuild = Path.Combine(Path.Combine(baseDir, Path.Combine("builds", "windows")), GameExeName);
                if (File.Exists(devBuild))
                {
                    return devBuild;
                }
            }
            return direct;
        }

        public static ReleaseInfo ParseLatestReleaseJson(string jsonText)
        {
            if (string.IsNullOrEmpty(jsonText))
            {
                return null;
            }
            JavaScriptSerializer serializer = new JavaScriptSerializer();
            object parsed = serializer.DeserializeObject(jsonText);
            object[] releases = parsed as object[];
            if (releases == null || releases.Length == 0)
            {
                return null;
            }
            Dictionary<string, object> rel = releases[0] as Dictionary<string, object>;
            if (rel == null)
            {
                return null;
            }
            ReleaseInfo info = new ReleaseInfo();
            info.TagName = GetDictString(rel, "tag_name");
            info.HtmlUrl = GetDictString(rel, "html_url");
            object assetsObj;
            if (rel.TryGetValue("assets", out assetsObj))
            {
                object[] assets = assetsObj as object[];
                if (assets != null)
                {
                    for (int i = 0; i < assets.Length; i++)
                    {
                        Dictionary<string, object> asset = assets[i] as Dictionary<string, object>;
                        if (asset == null) continue;
                        string assetName = GetDictString(asset, "name");
                        if (string.IsNullOrEmpty(info.ZipUrl) && assetName.EndsWith(".zip", StringComparison.OrdinalIgnoreCase))
                        {
                            info.ZipUrl = GetDictString(asset, "browser_download_url");
                        }
                        if (string.Equals(assetName, LauncherExeName, StringComparison.OrdinalIgnoreCase))
                        {
                            object sizeObj;
                            if (asset.TryGetValue("size", out sizeObj) && sizeObj != null)
                            {
                                try { info.LauncherSize = Convert.ToInt64(sizeObj); } catch { }
                            }
                            string digest = GetDictString(asset, "digest");
                            if (digest.StartsWith("sha256:", StringComparison.OrdinalIgnoreCase))
                            {
                                info.LauncherSha256 = digest.Substring(7).Trim().ToLowerInvariant();
                            }
                        }
                    }
                }
            }
            return info;
        }

        private static string GetDictString(Dictionary<string, object> dict, string key)
        {
            object val;
            if (dict != null && dict.TryGetValue(key, out val) && val != null)
            {
                return val.ToString();
            }
            return "";
        }

        public static bool ExtractZipToGameDir(string zipPath, string targetRoot)
        {
            string stagingRoot = targetRoot + "_staging";
            try
            {
                RemoveDirectoryRecursive(stagingRoot);
                Directory.CreateDirectory(stagingRoot);
                string fullStagingPrefix = Path.GetFullPath(stagingRoot);
                if (!fullStagingPrefix.EndsWith(Path.DirectorySeparatorChar.ToString()))
                {
                    fullStagingPrefix += Path.DirectorySeparatorChar;
                }

                using (ZipArchive zr = ZipFile.OpenRead(zipPath))
                {
                    if (zr.Entries.Count == 0)
                    {
                        RemoveDirectoryRecursive(stagingRoot);
                        return false;
                    }

                    foreach (ZipArchiveEntry entry in zr.Entries)
                    {
                        string relPath = entry.FullName.Replace('/', Path.DirectorySeparatorChar);
                        string outPath = Path.GetFullPath(Path.Combine(stagingRoot, relPath));
                        if (!outPath.StartsWith(fullStagingPrefix, StringComparison.OrdinalIgnoreCase))
                        {
                            RemoveDirectoryRecursive(stagingRoot);
                            return false;
                        }

                        if (entry.FullName.EndsWith("/") || entry.FullName.EndsWith("\\"))
                        {
                            Directory.CreateDirectory(outPath);
                            continue;
                        }

                        string parent = Path.GetDirectoryName(outPath);
                        if (!string.IsNullOrEmpty(parent))
                        {
                            Directory.CreateDirectory(parent);
                        }
                        entry.ExtractToFile(outPath, true);
                    }
                }

                if (Directory.Exists(targetRoot))
                {
                    RemoveDirectoryRecursive(targetRoot);
                }
                string targetParent = Path.GetDirectoryName(targetRoot);
                if (!string.IsNullOrEmpty(targetParent) && !Directory.Exists(targetParent))
                {
                    Directory.CreateDirectory(targetParent);
                }
                Directory.Move(stagingRoot, targetRoot);

                if (File.Exists(zipPath))
                {
                    File.Delete(zipPath);
                }
                return true;
            }
            catch
            {
                RemoveDirectoryRecursive(stagingRoot);
                return false;
            }
        }

        public static void RemoveDirectoryRecursive(string dirPath)
        {
            try
            {
                if (Directory.Exists(dirPath))
                {
                    Directory.Delete(dirPath, true);
                }
            }
            catch
            {
            }
        }

        public static void DrawCornerBrackets(Graphics g, Rectangle bounds, int armLen, int thick, Color col)
        {
            // Retained as no-op fallback if needed; minimal UI uses clean 1px hairlines.
        }
    }

    internal sealed class BwButton : Button
    {
        public bool Inverted = false;
        public bool Borderless = false;
        public bool Quiet = false;
        public bool DrawBrackets = false;
        public int BracketArm = 0;

        private bool _hovered = false;
        private bool _pressed = false;

        public BwButton()
        {
            SetStyle(ControlStyles.UserPaint | ControlStyles.AllPaintingInWmPaint | ControlStyles.OptimizedDoubleBuffer | ControlStyles.ResizeRedraw, true);
            TabStop = false;
            Cursor = Cursors.Hand;
        }

        protected override bool ShowFocusCues { get { return false; } }

        protected override void OnMouseEnter(EventArgs e)
        {
            _hovered = true;
            Invalidate();
            base.OnMouseEnter(e);
        }

        protected override void OnMouseLeave(EventArgs e)
        {
            _hovered = false;
            _pressed = false;
            Invalidate();
            base.OnMouseLeave(e);
        }

        protected override void OnMouseDown(MouseEventArgs mevent)
        {
            if (mevent.Button == MouseButtons.Left)
            {
                _pressed = true;
                Invalidate();
            }
            base.OnMouseDown(mevent);
        }

        protected override void OnMouseUp(MouseEventArgs mevent)
        {
            _pressed = false;
            Invalidate();
            base.OnMouseUp(mevent);
        }

        protected override void OnEnabledChanged(EventArgs e)
        {
            Cursor = Enabled ? Cursors.Hand : Cursors.Default;
            Invalidate();
            base.OnEnabledChanged(e);
        }

        protected override void OnPaint(PaintEventArgs pevent)
        {
            Graphics g = pevent.Graphics;
            g.SmoothingMode = SmoothingMode.None;
            g.TextRenderingHint = TextRenderingHint.ClearTypeGridFit;
            Rectangle r = ClientRectangle;

            Color bg;
            Color border;
            Color fg;

            if (Borderless)
            {
                bg = _pressed ? Color.FromArgb(46, 46, 54) : (_hovered ? Color.FromArgb(30, 30, 36) : Color.FromArgb(14, 14, 18));
                fg = Enabled ? (_hovered ? Color.FromArgb(245, 245, 248) : Color.FromArgb(132, 132, 142)) : Color.FromArgb(70, 70, 76);
                using (SolidBrush bgBrush = new SolidBrush(bg))
                {
                    g.FillRectangle(bgBrush, r);
                }
                TextFormatFlags hFlags = TextFormatFlags.HorizontalCenter | TextFormatFlags.VerticalCenter | TextFormatFlags.NoPrefix;
                TextRenderer.DrawText(g, Text ?? "", Font, r, fg, hFlags);
                return;
            }

            if (!Enabled)
            {
                bg = Inverted ? Color.FromArgb(135, 135, 140) : Color.FromArgb(15, 15, 19);
                border = Color.FromArgb(34, 34, 40);
                fg = Inverted ? Color.FromArgb(24, 24, 28) : Color.FromArgb(88, 88, 96);
            }
            else if (Inverted)
            {
                if (_pressed)
                {
                    bg = Color.FromArgb(204, 204, 210);
                    border = Color.FromArgb(220, 220, 226);
                    fg = Color.FromArgb(9, 9, 11);
                }
                else if (_hovered)
                {
                    bg = Color.FromArgb(255, 255, 255);
                    border = Color.FromArgb(255, 255, 255);
                    fg = Color.FromArgb(6, 6, 8);
                }
                else
                {
                    bg = Color.FromArgb(234, 234, 240);
                    border = Color.FromArgb(240, 240, 246);
                    fg = Color.FromArgb(10, 10, 13);
                }
            }
            else if (Quiet)
            {
                bg = _pressed ? Color.FromArgb(32, 32, 38) : (_hovered ? Color.FromArgb(24, 24, 30) : Color.FromArgb(13, 13, 16));
                border = _hovered ? Color.FromArgb(74, 74, 84) : Color.FromArgb(36, 36, 42);
                fg = _hovered ? Color.FromArgb(230, 230, 236) : Color.FromArgb(148, 148, 158);
            }
            else
            {
                if (_pressed)
                {
                    bg = Color.FromArgb(40, 40, 48);
                    border = Color.FromArgb(142, 142, 152);
                    fg = Color.FromArgb(255, 255, 255);
                }
                else if (_hovered)
                {
                    bg = Color.FromArgb(29, 29, 36);
                    border = Color.FromArgb(112, 112, 124);
                    fg = Color.FromArgb(248, 248, 252);
                }
                else
                {
                    bg = Color.FromArgb(18, 18, 22);
                    border = Color.FromArgb(44, 44, 52);
                    fg = Color.FromArgb(206, 206, 214);
                }
            }

            using (SolidBrush bgBrush = new SolidBrush(bg))
            {
                g.FillRectangle(bgBrush, r);
            }
            using (Pen borderPen = new Pen(border, 1))
            {
                g.DrawRectangle(borderPen, 0, 0, Math.Max(1, r.Width - 1), Math.Max(1, r.Height - 1));
            }

            TextFormatFlags flags = TextFormatFlags.HorizontalCenter | TextFormatFlags.VerticalCenter | TextFormatFlags.EndEllipsis | TextFormatFlags.NoPrefix;
            TextRenderer.DrawText(g, Text ?? "", Font, r, fg, flags);
        }
    }

    internal sealed class BwCheckBox : Control
    {
        private bool _checked = true;
        private bool _hovered = false;

        public event EventHandler CheckedChanged;

        public bool Checked
        {
            get { return _checked; }
            set
            {
                if (_checked != value)
                {
                    _checked = value;
                    Invalidate();
                    if (CheckedChanged != null)
                    {
                        CheckedChanged(this, EventArgs.Empty);
                    }
                }
            }
        }

        public BwCheckBox()
        {
            SetStyle(ControlStyles.UserPaint | ControlStyles.AllPaintingInWmPaint | ControlStyles.OptimizedDoubleBuffer | ControlStyles.ResizeRedraw, true);
            TabStop = false;
            Cursor = Cursors.Hand;
        }

        protected override void OnMouseEnter(EventArgs e)
        {
            _hovered = true;
            Invalidate();
            base.OnMouseEnter(e);
        }

        protected override void OnMouseLeave(EventArgs e)
        {
            _hovered = false;
            Invalidate();
            base.OnMouseLeave(e);
        }

        protected override void OnClick(EventArgs e)
        {
            Checked = !Checked;
            base.OnClick(e);
        }

        protected override void OnPaint(PaintEventArgs e)
        {
            Graphics g = e.Graphics;
            Rectangle r = ClientRectangle;
            Color bgCol = Parent != null ? Parent.BackColor : Color.FromArgb(9, 9, 11);
            using (SolidBrush bgBrush = new SolidBrush(bgCol))
            {
                g.FillRectangle(bgBrush, r);
            }

            int boxSize = 14;
            int bx = 0;
            int by = (r.Height - boxSize) / 2;
            Rectangle boxRect = new Rectangle(bx, by, boxSize, boxSize);

            if (_checked)
            {
                Color fill = Color.FromArgb(236, 236, 240);
                using (SolidBrush fillBrush = new SolidBrush(fill))
                using (Pen borderPen = new Pen(fill, 1))
                {
                    g.FillRectangle(fillBrush, boxRect);
                    g.DrawRectangle(borderPen, boxRect);
                }

                g.SmoothingMode = SmoothingMode.AntiAlias;
                using (Pen checkPen = new Pen(Color.FromArgb(10, 10, 13), 1.8f))
                {
                    g.DrawLines(checkPen, new Point[]
                    {
                        new Point(bx + 3, by + 7),
                        new Point(bx + 6, by + 10),
                        new Point(bx + 11, by + 4)
                    });
                }
                g.SmoothingMode = SmoothingMode.None;
            }
            else
            {
                Color fill = _hovered ? Color.FromArgb(24, 24, 30) : Color.FromArgb(14, 14, 18);
                Color border = _hovered ? Color.FromArgb(112, 112, 124) : Color.FromArgb(56, 56, 66);
                using (SolidBrush fillBrush = new SolidBrush(fill))
                using (Pen borderPen = new Pen(border, 1))
                {
                    g.FillRectangle(fillBrush, boxRect);
                    g.DrawRectangle(borderPen, boxRect);
                }
            }

            Color fg = _hovered ? Color.FromArgb(230, 230, 236) : Color.FromArgb(156, 156, 166);
            Rectangle textRect = new Rectangle(22, 0, Math.Max(1, r.Width - 22), r.Height);
            TextFormatFlags flags = TextFormatFlags.Left | TextFormatFlags.VerticalCenter | TextFormatFlags.EndEllipsis | TextFormatFlags.NoPrefix;
            TextRenderer.DrawText(g, Text ?? "", Font, textRect, fg, flags);
        }
    }

    internal sealed class VhsProgressBar : Control
    {
        private float _value = 0f;

        public float Value
        {
            get { return _value; }
            set
            {
                float clamped = Math.Max(0f, Math.Min(100f, value));
                if (Math.Abs(_value - clamped) > 0.01f)
                {
                    _value = clamped;
                    Invalidate();
                }
            }
        }

        public VhsProgressBar()
        {
            SetStyle(ControlStyles.UserPaint | ControlStyles.AllPaintingInWmPaint | ControlStyles.OptimizedDoubleBuffer | ControlStyles.ResizeRedraw, true);
        }

        protected override void OnPaint(PaintEventArgs e)
        {
            Graphics g = e.Graphics;
            Rectangle r = ClientRectangle;
            using (SolidBrush bg = new SolidBrush(Color.FromArgb(24, 24, 30)))
            {
                g.FillRectangle(bg, r);
            }
            if (_value > 0f)
            {
                int fillW = (int)Math.Round(r.Width * (_value / 100f));
                if (fillW > 0)
                {
                    using (SolidBrush fill = new SolidBrush(Color.FromArgb(232, 232, 238)))
                    {
                        g.FillRectangle(fill, 0, 0, fillW, r.Height);
                    }
                }
            }
        }
    }

    internal sealed class BorderPanel : Panel
    {
        public Color BorderColor = Color.FromArgb(40, 40, 48);
        public int BorderThickness = 1;
        public bool ShowCornerBrackets = false;
        public Color BracketColor = Color.FromArgb(245, 245, 245);
        public int BracketArm = 0;

        public BorderPanel()
        {
            SetStyle(ControlStyles.UserPaint | ControlStyles.AllPaintingInWmPaint | ControlStyles.OptimizedDoubleBuffer | ControlStyles.ResizeRedraw, true);
        }

        protected override void OnPaint(PaintEventArgs e)
        {
            base.OnPaint(e);
            using (Pen p = new Pen(BorderColor, BorderThickness))
            {
                int off = BorderThickness / 2;
                e.Graphics.DrawRectangle(p, off, off, Math.Max(1, Width - BorderThickness), Math.Max(1, Height - BorderThickness));
            }
        }
    }

    internal sealed class VhsCassettePanel : Panel
    {
        private float _reelAngle = 18f;

        public event MouseEventHandler DragMouseDown;

        public VhsCassettePanel()
        {
            SetStyle(ControlStyles.UserPaint | ControlStyles.AllPaintingInWmPaint | ControlStyles.OptimizedDoubleBuffer | ControlStyles.ResizeRedraw, true);
        }

        public void AdvanceReels(float deltaDeg)
        {
            _reelAngle = (_reelAngle + deltaDeg) % 360f;
            Invalidate();
        }

        protected override void OnMouseDown(MouseEventArgs e)
        {
            base.OnMouseDown(e);
            if (DragMouseDown != null)
            {
                DragMouseDown(this, e);
            }
        }

        protected override void OnPaint(PaintEventArgs e)
        {
            Graphics g = e.Graphics;
            g.SmoothingMode = SmoothingMode.AntiAlias;
            g.TextRenderingHint = TextRenderingHint.ClearTypeGridFit;

            Rectangle r = ClientRectangle;

            // Matte charcoal cassette body
            using (SolidBrush bodyBg = new SolidBrush(Color.FromArgb(19, 19, 23)))
            {
                g.FillRectangle(bodyBg, r);
            }

            // Subtle inner casing bevel & top ridge line
            using (Pen ridgePen = new Pen(Color.FromArgb(30, 30, 38), 1))
            {
                g.DrawLine(ridgePen, 14, 5, r.Width - 15, 5);
            }

            // 4 tiny recessed corner screws
            DrawScrew(g, 8, 8);
            DrawScrew(g, r.Width - 13, 8);
            DrawScrew(g, 8, r.Height - 13);
            DrawScrew(g, r.Width - 13, r.Height - 13);

            // Upper muted-slate cassette label area (calm dark tone, no harsh white glare)
            Rectangle labelRect = new Rectangle(18, 9, r.Width - 36, 51);
            using (SolidBrush labelBg = new SolidBrush(Color.FromArgb(27, 27, 34)))
            {
                g.FillRectangle(labelBg, labelRect);
            }
            using (Pen labelBorder = new Pen(Color.FromArgb(44, 44, 54), 1))
            {
                g.DrawRectangle(labelBorder, labelRect);
            }
            using (Pen labelRule = new Pen(Color.FromArgb(42, 42, 50), 1))
            {
                g.DrawLine(labelRule, labelRect.Left + 10, labelRect.Bottom - 19, labelRect.Right - 10, labelRect.Bottom - 19);
            }

            using (Font titleFont = new Font("Segoe UI", 14.5f, FontStyle.Bold))
            using (Font subFont = new Font("Segoe UI", 7.5f, FontStyle.Bold))
            using (Font sideFont = new Font("Consolas", 7.5f, FontStyle.Regular))
            using (SolidBrush titleBrush = new SolidBrush(Color.FromArgb(240, 240, 244)))
            using (SolidBrush subBrush = new SolidBrush(Color.FromArgb(132, 132, 144)))
            using (SolidBrush sideBrush = new SolidBrush(Color.FromArgb(118, 118, 130)))
            {
                g.DrawString("F A M I L Y", titleFont, titleBrush, new PointF(labelRect.Left + 10, labelRect.Top + 3));
                g.DrawString("CO-OP SURVIVAL HORROR", subFont, subBrush, new PointF(labelRect.Left + 12, labelRect.Bottom - 16));

                RectangleF sideRect = new RectangleF(labelRect.Right - 110, labelRect.Top + 6, 100, 16);
                StringFormat rf = new StringFormat();
                rf.Alignment = StringAlignment.Far;
                g.DrawString("SIDE A | 60", sideFont, sideBrush, sideRect, rf);
                rf.Dispose();
            }

            // Center recessed tape window bay
            Rectangle bayRect = new Rectangle(18, 67, r.Width - 36, 50);
            using (SolidBrush bayBg = new SolidBrush(Color.FromArgb(10, 10, 13)))
            {
                g.FillRectangle(bayBg, bayRect);
            }
            using (Pen bayBorder = new Pen(Color.FromArgb(42, 42, 50), 1))
            {
                g.DrawRectangle(bayBorder, bayRect);
            }

            int cy = bayRect.Top + bayRect.Height / 2;
            int leftCx = bayRect.Left + 74;
            int rightCx = bayRect.Right - 74;
            int reelR = 15;

            // Central magnetic tape viewing window
            int winLeft = leftCx + reelR + 18;
            int winRight = rightCx - reelR - 18;
            if (winRight - winLeft > 40)
            {
                Rectangle winRect = new Rectangle(winLeft, cy - 12, winRight - winLeft, 24);
                using (SolidBrush winBg = new SolidBrush(Color.FromArgb(7, 7, 9)))
                {
                    g.FillRectangle(winBg, winRect);
                }
                using (SolidBrush ribbonBg = new SolidBrush(Color.FromArgb(24, 24, 30)))
                {
                    g.FillRectangle(ribbonBg, winRect.Left + 1, cy + 1, winRect.Width - 2, 10);
                }
                using (Pen winBorder = new Pen(Color.FromArgb(46, 46, 56), 1))
                {
                    g.DrawRectangle(winBorder, winRect);
                }
                using (Pen tickPen = new Pen(Color.FromArgb(62, 62, 72), 1))
                {
                    int midX = winRect.Left + winRect.Width / 2;
                    g.DrawLine(tickPen, midX, winRect.Top + 3, midX, winRect.Top + 9);
                    g.DrawLine(tickPen, midX - 28, winRect.Top + 4, midX - 28, winRect.Top + 8);
                    g.DrawLine(tickPen, midX + 28, winRect.Top + 4, midX + 28, winRect.Top + 8);
                }
            }

            DrawTapeReel(g, leftCx, cy, reelR, 21, _reelAngle, 3);
            DrawTapeReel(g, rightCx, cy, reelR, 17, _reelAngle + 28f, 1);

            // Bottom iconic cassette trapezoid ridge + guide/capstan holes
            int trapBotW = 246;
            int trapTopW = 220;
            int trapTopY = 124;
            int trapBotY = r.Height - 1;
            int mid = r.Width / 2;
            Point[] trapPts = new Point[]
            {
                new Point(mid - trapTopW / 2, trapTopY),
                new Point(mid + trapTopW / 2, trapTopY),
                new Point(mid + trapBotW / 2, trapBotY),
                new Point(mid - trapBotW / 2, trapBotY)
            };
            using (SolidBrush trapBg = new SolidBrush(Color.FromArgb(23, 23, 29)))
            using (Pen trapBorder = new Pen(Color.FromArgb(44, 44, 54), 1))
            {
                g.FillPolygon(trapBg, trapPts);
                g.DrawPolygon(trapBorder, trapPts);
            }

            // Guide holes (outer circles) + capstan slots (inner rounded boxes)
            int holeY = trapTopY + 12;
            using (SolidBrush holeBg = new SolidBrush(Color.FromArgb(9, 9, 11)))
            using (Pen holeRim = new Pen(Color.FromArgb(48, 48, 58), 1))
            {
                g.FillEllipse(holeBg, mid - 86, holeY - 4, 8, 8);
                g.DrawEllipse(holeRim, mid - 86, holeY - 4, 8, 8);
                g.FillEllipse(holeBg, mid + 78, holeY - 4, 8, 8);
                g.DrawEllipse(holeRim, mid + 78, holeY - 4, 8, 8);

                g.FillRectangle(holeBg, mid - 46, holeY - 4, 10, 8);
                g.DrawRectangle(holeRim, mid - 46, holeY - 4, 10, 8);
                g.FillRectangle(holeBg, mid + 36, holeY - 4, 10, 8);
                g.DrawRectangle(holeRim, mid + 36, holeY - 4, 10, 8);
            }

            g.SmoothingMode = SmoothingMode.None;
            using (Pen borderPen = new Pen(Color.FromArgb(44, 44, 52), 1))
            {
                g.DrawRectangle(borderPen, 0, 0, Math.Max(1, r.Width - 1), Math.Max(1, r.Height - 1));
            }
        }

        private static void DrawScrew(Graphics g, int x, int y)
        {
            using (SolidBrush scBg = new SolidBrush(Color.FromArgb(14, 14, 18)))
            using (Pen scRim = new Pen(Color.FromArgb(46, 46, 54), 1))
            {
                g.FillEllipse(scBg, x, y, 5, 5);
                g.DrawEllipse(scRim, x, y, 5, 5);
            }
        }

        private static void DrawTapeReel(Graphics g, int cx, int cy, int outerR, int spoolR, float angleDeg, int tapeRingCount)
        {
            using (SolidBrush spoolBg = new SolidBrush(Color.FromArgb(24, 24, 30)))
            {
                g.FillEllipse(spoolBg, cx - spoolR, cy - spoolR, spoolR * 2, spoolR * 2);
            }
            using (Pen spoolEdge = new Pen(Color.FromArgb(52, 52, 62), 1))
            {
                g.DrawEllipse(spoolEdge, cx - spoolR, cy - spoolR, spoolR * 2, spoolR * 2);
                for (int t = 1; t <= tapeRingCount; t++)
                {
                    int rr = outerR + t * 2;
                    if (rr < spoolR)
                    {
                        g.DrawEllipse(spoolEdge, cx - rr, cy - rr, rr * 2, rr * 2);
                    }
                }
            }

            using (Pen rimPen = new Pen(Color.FromArgb(176, 176, 186), 2.0f))
            {
                g.DrawEllipse(rimPen, cx - outerR + 1, cy - outerR + 1, (outerR - 1) * 2, (outerR - 1) * 2);
            }

            int spokeR = outerR - 3;
            using (Pen spokePen = new Pen(Color.FromArgb(168, 168, 178), 1.6f))
            {
                for (int i = 0; i < 3; i++)
                {
                    double rad = (angleDeg + i * 60.0) * Math.PI / 180.0;
                    float dx = (float)(Math.Cos(rad) * spokeR);
                    float dy = (float)(Math.Sin(rad) * spokeR);
                    g.DrawLine(spokePen, cx - dx, cy - dy, cx + dx, cy + dy);
                }
            }

            using (SolidBrush hubBg = new SolidBrush(Color.FromArgb(12, 12, 15)))
            using (Pen hubBorder = new Pen(Color.FromArgb(170, 170, 180), 1.2f))
            {
                g.FillEllipse(hubBg, cx - 4, cy - 4, 8, 8);
                g.DrawEllipse(hubBorder, cx - 4, cy - 4, 8, 8);
            }
        }
    }

    internal sealed class LauncherForm : Form
    {
        [DllImport("user32.dll")]
        private static extern bool ReleaseCapture();

        [DllImport("user32.dll", CharSet = CharSet.Unicode)]
        private static extern IntPtr SendMessage(IntPtr hWnd, int msg, IntPtr wParam, IntPtr lParam);

        [DllImport("user32.dll", CharSet = CharSet.Unicode)]
        private static extern IntPtr SendMessage(IntPtr hWnd, int msg, IntPtr wParam, string lParam);

        private const int WM_NCLBUTTONDOWN = 0xA1;
        private const int HTCAPTION = 0x2;
        private const int EM_SETCUEBANNER = 0x1501;

        private readonly bool _previewMode;
        private System.Windows.Forms.Timer _vhsTimer;
        private int _tickCount = 0;
        private bool _recDotVisible = true;

        private Panel _headerBar;
        private Label _recLabel;
        private Label _versionLabel;
        private VhsCassettePanel _cassettePanel;
        private BorderPanel _optionsPanel;
        private Label _nameTitleLabel;
        private BorderPanel _nameFrame;
        private TextBox _nameInput;
        private Label _installTitleLabel;
        private BorderPanel _pathFrame;
        private TextBox _installPathInput;
        private BwButton _browseBtn;
        private Label _statusLabel;
        private VhsProgressBar _progressBar;
        private BwButton _playBtn;
        private BwButton _optionsBtn;
        private BwButton _checkBtn;
        private BwButton _openFolderBtn;
        private BwButton _getLauncherBtn;
        private BwCheckBox _closeOnLaunchCheck;

        private SharedGameSettings _sharedSettings = new SharedGameSettings();
        private BwButton[] _displayModeBtns;
        private BwButton[] _vsyncBtns;
        private BwButton[] _renderScaleBtns;
        private BwButton[] _vhsPresetBtns;
        private bool _showingOptions = false;

        private string _customInstallDir = "";
        private string _installedVersion = "";
        private string _remoteVersion = "";
        private string _remoteZipUrl = "";
        private string _remoteHtmlUrl = "";
        private bool _isChecking = false;
        private bool _isDownloading = false;
        private bool _updateNeeded = false;
        private bool _launcherUpdateAvailable = false;
        private bool _launchAfterInstall = false;
        private bool _loadingUi = true;
        private string _defaultStatusText = "Checking for updates...";
        private string _hoverTooltipText = "";

        private delegate string TooltipProvider();

        private readonly Color _bgDeep = Color.FromArgb(9, 9, 11);
        private readonly Color _bgPanel = Color.FromArgb(14, 14, 18);
        private readonly Color _bgInput = Color.FromArgb(14, 14, 18);
        private readonly Color _borderDim = Color.FromArgb(40, 40, 48);
        private readonly Color _borderBright = Color.FromArgb(140, 140, 152);

        public LauncherForm(bool previewMode, bool startInOptions)
        {
            _previewMode = previewMode;
            Text = "Family Launcher";
            FormBorderStyle = FormBorderStyle.None;
            MaximizeBox = false;
            StartPosition = FormStartPosition.CenterScreen;
            ClientSize = new Size(700, 442);
            BackColor = _bgDeep;
            ForeColor = Color.FromArgb(236, 236, 240);
            Font = new Font("Segoe UI", 9.5f, FontStyle.Regular);
            KeyPreview = true;
            DoubleBuffered = true;

            try
            {
                Icon = Icon.ExtractAssociatedIcon(Application.ExecutablePath);
            }
            catch
            {
            }

            BuildUi();
            LoadConfig();
            LoadSharedSettingsFromDisk();
            _loadingUi = false;
            RefreshInstalledState();

            if (_previewMode)
            {
                bool exeExists = File.Exists(LauncherLogic.GetGameExePath(_customInstallDir));
                SetDefaultStatus(exeExists ? "Ready to play." : "Game not installed yet. Click Download Game.");
                _versionLabel.Text = string.IsNullOrEmpty(_installedVersion) ? "v0.2.1-pre-alpha" : _installedVersion;
                if (startInOptions)
                {
                    SetOptionsView(true);
                }
                UpdateLaunchButtonText();
            }
            else
            {
                StartVhsTicker();
                CheckForUpdates();
            }
        }

        protected override void OnHandleCreated(EventArgs e)
        {
            base.OnHandleCreated(e);
            if (_nameInput != null && _nameInput.IsHandleCreated)
            {
                SendMessage(_nameInput.Handle, EM_SETCUEBANNER, (IntPtr)1, "Enter your call-sign...");
            }
        }

        protected override void OnShown(EventArgs e)
        {
            base.OnShown(e);
            if (_nameInput != null)
            {
                _nameInput.SelectionStart = _nameInput.TextLength;
                _nameInput.SelectionLength = 0;
            }
            if (_playBtn != null)
            {
                ActiveControl = _playBtn;
            }
        }

        protected override void OnKeyDown(KeyEventArgs e)
        {
            if (e.KeyCode == Keys.Escape && !_isDownloading)
            {
                Close();
                e.Handled = true;
                return;
            }
            base.OnKeyDown(e);
        }

        protected override void OnPaint(PaintEventArgs e)
        {
            base.OnPaint(e);
            Graphics g = e.Graphics;
            Rectangle r = ClientRectangle;
            using (Pen outerBorder = new Pen(Color.FromArgb(42, 42, 48), 1))
            {
                g.DrawRectangle(outerBorder, 0, 0, r.Width - 1, r.Height - 1);
            }
        }

        protected override void OnMouseDown(MouseEventArgs e)
        {
            base.OnMouseDown(e);
            BeginWindowDrag(e);
        }

        private void BeginWindowDrag(MouseEventArgs e)
        {
            if (e.Button == MouseButtons.Left && !_previewMode)
            {
                ReleaseCapture();
                SendMessage(Handle, WM_NCLBUTTONDOWN, (IntPtr)HTCAPTION, IntPtr.Zero);
            }
        }

        private void StartVhsTicker()
        {
            _vhsTimer = new System.Windows.Forms.Timer();
            _vhsTimer.Interval = 50;
            _vhsTimer.Tick += delegate
            {
                _tickCount++;
                if (_tickCount % 12 == 0 && (_isChecking || _isDownloading))
                {
                    _recDotVisible = !_recDotVisible;
                    if (_headerBar != null) _headerBar.Invalidate();
                }
                else if (!_isChecking && !_isDownloading && !_recDotVisible)
                {
                    _recDotVisible = true;
                    if (_headerBar != null) _headerBar.Invalidate();
                }
                if (_cassettePanel != null)
                {
                    if (_isDownloading)
                    {
                        _cassettePanel.AdvanceReels(7.5f);
                    }
                    else if (_isChecking)
                    {
                        _cassettePanel.AdvanceReels(3.5f);
                    }
                }
            };
            _vhsTimer.Start();
        }

        protected override void OnFormClosed(FormClosedEventArgs e)
        {
            if (_vhsTimer != null)
            {
                _vhsTimer.Stop();
                _vhsTimer.Dispose();
                _vhsTimer = null;
            }
            base.OnFormClosed(e);
        }

        private void BuildUi()
        {
            int leftMargin = 24;
            int rightMargin = ClientSize.Width - 24;

            // Minimal top bar (borderless draggable header)
            _headerBar = new Panel();
            _headerBar.Bounds = new Rectangle(1, 1, ClientSize.Width - 2, 38);
            _headerBar.BackColor = _bgPanel;
            _headerBar.Paint += delegate(object s, PaintEventArgs pe)
            {
                Graphics g = pe.Graphics;
                g.SmoothingMode = SmoothingMode.AntiAlias;
                Color dotCol = _isDownloading
                    ? Color.FromArgb(228, 228, 234)
                    : (_recDotVisible ? Color.FromArgb(172, 36, 36) : Color.FromArgb(72, 22, 22));
                using (SolidBrush dotBrush = new SolidBrush(dotCol))
                {
                    g.FillEllipse(dotBrush, 20, 15, 7, 7);
                }
                g.SmoothingMode = SmoothingMode.None;
                using (Pen bottomLine = new Pen(Color.FromArgb(30, 30, 36), 1))
                {
                    g.DrawLine(bottomLine, 0, _headerBar.Height - 1, _headerBar.Width, _headerBar.Height - 1);
                }
            };
            _headerBar.MouseDown += delegate(object s, MouseEventArgs me) { BeginWindowDrag(me); };
            Controls.Add(_headerBar);

            _recLabel = new Label();
            _recLabel.Text = "FAMILY";
            _recLabel.Bounds = new Rectangle(34, 1, 66, _headerBar.Height - 2);
            _recLabel.TextAlign = ContentAlignment.MiddleLeft;
            _recLabel.Font = new Font("Segoe UI", 9.25f, FontStyle.Bold);
            _recLabel.ForeColor = Color.FromArgb(234, 234, 240);
            _recLabel.MouseDown += delegate(object s, MouseEventArgs me) { BeginWindowDrag(me); };
            _headerBar.Controls.Add(_recLabel);

            _versionLabel = new Label();
            _versionLabel.Text = "";
            _versionLabel.Bounds = new Rectangle(100, 1, 200, _headerBar.Height - 2);
            _versionLabel.TextAlign = ContentAlignment.MiddleLeft;
            _versionLabel.Font = new Font("Consolas", 8.5f, FontStyle.Regular);
            _versionLabel.ForeColor = Color.FromArgb(120, 120, 130);
            _versionLabel.MouseDown += delegate(object s, MouseEventArgs me) { BeginWindowDrag(me); };
            _headerBar.Controls.Add(_versionLabel);

            BwButton minBtn = new BwButton();
            minBtn.Text = "_";
            minBtn.Bounds = new Rectangle(_headerBar.Width - 62, 6, 26, 26);
            minBtn.Font = new Font("Segoe UI", 9.5f, FontStyle.Bold);
            minBtn.Borderless = true;
            minBtn.Click += delegate { WindowState = FormWindowState.Minimized; };
            AttachHoverTooltip(minBtn, delegate { return "Minimize launcher to the taskbar."; });
            _headerBar.Controls.Add(minBtn);

            BwButton closeBtn = new BwButton();
            closeBtn.Text = "×";
            closeBtn.Bounds = new Rectangle(_headerBar.Width - 32, 6, 26, 26);
            closeBtn.Font = new Font("Segoe UI", 11f, FontStyle.Regular);
            closeBtn.Borderless = true;
            closeBtn.Click += delegate { if (!_isDownloading) Close(); };
            AttachHoverTooltip(closeBtn, delegate { return "Close the Family launcher."; });
            _headerBar.Controls.Add(closeBtn);

            int bodyTop = _headerBar.Bottom + 17;
            int bodyBottom = ClientSize.Height - 22;
            int rightColW = 176;
            int rightColX = rightMargin - rightColW;
            int leftColW = rightColX - 28 - leftMargin;

            // Quiet vertical divider
            Panel vsep = new Panel();
            vsep.Bounds = new Rectangle(rightColX - 15, bodyTop, 1, bodyBottom - bodyTop);
            vsep.BackColor = Color.FromArgb(30, 30, 36);
            Controls.Add(vsep);

            // Matte-black cassette shell
            _cassettePanel = new VhsCassettePanel();
            _cassettePanel.Bounds = new Rectangle(leftMargin, bodyTop, leftColW, 152);
            _cassettePanel.DragMouseDown += delegate(object s, MouseEventArgs me) { BeginWindowDrag(me); };
            Controls.Add(_cassettePanel);

            // Call-Sign Input
            int nameLabelY = _cassettePanel.Bottom + 14;
            _nameTitleLabel = new Label();
            _nameTitleLabel.Text = "CALL-SIGN";
            _nameTitleLabel.Bounds = new Rectangle(leftMargin, nameLabelY, leftColW, 16);
            _nameTitleLabel.Font = new Font("Segoe UI", 8f, FontStyle.Bold);
            _nameTitleLabel.ForeColor = Color.FromArgb(132, 132, 142);
            Controls.Add(_nameTitleLabel);

            _nameFrame = new BorderPanel();
            _nameFrame.Bounds = new Rectangle(leftMargin, nameLabelY + 19, leftColW, 36);
            _nameFrame.BackColor = _bgInput;
            _nameFrame.BorderColor = _borderDim;
            _nameFrame.BorderThickness = 1;
            Controls.Add(_nameFrame);

            _nameInput = new TextBox();
            _nameInput.Bounds = new Rectangle(10, 9, _nameFrame.Width - 20, 20);
            _nameInput.BorderStyle = BorderStyle.None;
            _nameInput.BackColor = _bgInput;
            _nameInput.ForeColor = Color.FromArgb(240, 240, 244);
            _nameInput.Font = new Font("Segoe UI", 10f, FontStyle.Regular);
            _nameInput.MaxLength = 24;
            _nameInput.TextChanged += delegate
            {
                if (!_loadingUi) SaveConfig();
            };
            _nameInput.GotFocus += delegate
            {
                _nameFrame.BorderColor = _borderBright;
                _nameFrame.Invalidate();
            };
            _nameInput.LostFocus += delegate
            {
                _nameFrame.BorderColor = _borderDim;
                _nameFrame.Invalidate();
            };
            _nameFrame.Click += delegate { _nameInput.Focus(); };
            _nameFrame.Controls.Add(_nameInput);

            // Install Location
            int installLabelY = _nameFrame.Bottom + 14;
            _installTitleLabel = new Label();
            _installTitleLabel.Text = "INSTALL LOCATION";
            _installTitleLabel.Bounds = new Rectangle(leftMargin, installLabelY, leftColW, 16);
            _installTitleLabel.Font = new Font("Segoe UI", 8f, FontStyle.Bold);
            _installTitleLabel.ForeColor = Color.FromArgb(132, 132, 142);
            Controls.Add(_installTitleLabel);

            int browseW = 80;
            _pathFrame = new BorderPanel();
            _pathFrame.Bounds = new Rectangle(leftMargin, installLabelY + 19, leftColW - browseW - 8, 34);
            _pathFrame.BackColor = _bgInput;
            _pathFrame.BorderColor = _borderDim;
            _pathFrame.BorderThickness = 1;
            Controls.Add(_pathFrame);

            _installPathInput = new TextBox();
            _installPathInput.Bounds = new Rectangle(10, 9, _pathFrame.Width - 20, 18);
            _installPathInput.BorderStyle = BorderStyle.None;
            _installPathInput.BackColor = _bgInput;
            _installPathInput.ForeColor = Color.FromArgb(166, 166, 174);
            _installPathInput.Font = new Font("Segoe UI", 8.5f, FontStyle.Regular);
            _installPathInput.ReadOnly = true;
            _installPathInput.TabStop = false;
            _pathFrame.Controls.Add(_installPathInput);

            _browseBtn = new BwButton();
            _browseBtn.Text = "Browse";
            _browseBtn.Bounds = new Rectangle(leftMargin + leftColW - browseW, installLabelY + 19, browseW, 34);
            _browseBtn.Font = new Font("Segoe UI", 8.75f, FontStyle.Regular);
            _browseBtn.Click += delegate { OnBrowsePressed(); };
            AttachHoverTooltip(_browseBtn, delegate { return "Choose where to install or locate the game."; });
            Controls.Add(_browseBtn);

            // Clean inline Video Settings card
            BuildOptionsPanel(leftMargin, bodyTop, leftColW, 290);

            // Status / Hover Tooltip & Minimal Progress Bar
            _statusLabel = new Label();
            _statusLabel.Text = _defaultStatusText;
            _statusLabel.Bounds = new Rectangle(leftMargin, bodyBottom - 50, leftColW, 40);
            _statusLabel.TextAlign = ContentAlignment.TopLeft;
            _statusLabel.Font = new Font("Segoe UI", 8.75f, FontStyle.Regular);
            _statusLabel.ForeColor = Color.FromArgb(156, 156, 166);
            Controls.Add(_statusLabel);

            _progressBar = new VhsProgressBar();
            _progressBar.Bounds = new Rectangle(leftMargin, bodyBottom - 4, leftColW, 4);
            _progressBar.Visible = false;
            Controls.Add(_progressBar);

            // Right Command Column
            _playBtn = new BwButton();
            _playBtn.Inverted = true;
            _playBtn.Text = "Play";
            _playBtn.Bounds = new Rectangle(rightColX, bodyTop, rightColW, 44);
            _playBtn.Font = new Font("Segoe UI", 10.5f, FontStyle.Bold);
            _playBtn.Click += delegate { OnLaunchPressed(); };
            AttachHoverTooltip(_playBtn, delegate
            {
                bool hasExe = File.Exists(LauncherLogic.GetGameExePath(_customInstallDir));
                if (!hasExe) return "Download and install the latest game build.";
                if (_updateNeeded && !string.IsNullOrEmpty(_remoteZipUrl)) return "Update to the newest release and launch the game.";
                return "Launch the game using your current call-sign.";
            });
            Controls.Add(_playBtn);

            _optionsBtn = new BwButton();
            _optionsBtn.Text = "Options";
            _optionsBtn.Bounds = new Rectangle(rightColX, bodyTop + 54, rightColW, 34);
            _optionsBtn.Font = new Font("Segoe UI", 9.25f, FontStyle.Regular);
            _optionsBtn.Click += delegate { SetOptionsView(!_showingOptions); };
            AttachHoverTooltip(_optionsBtn, delegate
            {
                return _showingOptions
                    ? "Return to the main cassette view."
                    : "Adjust video settings synced with the game.";
            });
            Controls.Add(_optionsBtn);

            _checkBtn = new BwButton();
            _checkBtn.Text = "Check Updates";
            _checkBtn.Bounds = new Rectangle(rightColX, bodyTop + 96, rightColW, 34);
            _checkBtn.Font = new Font("Segoe UI", 9.25f, FontStyle.Regular);
            _checkBtn.Click += delegate { CheckForUpdates(); };
            AttachHoverTooltip(_checkBtn, delegate { return "Check GitHub for newer game or launcher updates."; });
            Controls.Add(_checkBtn);

            _openFolderBtn = new BwButton();
            _openFolderBtn.Text = "Open Folder";
            _openFolderBtn.Bounds = new Rectangle(rightColX, bodyTop + 138, rightColW, 34);
            _openFolderBtn.Font = new Font("Segoe UI", 9.25f, FontStyle.Regular);
            _openFolderBtn.Click += delegate { OnOpenFolderPressed(); };
            AttachHoverTooltip(_openFolderBtn, delegate { return "Open the game install folder in File Explorer."; });
            Controls.Add(_openFolderBtn);

            _getLauncherBtn = new BwButton();
            _getLauncherBtn.Text = "Update Launcher";
            _getLauncherBtn.Bounds = new Rectangle(rightColX, bodyTop + 180, rightColW, 34);
            _getLauncherBtn.Font = new Font("Segoe UI", 9.25f, FontStyle.Regular);
            _getLauncherBtn.Visible = false;
            _getLauncherBtn.Click += delegate { OnGetLauncherPressed(); };
            AttachHoverTooltip(_getLauncherBtn, delegate { return "A newer launcher is on GitHub. Open release page."; });
            Controls.Add(_getLauncherBtn);

            _closeOnLaunchCheck = new BwCheckBox();
            _closeOnLaunchCheck.Text = "Close on launch";
            _closeOnLaunchCheck.Checked = true;
            _closeOnLaunchCheck.Bounds = new Rectangle(rightColX, bodyBottom - 26, rightColW, 24);
            _closeOnLaunchCheck.Font = new Font("Segoe UI", 8.75f, FontStyle.Regular);
            _closeOnLaunchCheck.CheckedChanged += delegate
            {
                if (!_loadingUi) SaveConfig();
                if (!string.IsNullOrEmpty(_hoverTooltipText))
                {
                    _hoverTooltipText = _closeOnLaunchCheck.Checked
                        ? "Launcher will close automatically when starting the game."
                        : "Keep the launcher open after starting the game.";
                    RefreshStatusDisplay();
                }
            };
            AttachHoverTooltip(_closeOnLaunchCheck, delegate
            {
                return _closeOnLaunchCheck.Checked
                    ? "Launcher will close automatically when starting the game."
                    : "Keep the launcher open after starting the game.";
            });
            Controls.Add(_closeOnLaunchCheck);

            AcceptButton = _playBtn;
        }

        private void BuildOptionsPanel(int x, int y, int w, int h)
        {
            _optionsPanel = new BorderPanel();
            _optionsPanel.Bounds = new Rectangle(x, y, w, h);
            _optionsPanel.BackColor = _bgPanel;
            _optionsPanel.BorderColor = Color.FromArgb(38, 38, 46);
            _optionsPanel.BorderThickness = 1;
            _optionsPanel.Visible = false;
            Controls.Add(_optionsPanel);

            Label headerLbl = new Label();
            headerLbl.Text = "Video Settings";
            headerLbl.Bounds = new Rectangle(16, 12, 200, 20);
            headerLbl.Font = new Font("Segoe UI", 10f, FontStyle.Bold);
            headerLbl.ForeColor = Color.FromArgb(236, 236, 240);
            _optionsPanel.Controls.Add(headerLbl);

            Label syncLbl = new Label();
            syncLbl.Text = "Synced with game";
            syncLbl.Bounds = new Rectangle(w - 196, 14, 180, 18);
            syncLbl.TextAlign = ContentAlignment.MiddleRight;
            syncLbl.Font = new Font("Segoe UI", 8f, FontStyle.Regular);
            syncLbl.ForeColor = Color.FromArgb(118, 118, 128);
            _optionsPanel.Controls.Add(syncLbl);

            Panel divider = new Panel();
            divider.Bounds = new Rectangle(16, 38, w - 32, 1);
            divider.BackColor = Color.FromArgb(34, 34, 42);
            _optionsPanel.Controls.Add(divider);

            int rowW = w - 32;
            string[] dispLabels = new string[] { "Windowed", "Fullscreen", "Exclusive" };
            string[] dispTips = new string[]
            {
                "Run the game in a standard resizable window.",
                "Borderless fullscreen matching your desktop resolution.",
                "Dedicated fullscreen display mode for desktop."
            };
            _displayModeBtns = CreateSegmentedRow(_optionsPanel, "DISPLAY MODE", 16, 48, rowW, dispLabels, dispTips, delegate(int idx)
            {
                _sharedSettings.DisplayMode = idx;
                SaveSharedSettingsToDisk();
            });

            string[] vsyncLabels = new string[] { "Enabled", "Disabled" };
            string[] vsyncTips = new string[]
            {
                "Sync frame rate to monitor refresh to prevent tearing.",
                "Disable VSync for lower input latency."
            };
            _vsyncBtns = CreateSegmentedRow(_optionsPanel, "VSYNC", 16, 104, rowW, vsyncLabels, vsyncTips, delegate(int idx)
            {
                _sharedSettings.VsyncEnabled = (idx == 0);
                SaveSharedSettingsToDisk();
            });

            string[] scaleLabels = new string[] { "Native", "High", "Normal", "Low" };
            string[] scaleValues = new string[] { "Native", "High", "Normal", "Low" };
            string[] scaleTips = new string[]
            {
                "Native resolution render scale (100%).",
                "High clarity retro render scale (55%).",
                "Balanced retro horror render scale (35%).",
                "Low performance render scale (22%)."
            };
            _renderScaleBtns = CreateSegmentedRow(_optionsPanel, "RENDER SCALE", 16, 160, rowW, scaleLabels, scaleTips, delegate(int idx)
            {
                _sharedSettings.RenderScalePreset = scaleValues[idx];
                SaveSharedSettingsToDisk();
            });

            string[] vhsLabels = new string[] { "Off", "Light", "Normal", "Heavy" };
            string[] vhsValues = new string[] { "Off", "Light", "Normal", "Heavy" };
            string[] vhsTips = new string[]
            {
                "Turn off the VHS screen filter cleanly.",
                "Subtle VHS scanlines and tape distortion.",
                "Standard VHS camcorder visual preset.",
                "Strong retro VHS tape static and distortion."
            };
            _vhsPresetBtns = CreateSegmentedRow(_optionsPanel, "VHS FILTER", 16, 216, rowW, vhsLabels, vhsTips, delegate(int idx)
            {
                _sharedSettings.VhsPreset = vhsValues[idx];
                SaveSharedSettingsToDisk();
            });
        }

        private BwButton[] CreateSegmentedRow(Control parent, string title, int x, int y, int width, string[] labels, string[] tooltips, Action<int> onPick)
        {
            Label titleLbl = new Label();
            titleLbl.Text = title;
            titleLbl.Bounds = new Rectangle(x, y, width, 15);
            titleLbl.Font = new Font("Segoe UI", 7.75f, FontStyle.Bold);
            titleLbl.ForeColor = Color.FromArgb(128, 128, 138);
            parent.Controls.Add(titleLbl);

            int gap = 6;
            int n = labels.Length;
            int btnW = (width - gap * (n - 1)) / n;
            BwButton[] btns = new BwButton[n];
            for (int i = 0; i < n; i++)
            {
                int capturedIdx = i;
                string tip = (tooltips != null && i < tooltips.Length) ? tooltips[i] : "";
                BwButton b = new BwButton();
                b.Text = labels[i];
                int bx = x + i * (btnW + gap);
                int bw = (i == n - 1) ? (x + width - bx) : btnW;
                b.Bounds = new Rectangle(bx, y + 18, bw, 28);
                b.Font = new Font("Segoe UI", 8.5f, FontStyle.Regular);
                b.Click += delegate
                {
                    onPick(capturedIdx);
                };
                if (!string.IsNullOrEmpty(tip))
                {
                    AttachHoverTooltip(b, delegate { return tip; });
                }
                parent.Controls.Add(b);
                btns[i] = b;
            }
            return btns;
        }

        private void AttachHoverTooltip(Control ctrl, TooltipProvider provider)
        {
            if (ctrl == null || provider == null) return;
            ctrl.MouseEnter += delegate
            {
                _hoverTooltipText = provider();
                RefreshStatusDisplay();
            };
            ctrl.MouseLeave += delegate
            {
                _hoverTooltipText = "";
                RefreshStatusDisplay();
            };
            ctrl.VisibleChanged += delegate
            {
                if (!ctrl.Visible && !string.IsNullOrEmpty(_hoverTooltipText))
                {
                    _hoverTooltipText = "";
                    RefreshStatusDisplay();
                }
            };
        }

        private void SetDefaultStatus(string text)
        {
            _defaultStatusText = text ?? "";
            RefreshStatusDisplay();
        }

        private void RefreshStatusDisplay()
        {
            if (_statusLabel == null) return;
            bool showHover = !_isDownloading && !string.IsNullOrEmpty(_hoverTooltipText);
            _statusLabel.Text = showHover ? _hoverTooltipText : _defaultStatusText;
            _statusLabel.ForeColor = showHover
                ? Color.FromArgb(216, 216, 224)
                : Color.FromArgb(156, 156, 166);
        }

        private void SetOptionsView(bool show)
        {
            _showingOptions = show;
            if (show)
            {
                LoadSharedSettingsFromDisk();
                SyncOptionsButtons();
            }
            if (_optionsPanel != null) _optionsPanel.Visible = show;
            if (_cassettePanel != null) _cassettePanel.Visible = !show;
            if (_nameTitleLabel != null) _nameTitleLabel.Visible = !show;
            if (_nameFrame != null) _nameFrame.Visible = !show;
            if (_installTitleLabel != null) _installTitleLabel.Visible = !show;
            if (_pathFrame != null) _pathFrame.Visible = !show;
            if (_browseBtn != null) _browseBtn.Visible = !show;
            if (_optionsBtn != null) _optionsBtn.Text = show ? "Back" : "Options";
        }

        private void LoadSharedSettingsFromDisk()
        {
            _sharedSettings = SharedGameSettings.Load(SharedGameSettings.GetSharedSettingsPath());
            SyncOptionsButtons();
        }

        private void SaveSharedSettingsToDisk()
        {
            try
            {
                _sharedSettings.SavePreservingOtherKeys(SharedGameSettings.GetSharedSettingsPath());
                SyncOptionsButtons();
                SetDefaultStatus("Saved to game settings.");
            }
            catch
            {
                SetDefaultStatus("Could not write settings.cfg.");
            }
        }

        private void SyncOptionsButtons()
        {
            SetActiveSegment(_displayModeBtns, _sharedSettings.DisplayMode);
            SetActiveSegment(_vsyncBtns, _sharedSettings.VsyncEnabled ? 0 : 1);

            int scaleIdx = 2;
            if (_sharedSettings.RenderScalePreset == "Native") scaleIdx = 0;
            else if (_sharedSettings.RenderScalePreset == "High") scaleIdx = 1;
            else if (_sharedSettings.RenderScalePreset == "Low") scaleIdx = 3;
            SetActiveSegment(_renderScaleBtns, scaleIdx);

            int vhsIdx = 2;
            if (_sharedSettings.VhsPreset == "Off") vhsIdx = 0;
            else if (_sharedSettings.VhsPreset == "Light") vhsIdx = 1;
            else if (_sharedSettings.VhsPreset == "Heavy") vhsIdx = 3;
            SetActiveSegment(_vhsPresetBtns, vhsIdx);
        }

        private static void SetActiveSegment(BwButton[] btns, int activeIdx)
        {
            if (btns == null) return;
            for (int i = 0; i < btns.Length; i++)
            {
                if (btns[i] != null)
                {
                    btns[i].Inverted = (i == activeIdx);
                    btns[i].Invalidate();
                }
            }
        }

        private void LoadConfig()
        {
            LauncherConfig cfg = LauncherConfig.Load(LauncherLogic.GetConfigPath());
            if (_nameInput != null)
            {
                _nameInput.Text = cfg.PlayerName;
            }
            _customInstallDir = cfg.InstallDir;
            _installedVersion = cfg.InstalledVersion;
            if (_closeOnLaunchCheck != null)
            {
                _closeOnLaunchCheck.Checked = cfg.CloseOnLaunch;
            }
        }

        private void SaveConfig()
        {
            LauncherConfig cfg = new LauncherConfig();
            cfg.PlayerName = _nameInput != null ? _nameInput.Text.Trim() : "";
            cfg.InstallDir = _customInstallDir;
            cfg.InstalledVersion = _installedVersion;
            cfg.CloseOnLaunch = _closeOnLaunchCheck == null || _closeOnLaunchCheck.Checked;
            cfg.Save(LauncherLogic.GetConfigPath());
        }

        private void RefreshInstalledState()
        {
            if (_installPathInput != null)
            {
                _installPathInput.Text = LauncherLogic.GetGameDir(_customInstallDir).Replace('/', '\\');
            }
            bool exeExists = File.Exists(LauncherLogic.GetGameExePath(_customInstallDir));
            if (!exeExists)
            {
                _installedVersion = "";
            }
            if (_versionLabel != null)
            {
                if (!string.IsNullOrEmpty(_installedVersion))
                {
                    _versionLabel.Text = _installedVersion;
                }
                else
                {
                    _versionLabel.Text = exeExists ? "Installed" : "";
                }
            }
            UpdateLaunchButtonText();
        }

        private void UpdateLaunchButtonText()
        {
            if (_playBtn == null) return;
            bool exeExists = File.Exists(LauncherLogic.GetGameExePath(_customInstallDir));
            if (_checkBtn != null)
            {
                _checkBtn.Visible = exeExists;
                _checkBtn.Enabled = !_isChecking && !_isDownloading;
                int topY = (_optionsBtn != null ? _optionsBtn.Bottom : _playBtn.Bottom) + 8;
                _checkBtn.Top = topY;
                _openFolderBtn.Top = exeExists ? (_checkBtn.Bottom + 8) : topY;
            }

            if (_getLauncherBtn != null)
            {
                _getLauncherBtn.Visible = _launcherUpdateAvailable && !string.IsNullOrEmpty(_remoteHtmlUrl);
                _getLauncherBtn.Top = _openFolderBtn.Bottom + 8;
            }

            if (_isDownloading)
            {
                _playBtn.Enabled = false;
                _playBtn.Text = exeExists ? "Updating..." : "Downloading...";
                return;
            }

            _playBtn.Enabled = true;
            if (!exeExists)
            {
                _playBtn.Text = "Download Game";
            }
            else if (_updateNeeded && !string.IsNullOrEmpty(_remoteZipUrl))
            {
                _playBtn.Text = "Update & Play";
            }
            else
            {
                _playBtn.Text = "Play";
            }
        }

        private void OnBrowsePressed()
        {
            if (_isDownloading) return;
            using (FolderBrowserDialog dlg = new FolderBrowserDialog())
            {
                dlg.Description = "Select Game Install Folder";
                dlg.ShowNewFolderButton = true;
                string curRoot = LauncherLogic.GetInstallRootDir(_customInstallDir);
                if (Directory.Exists(curRoot))
                {
                    dlg.SelectedPath = curRoot;
                }
                if (dlg.ShowDialog(this) == DialogResult.OK && !string.IsNullOrEmpty(dlg.SelectedPath))
                {
                    string baseNorm = Path.GetFullPath(LauncherLogic.GetBaseDir()).TrimEnd('\\', '/');
                    string chosenNorm = Path.GetFullPath(dlg.SelectedPath).TrimEnd('\\', '/');
                    _customInstallDir = string.Equals(baseNorm, chosenNorm, StringComparison.OrdinalIgnoreCase)
                        ? ""
                        : dlg.SelectedPath.Replace('\\', '/');
                    SaveConfig();
                    RefreshInstalledState();
                    _updateNeeded = !string.IsNullOrEmpty(_remoteVersion) && (_installedVersion != _remoteVersion);
                    bool exeExists = File.Exists(LauncherLogic.GetGameExePath(_customInstallDir));
                    if (!exeExists && !string.IsNullOrEmpty(_remoteZipUrl))
                    {
                        SetDefaultStatus("Not installed in selected folder. Click Download Game.");
                    }
                    UpdateLaunchButtonText();
                }
            }
        }

        private void OnOpenFolderPressed()
        {
            string dirToOpen = LauncherLogic.GetGameDir(_customInstallDir);
            if (!Directory.Exists(dirToOpen))
            {
                dirToOpen = LauncherLogic.GetInstallRootDir(_customInstallDir);
            }
            if (!Directory.Exists(dirToOpen))
            {
                dirToOpen = LauncherLogic.GetBaseDir();
            }
            try
            {
                Process.Start("explorer.exe", dirToOpen);
            }
            catch
            {
            }
        }

        private void CheckForUpdates()
        {
            if (_isDownloading || _isChecking) return;
            _isChecking = true;
            UpdateLaunchButtonText();
            SetDefaultStatus("Checking for updates...");

            ThreadPool.QueueUserWorkItem(delegate
            {
                string body = null;
                bool ok = false;
                try
                {
                    HttpWebRequest req = (HttpWebRequest)WebRequest.Create(LauncherLogic.GithubReleasesUrl);
                    req.Method = "GET";
                    req.UserAgent = "FamilyLauncher/2.0";
                    req.Accept = "application/vnd.github.v3+json";
                    req.Timeout = 15000;
                    using (HttpWebResponse resp = (HttpWebResponse)req.GetResponse())
                    {
                        if ((int)resp.StatusCode == 200)
                        {
                            using (StreamReader sr = new StreamReader(resp.GetResponseStream(), Encoding.UTF8))
                            {
                                body = sr.ReadToEnd();
                                ok = true;
                            }
                        }
                    }
                }
                catch
                {
                    ok = false;
                }

                SafeUiInvoke(delegate
                {
                    OnApiCompleted(ok, body);
                });
            });
        }

        private void OnApiCompleted(bool ok, string jsonText)
        {
            _isChecking = false;
            if (!ok)
            {
                SetDefaultStatus("Offline or unable to reach update server.");
                UpdateLaunchButtonText();
                return;
            }

            ReleaseInfo info = null;
            try
            {
                info = LauncherLogic.ParseLatestReleaseJson(jsonText);
            }
            catch
            {
                info = null;
            }

            if (info == null || string.IsNullOrEmpty(info.TagName))
            {
                SetDefaultStatus("Ready to play.");
                UpdateLaunchButtonText();
                return;
            }

            _remoteVersion = info.TagName;
            _remoteHtmlUrl = info.HtmlUrl;
            _remoteZipUrl = info.ZipUrl;
            _launcherUpdateAvailable = LauncherLogic.IsNewerLauncherAvailable(Application.ExecutablePath, info);

            ApplyGameUpdateStatus();
        }

        private void OnGetLauncherPressed()
        {
            if (!string.IsNullOrEmpty(_remoteHtmlUrl))
            {
                try
                {
                    Process.Start(_remoteHtmlUrl);
                }
                catch
                {
                }
            }
        }

        private void ApplyGameUpdateStatus()
        {
            bool exeExists = File.Exists(LauncherLogic.GetGameExePath(_customInstallDir));
            _updateNeeded = !string.IsNullOrEmpty(_remoteVersion) && (_installedVersion != _remoteVersion);

            if (!exeExists)
            {
                SetDefaultStatus(!string.IsNullOrEmpty(_remoteZipUrl)
                    ? "Game not installed yet. Click Download Game."
                    : "No Windows build found in latest release.");
            }
            else if (_updateNeeded && !string.IsNullOrEmpty(_remoteZipUrl))
            {
                SetDefaultStatus(string.Format("Update available: {0}", _remoteVersion));
            }
            else if (_launcherUpdateAvailable && !string.IsNullOrEmpty(_remoteHtmlUrl))
            {
                SetDefaultStatus("Launcher update available on GitHub.");
            }
            else
            {
                string shown = !string.IsNullOrEmpty(_installedVersion) ? _installedVersion : _remoteVersion;
                SetDefaultStatus(string.Format("Up to date ({0}).", shown));
            }
            UpdateLaunchButtonText();
        }

        private void OnLaunchPressed()
        {
            string pName = _nameInput != null ? _nameInput.Text.Trim() : "";
            if (string.IsNullOrEmpty(pName))
            {
                SetDefaultStatus("Please enter your call-sign first.");
                if (_nameInput != null) _nameInput.Focus();
                return;
            }
            SaveConfig();

            bool exeExists = File.Exists(LauncherLogic.GetGameExePath(_customInstallDir));
            if ((!exeExists || _updateNeeded) && !string.IsNullOrEmpty(_remoteZipUrl))
            {
                StartDownload(true);
                return;
            }

            if (!exeExists)
            {
                if (!string.IsNullOrEmpty(_remoteHtmlUrl))
                {
                    try { Process.Start(_remoteHtmlUrl); } catch { }
                }
                SetDefaultStatus("Game executable not found in game folder.");
                return;
            }

            LaunchGame(pName);
        }

        private void StartDownload(bool launchAfter)
        {
            _isDownloading = true;
            _launchAfterInstall = launchAfter;
            if (_browseBtn != null) _browseBtn.Enabled = false;
            _progressBar.Value = 0f;
            _progressBar.Visible = true;
            UpdateLaunchButtonText();
            SetDefaultStatus("Starting download...");

            string url = _remoteZipUrl;
            string zipPath = LauncherLogic.GetDownloadZipPath(_customInstallDir);
            string gameDir = LauncherLogic.GetGameDir(_customInstallDir);

            ThreadPool.QueueUserWorkItem(delegate
            {
                int httpCode = 0;
                bool downloadOk = false;
                bool extractOk = false;

                try
                {
                    string zipParent = Path.GetDirectoryName(zipPath);
                    if (!string.IsNullOrEmpty(zipParent) && !Directory.Exists(zipParent))
                    {
                        Directory.CreateDirectory(zipParent);
                    }

                    HttpWebRequest req = (HttpWebRequest)WebRequest.Create(url);
                    req.Method = "GET";
                    req.UserAgent = "FamilyLauncher/2.0";
                    req.AllowAutoRedirect = true;
                    req.Timeout = 30000;
                    req.ReadWriteTimeout = 60000;

                    using (HttpWebResponse resp = (HttpWebResponse)req.GetResponse())
                    {
                        httpCode = (int)resp.StatusCode;
                        if (httpCode >= 200 && httpCode < 400)
                        {
                            long total = resp.ContentLength;
                            long got = 0;
                            byte[] buffer = new byte[65536];
                            long lastUiTick = 0;

                            using (Stream remoteStream = resp.GetResponseStream())
                            using (FileStream fs = new FileStream(zipPath, FileMode.Create, FileAccess.Write, FileShare.None))
                            {
                                int read;
                                while ((read = remoteStream.Read(buffer, 0, buffer.Length)) > 0)
                                {
                                    fs.Write(buffer, 0, read);
                                    got += read;
                                    long now = Environment.TickCount;
                                    if (now - lastUiTick >= 80 || (total > 0 && got >= total))
                                    {
                                        lastUiTick = now;
                                        long gotSnap = got;
                                        long totalSnap = total;
                                        SafeUiInvoke(delegate
                                        {
                                            if (totalSnap > 0)
                                            {
                                                float pct = (float)((double)gotSnap / (double)totalSnap * 100.0);
                                                _progressBar.Value = pct;
                                                SetDefaultStatus(string.Format("Downloading... {0:0.0} / {1:0.0} MB",
                                                    gotSnap / 1048576.0, totalSnap / 1048576.0));
                                            }
                                            else
                                            {
                                                SetDefaultStatus(string.Format("Downloading... {0:0.0} MB",
                                                    gotSnap / 1048576.0));
                                            }
                                        });
                                    }
                                }
                            }
                            downloadOk = true;
                        }
                    }

                    if (downloadOk)
                    {
                        SafeUiInvoke(delegate
                        {
                            SetDefaultStatus("Extracting files...");
                        });
                        extractOk = LauncherLogic.ExtractZipToGameDir(zipPath, gameDir);
                    }
                }
                catch (WebException wex)
                {
                    HttpWebResponse errResp = wex.Response as HttpWebResponse;
                    if (errResp != null) httpCode = (int)errResp.StatusCode;
                    downloadOk = false;
                }
                catch
                {
                    downloadOk = false;
                }

                SafeUiInvoke(delegate
                {
                    OnDownloadFinished(downloadOk, extractOk, httpCode);
                });
            });
        }

        private void OnDownloadFinished(bool downloadOk, bool extractOk, int httpCode)
        {
            _isDownloading = false;
            _progressBar.Visible = false;
            if (_browseBtn != null) _browseBtn.Enabled = true;

            if (!downloadOk)
            {
                SetDefaultStatus(string.Format("Download failed (HTTP {0}).", httpCode));
                UpdateLaunchButtonText();
                return;
            }

            if (extractOk)
            {
                _installedVersion = _remoteVersion;
                _updateNeeded = false;
                SaveConfig();
                RefreshInstalledState();
                SetDefaultStatus(string.Format("Updated to {0}.", _installedVersion));
                if (_launchAfterInstall)
                {
                    string pName = _nameInput != null ? _nameInput.Text.Trim() : "";
                    LaunchGame(pName);
                }
            }
            else
            {
                SetDefaultStatus("Failed to extract archive.");
                UpdateLaunchButtonText();
            }
        }

        private void LaunchGame(string playerName)
        {
            string exePath = LauncherLogic.GetGameExePath(_customInstallDir);
            if (!File.Exists(exePath))
            {
                SetDefaultStatus(string.Format("Missing {0}", exePath));
                return;
            }

            try
            {
                string safeArg = playerName.Replace("\"", "");
                string args = safeArg.IndexOf(' ') >= 0
                    ? string.Format("-- \"--name={0}\"", safeArg)
                    : string.Format("-- --name={0}", safeArg);

                ProcessStartInfo psi = new ProcessStartInfo();
                psi.FileName = exePath;
                psi.Arguments = args;
                psi.WorkingDirectory = Path.GetDirectoryName(exePath);
                Process.Start(psi);
                if (_closeOnLaunchCheck == null || _closeOnLaunchCheck.Checked)
                {
                    Close();
                }
                else
                {
                    SetDefaultStatus("Game launched.");
                }
            }
            catch (Exception ex)
            {
                SetDefaultStatus("Launch error: " + ex.Message);
            }
        }

        private void SafeUiInvoke(MethodInvoker action)
        {
            if (IsDisposed || Disposing) return;
            try
            {
                if (InvokeRequired)
                {
                    BeginInvoke(action);
                }
                else
                {
                    action();
                }
            }
            catch
            {
            }
        }
    }
}
