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
using System.Runtime.InteropServices;
using System.Security.Cryptography;
using System.Text;
using System.Threading;
using System.Web.Script.Serialization;
using System.Windows.Forms;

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
            bool skipSelfUpdate = false;
            for (int i = 0; i < args.Length; i++)
            {
                if (string.Equals(args[i], "--self-test", StringComparison.OrdinalIgnoreCase))
                {
                    return RunSelfTest() ? 0 : 1;
                }
                if (string.Equals(args[i], "--skip-self-update", StringComparison.OrdinalIgnoreCase))
                {
                    skipSelfUpdate = true;
                }
                if (string.Equals(args[i], "--render-preview", StringComparison.OrdinalIgnoreCase) && i + 1 < args.Length)
                {
                    previewOutPath = args[i + 1];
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
                return RenderPreviewPng(previewOutPath) ? 0 : 1;
            }

            LauncherLogic.CleanupStaleLauncherFiles(Application.ExecutablePath);
            Application.Run(new LauncherForm(false, skipSelfUpdate));
            return 0;
        }

        private static bool RenderPreviewPng(string outPath)
        {
            try
            {
                string dir = Path.GetDirectoryName(outPath);
                if (!string.IsNullOrEmpty(dir) && !Directory.Exists(dir))
                {
                    Directory.CreateDirectory(dir);
                }
                using (LauncherForm form = new LauncherForm(true, true))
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
                cfg.LauncherAssetId = "849104740";
                cfg.Save(cfgPath);

                LauncherConfig loaded = LauncherConfig.Load(cfgPath);
                if (loaded.PlayerName != cfg.PlayerName ||
                    loaded.InstallDir != cfg.InstallDir ||
                    loaded.InstalledVersion != cfg.InstalledVersion ||
                    loaded.LauncherAssetId != cfg.LauncherAssetId)
                {
                    Console.Error.WriteLine("Config round-trip mismatch.");
                    return false;
                }

                string sampleJson = "[{\"tag_name\":\"v0.2.0-pre-alpha\",\"html_url\":\"https://example.com/rel\",\"assets\":[{\"name\":\"Family-Windows-v0.2.0-pre-alpha.zip\",\"browser_download_url\":\"https://example.com/win.zip\"},{\"name\":\"FamilyLauncher.exe\",\"id\":849104740,\"size\":37888,\"digest\":\"sha256:AABBCCDD\",\"browser_download_url\":\"https://example.com/FamilyLauncher.exe\"}]}]";
                ReleaseInfo parsed = LauncherLogic.ParseLatestReleaseJson(sampleJson);
                if (parsed == null ||
                    parsed.TagName != "v0.2.0-pre-alpha" ||
                    parsed.ZipUrl != "https://example.com/win.zip" ||
                    parsed.LauncherUrl != "https://example.com/FamilyLauncher.exe" ||
                    parsed.LauncherAssetId != "849104740" ||
                    parsed.LauncherSize != 37888 ||
                    parsed.LauncherSha256 != "aabbccdd")
                {
                    Console.Error.WriteLine("Release JSON parse failed.");
                    return false;
                }

                // Self-update SHA-256 & swap tests
                string exeDir = Path.Combine(tempDir, "launcher_swap");
                Directory.CreateDirectory(exeDir);
                string curExe = Path.Combine(exeDir, "FamilyLauncher.exe");
                string newExe = curExe + ".new";
                string badExe = curExe + ".bad";

                byte[] oldBytes = new byte[4500];
                oldBytes[0] = (byte)'M';
                oldBytes[1] = (byte)'Z';
                oldBytes[10] = 1;
                File.WriteAllBytes(curExe, oldBytes);

                byte[] newBytes = new byte[4600];
                newBytes[0] = (byte)'M';
                newBytes[1] = (byte)'Z';
                newBytes[10] = 2;
                File.WriteAllBytes(newExe, newBytes);

                byte[] badBytes = new byte[4600];
                badBytes[0] = (byte)'N';
                badBytes[1] = (byte)'O';
                File.WriteAllBytes(badExe, badBytes);

                string curHash = LauncherLogic.ComputeFileSha256(curExe);
                string newHash = LauncherLogic.ComputeFileSha256(newExe);

                ReleaseInfo matchInfo = new ReleaseInfo();
                matchInfo.LauncherUrl = "https://example.com/FamilyLauncher.exe";
                matchInfo.LauncherAssetId = "900";
                matchInfo.LauncherSize = oldBytes.Length;
                matchInfo.LauncherSha256 = curHash;
                if (LauncherLogic.NeedsLauncherSelfUpdate(curExe, matchInfo, ""))
                {
                    Console.Error.WriteLine("Self-update triggered unexpectedly when SHA-256 matched.");
                    return false;
                }

                ReleaseInfo updateInfo = new ReleaseInfo();
                updateInfo.LauncherUrl = "https://example.com/FamilyLauncher.exe";
                updateInfo.LauncherAssetId = "901";
                updateInfo.LauncherSize = newBytes.Length;
                updateInfo.LauncherSha256 = newHash;
                if (!LauncherLogic.NeedsLauncherSelfUpdate(curExe, updateInfo, "900"))
                {
                    Console.Error.WriteLine("Self-update failed to detect SHA-256 difference.");
                    return false;
                }

                if (LauncherLogic.SwapLauncherExecutable(curExe, badExe, updateInfo))
                {
                    Console.Error.WriteLine("Swap accepted invalid non-MZ file.");
                    return false;
                }

                if (!LauncherLogic.SwapLauncherExecutable(curExe, newExe, updateInfo))
                {
                    Console.Error.WriteLine("Swap rejected valid new launcher executable.");
                    return false;
                }

                if (!string.Equals(LauncherLogic.ComputeFileSha256(curExe), newHash, StringComparison.OrdinalIgnoreCase))
                {
                    Console.Error.WriteLine("Swapped executable SHA-256 mismatch.");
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
        public string LauncherUrl = "";
        public string LauncherAssetId = "";
        public long LauncherSize = 0;
        public string LauncherSha256 = "";
    }

    internal sealed class LauncherConfig
    {
        public string PlayerName = "";
        public string InstallDir = "";
        public string InstalledVersion = "";
        public string LauncherAssetId = "";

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
                    else if (key == "launcher_asset_id") cfg.LauncherAssetId = val;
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
            sb.Append("launcher_asset_id=").AppendLine(QuoteCfgValue(LauncherAssetId ?? ""));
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

    internal static class LauncherLogic
    {
        public const string GithubReleasesUrl = "https://api.github.com/repos/syzhn321-svg/family-game/releases?per_page=1";
        public const string ConfigFileName = "launcher.cfg";
        public const string DownloadZipName = "game_update.zip";
        public const string GameSubdir = "game";
        public const string GameExeName = "Family.exe";
        public const string LauncherExeName = "FamilyLauncher.exe";

        public static void CleanupStaleLauncherFiles(string currentExePath)
        {
            if (string.IsNullOrEmpty(currentExePath)) return;
            string[] stale = new string[] { currentExePath + ".old", currentExePath + ".new" };
            for (int i = 0; i < stale.Length; i++)
            {
                string path = stale[i];
                if (!File.Exists(path)) continue;
                try
                {
                    File.Delete(path);
                }
                catch
                {
                    try
                    {
                        Thread.Sleep(150);
                        if (File.Exists(path)) File.Delete(path);
                    }
                    catch
                    {
                    }
                }
            }
        }

        public static bool CanWriteDirectory(string dirPath)
        {
            try
            {
                if (string.IsNullOrEmpty(dirPath) || !Directory.Exists(dirPath)) return false;
                string probe = Path.Combine(dirPath, ".write_probe_" + Guid.NewGuid().ToString("N"));
                using (FileStream fs = File.Create(probe))
                {
                }
                File.Delete(probe);
                return true;
            }
            catch
            {
                return false;
            }
        }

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

        public static bool NeedsLauncherSelfUpdate(string currentExePath, ReleaseInfo info, string savedAssetId)
        {
            if (info == null || string.IsNullOrEmpty(info.LauncherUrl) || string.IsNullOrEmpty(currentExePath))
            {
                return false;
            }
            if (!File.Exists(currentExePath))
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
            if (!string.IsNullOrEmpty(info.LauncherAssetId) && !string.IsNullOrEmpty(savedAssetId))
            {
                return !string.Equals(info.LauncherAssetId, savedAssetId, StringComparison.Ordinal);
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

        public static bool SwapLauncherExecutable(string currentExePath, string downloadedNewPath, ReleaseInfo info)
        {
            try
            {
                if (string.IsNullOrEmpty(currentExePath) || string.IsNullOrEmpty(downloadedNewPath))
                {
                    return false;
                }
                if (!File.Exists(downloadedNewPath))
                {
                    return false;
                }

                FileInfo fi = new FileInfo(downloadedNewPath);
                if (fi.Length < 4096)
                {
                    return false;
                }
                if (info != null && info.LauncherSize > 0 && fi.Length != info.LauncherSize)
                {
                    return false;
                }

                using (FileStream fs = new FileStream(downloadedNewPath, FileMode.Open, FileAccess.Read, FileShare.Read))
                {
                    int b0 = fs.ReadByte();
                    int b1 = fs.ReadByte();
                    if (b0 != 'M' || b1 != 'Z')
                    {
                        return false;
                    }
                }

                if (info != null && !string.IsNullOrEmpty(info.LauncherSha256))
                {
                    string gotHash = ComputeFileSha256(downloadedNewPath);
                    if (!string.Equals(gotHash, info.LauncherSha256, StringComparison.OrdinalIgnoreCase))
                    {
                        return false;
                    }
                }

                string oldPath = currentExePath + ".old";
                if (File.Exists(oldPath))
                {
                    File.Delete(oldPath);
                }

                File.Move(currentExePath, oldPath);
                try
                {
                    File.Move(downloadedNewPath, currentExePath);
                }
                catch
                {
                    try
                    {
                        if (!File.Exists(currentExePath) && File.Exists(oldPath))
                        {
                            File.Move(oldPath, currentExePath);
                        }
                    }
                    catch
                    {
                    }
                    return false;
                }
                return true;
            }
            catch
            {
                return false;
            }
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
                            info.LauncherUrl = GetDictString(asset, "browser_download_url");
                            info.LauncherAssetId = GetDictString(asset, "id");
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
            int w = bounds.Width;
            int h = bounds.Height;
            if (w < 6 || h < 6) return;
            int a = Math.Min(armLen, Math.Min(w, h) / 2 - 1);
            int x0 = bounds.X;
            int y0 = bounds.Y;
            using (SolidBrush br = new SolidBrush(col))
            {
                // Top-Left
                g.FillRectangle(br, x0, y0, a, thick);
                g.FillRectangle(br, x0, y0, thick, a);
                // Top-Right
                g.FillRectangle(br, x0 + w - a, y0, a, thick);
                g.FillRectangle(br, x0 + w - thick, y0, thick, a);
                // Bottom-Left
                g.FillRectangle(br, x0, y0 + h - thick, a, thick);
                g.FillRectangle(br, x0, y0 + h - a, thick, a);
                // Bottom-Right
                g.FillRectangle(br, x0 + w - a, y0 + h - thick, a, thick);
                g.FillRectangle(br, x0 + w - thick, y0 + h - a, thick, a);
            }
        }
    }

    internal sealed class BwButton : Button
    {
        public bool Inverted = false;
        public bool DrawBrackets = true;
        public int BracketArm = 8;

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

            if (!Enabled)
            {
                bg = Inverted ? Color.FromArgb(145, 145, 145) : Color.FromArgb(10, 10, 12);
                border = Color.FromArgb(72, 72, 76);
                fg = Inverted ? Color.FromArgb(24, 24, 26) : Color.FromArgb(95, 95, 100);
            }
            else if (Inverted)
            {
                if (_pressed)
                {
                    bg = Color.FromArgb(198, 198, 198);
                    border = Color.FromArgb(235, 235, 235);
                    fg = Color.FromArgb(6, 6, 8);
                }
                else if (_hovered)
                {
                    bg = Color.FromArgb(255, 255, 255);
                    border = Color.FromArgb(255, 255, 255);
                    fg = Color.FromArgb(4, 4, 6);
                }
                else
                {
                    bg = Color.FromArgb(238, 238, 238);
                    border = Color.FromArgb(255, 255, 255);
                    fg = Color.FromArgb(10, 10, 12);
                }
            }
            else
            {
                if (_pressed)
                {
                    bg = Color.FromArgb(238, 238, 238);
                    border = Color.FromArgb(255, 255, 255);
                    fg = Color.FromArgb(10, 10, 12);
                }
                else if (_hovered)
                {
                    bg = Color.FromArgb(36, 36, 40);
                    border = Color.FromArgb(255, 255, 255);
                    fg = Color.FromArgb(255, 255, 255);
                }
                else
                {
                    bg = Color.FromArgb(11, 11, 13);
                    border = Color.FromArgb(92, 92, 98);
                    fg = Color.FromArgb(214, 214, 218);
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

            if (DrawBrackets && Enabled)
            {
                if (Inverted)
                {
                    Rectangle insetRect = new Rectangle(r.X + 4, r.Y + 4, r.Width - 8, r.Height - 8);
                    LauncherLogic.DrawCornerBrackets(g, insetRect, Math.Max(5, BracketArm - 2), 2, Color.FromArgb(16, 16, 18));
                }
                else
                {
                    Color bracketCol = _hovered ? Color.FromArgb(255, 255, 255) : Color.FromArgb(220, 220, 224);
                    LauncherLogic.DrawCornerBrackets(g, r, BracketArm, 2, bracketCol);
                }
            }

            TextFormatFlags flags = TextFormatFlags.HorizontalCenter | TextFormatFlags.VerticalCenter | TextFormatFlags.EndEllipsis | TextFormatFlags.NoPrefix;
            TextRenderer.DrawText(g, Text ?? "", Font, r, fg, flags);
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
            using (SolidBrush bg = new SolidBrush(Color.FromArgb(8, 8, 10)))
            {
                g.FillRectangle(bg, r);
            }
            if (_value > 0f)
            {
                int fillW = (int)Math.Round((r.Width - 4) * (_value / 100f));
                if (fillW > 0)
                {
                    using (SolidBrush fill = new SolidBrush(Color.FromArgb(238, 238, 240)))
                    {
                        g.FillRectangle(fill, 2, 2, fillW, Math.Max(1, r.Height - 4));
                    }
                    using (Pen tickPen = new Pen(Color.FromArgb(20, 20, 22), 1))
                    {
                        for (int x = 14; x < 2 + fillW; x += 14)
                        {
                            g.DrawLine(tickPen, x, 2, x, r.Height - 3);
                        }
                    }
                }
            }
            using (Pen pen = new Pen(Color.FromArgb(148, 148, 154), 1))
            {
                g.DrawRectangle(pen, 0, 0, Math.Max(1, r.Width - 1), Math.Max(1, r.Height - 1));
            }
        }
    }

    internal sealed class BorderPanel : Panel
    {
        public Color BorderColor = Color.FromArgb(95, 95, 102);
        public int BorderThickness = 1;
        public bool ShowCornerBrackets = false;
        public Color BracketColor = Color.FromArgb(245, 245, 245);
        public int BracketArm = 12;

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
            if (ShowCornerBrackets)
            {
                LauncherLogic.DrawCornerBrackets(e.Graphics, ClientRectangle, BracketArm, 2, BracketColor);
            }
        }
    }

    internal sealed class VhsCassettePanel : Panel
    {
        private float _reelAngle = 18f;
        public string TapeBadgeText = "TAPE 01 // VHS";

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

            // Outer recessed deck well
            using (SolidBrush deckBg = new SolidBrush(Color.FromArgb(8, 8, 10)))
            {
                g.FillRectangle(deckBg, r);
            }

            // Subtle scanline texture across deck background
            using (Pen scanPen = new Pen(Color.FromArgb(16, 255, 255, 255), 1))
            {
                for (int y = 3; y < r.Height - 2; y += 4)
                {
                    g.DrawLine(scanPen, 2, y, r.Width - 3, y);
                }
            }

            // Cassette housing geometry
            Rectangle shell = new Rectangle(12, 10, r.Width - 24, r.Height - 20);
            using (SolidBrush shellBg = new SolidBrush(Color.FromArgb(16, 16, 19)))
            {
                g.FillRectangle(shellBg, shell);
            }
            using (Pen shellBorder = new Pen(Color.FromArgb(132, 132, 138), 1))
            {
                g.DrawRectangle(shellBorder, shell);
            }

            // Corner mold notches / screws on cassette shell
            int screwSize = 4;
            using (SolidBrush screwBrush = new SolidBrush(Color.FromArgb(74, 74, 80)))
            {
                g.FillEllipse(screwBrush, shell.Left + 6, shell.Top + 6, screwSize, screwSize);
                g.FillEllipse(screwBrush, shell.Right - 10, shell.Top + 6, screwSize, screwSize);
                g.FillEllipse(screwBrush, shell.Left + 6, shell.Bottom - 10, screwSize, screwSize);
                g.FillEllipse(screwBrush, shell.Right - 10, shell.Bottom - 10, screwSize, screwSize);
            }

            // Top white adhesive tape label
            Rectangle labelRect = new Rectangle(shell.Left + 18, shell.Top + 10, shell.Width - 36, 70);
            using (SolidBrush labelBrush = new SolidBrush(Color.FromArgb(238, 238, 238)))
            {
                g.FillRectangle(labelBrush, labelRect);
            }
            using (Pen rulePen = new Pen(Color.FromArgb(196, 196, 200), 1))
            {
                g.DrawLine(rulePen, labelRect.Left + 8, labelRect.Bottom - 22, labelRect.Right - 8, labelRect.Bottom - 22);
            }
            using (Pen darkStripe = new Pen(Color.FromArgb(24, 24, 26), 2))
            {
                g.DrawLine(darkStripe, labelRect.Left, labelRect.Bottom - 2, labelRect.Right, labelRect.Bottom - 2);
            }

            using (Font titleFont = new Font("Consolas", 21f, FontStyle.Bold))
            using (Font subFont = new Font("Consolas", 8.5f, FontStyle.Bold))
            using (Font stampFont = new Font("Consolas", 8.5f, FontStyle.Bold))
            using (SolidBrush blackInk = new SolidBrush(Color.FromArgb(12, 12, 14)))
            using (SolidBrush midInk = new SolidBrush(Color.FromArgb(54, 54, 58)))
            {
                g.DrawString("F A M I L Y", titleFont, blackInk, new PointF(labelRect.Left + 10, labelRect.Top + 8));

                RectangleF badgeRect = new RectangleF(labelRect.Right - 160, labelRect.Top + 10, 150, 20);
                StringFormat rightFmt = new StringFormat();
                rightFmt.Alignment = StringAlignment.Far;
                g.DrawString(TapeBadgeText, stampFont, midInk, badgeRect, rightFmt);
                rightFmt.Dispose();

                g.DrawString("CO-OP SURVIVAL HORROR", subFont, midInk, new PointF(labelRect.Left + 12, labelRect.Bottom - 18));
            }

            // Lower tape window bay with two reels and central window
            int bayTop = labelRect.Bottom + 10;
            int bayH = shell.Bottom - bayTop - 10;
            Rectangle bayRect = new Rectangle(shell.Left + 18, bayTop, shell.Width - 36, bayH);
            using (SolidBrush bayBrush = new SolidBrush(Color.FromArgb(9, 9, 11)))
            {
                g.FillRectangle(bayBrush, bayRect);
            }
            using (Pen bayPen = new Pen(Color.FromArgb(90, 90, 96), 1))
            {
                g.DrawRectangle(bayPen, bayRect);
            }

            int reelRadius = Math.Max(18, Math.Min(24, (bayH - 12) / 2));
            int cy = bayRect.Top + bayRect.Height / 2;
            int leftCx = bayRect.Left + 56;
            int rightCx = bayRect.Right - 56;

            // Central magnetic tape guide window
            int winLeft = leftCx + reelRadius + 16;
            int winRight = rightCx - reelRadius - 16;
            if (winRight - winLeft > 30)
            {
                Rectangle winRect = new Rectangle(winLeft, cy - 13, winRight - winLeft, 26);
                using (SolidBrush winBg = new SolidBrush(Color.FromArgb(5, 5, 7)))
                {
                    g.FillRectangle(winBg, winRect);
                }
                using (Pen winBorder = new Pen(Color.FromArgb(128, 128, 134), 1))
                {
                    g.DrawRectangle(winBorder, winRect);
                }
                using (Pen tickPen = new Pen(Color.FromArgb(110, 110, 116), 1))
                {
                    int midX = winRect.Left + winRect.Width / 2;
                    g.DrawLine(tickPen, midX, winRect.Top + 4, midX, winRect.Bottom - 4);
                    g.DrawLine(tickPen, midX - 24, winRect.Top + 7, midX - 24, winRect.Bottom - 7);
                    g.DrawLine(tickPen, midX + 24, winRect.Top + 7, midX + 24, winRect.Bottom - 7);
                }
                using (Font gaugeFont = new Font("Consolas", 7.5f, FontStyle.Bold))
                using (SolidBrush gaugeInk = new SolidBrush(Color.FromArgb(156, 156, 162)))
                {
                    g.DrawString("E", gaugeFont, gaugeInk, new PointF(winRect.Left + 6, cy - 6));
                    g.DrawString("F", gaugeFont, gaugeInk, new PointF(winRect.Right - 16, cy - 6));
                }
            }

            DrawTapeReel(g, leftCx, cy, reelRadius, _reelAngle, 5);
            DrawTapeReel(g, rightCx, cy, reelRadius, _reelAngle + 25f, 3);

            // Outer frame border + white corner brackets
            g.SmoothingMode = SmoothingMode.None;
            using (Pen framePen = new Pen(Color.FromArgb(105, 105, 112), 1))
            {
                g.DrawRectangle(framePen, 0, 0, Math.Max(1, r.Width - 1), Math.Max(1, r.Height - 1));
            }
            LauncherLogic.DrawCornerBrackets(g, r, 12, 2, Color.FromArgb(245, 245, 245));
        }

        private static void DrawTapeReel(Graphics g, int cx, int cy, int outerR, float angleDeg, int tapeRingCount)
        {
            // Dark magnetic tape spool wrapped around reel
            int tapeR = outerR + 4;
            using (SolidBrush tapeBrush = new SolidBrush(Color.FromArgb(24, 24, 28)))
            {
                g.FillEllipse(tapeBrush, cx - tapeR, cy - tapeR, tapeR * 2, tapeR * 2);
            }
            using (Pen tapeEdgePen = new Pen(Color.FromArgb(72, 72, 78), 1))
            {
                g.DrawEllipse(tapeEdgePen, cx - tapeR, cy - tapeR, tapeR * 2, tapeR * 2);
                for (int t = 1; t <= tapeRingCount; t++)
                {
                    int rr = outerR + t;
                    if (rr < tapeR)
                    {
                        g.DrawEllipse(tapeEdgePen, cx - rr, cy - rr, rr * 2, rr * 2);
                    }
                }
            }

            // White reel hub
            using (SolidBrush hubBrush = new SolidBrush(Color.FromArgb(228, 228, 232)))
            {
                g.FillEllipse(hubBrush, cx - outerR, cy - outerR, outerR * 2, outerR * 2);
            }
            int innerR = Math.Max(6, outerR - 6);
            using (SolidBrush wellBrush = new SolidBrush(Color.FromArgb(14, 14, 16)))
            {
                g.FillEllipse(wellBrush, cx - innerR, cy - innerR, innerR * 2, innerR * 2);
            }

            // 6 rotating white teeth/spokes inside hub
            using (Pen toothPen = new Pen(Color.FromArgb(232, 232, 236), 2.2f))
            {
                for (int i = 0; i < 6; i++)
                {
                    double rad = (angleDeg + i * 60.0) * Math.PI / 180.0;
                    float x1 = cx + (float)(Math.Cos(rad) * 4.5);
                    float y1 = cy + (float)(Math.Sin(rad) * 4.5);
                    float x2 = cx + (float)(Math.Cos(rad) * (innerR + 1));
                    float y2 = cy + (float)(Math.Sin(rad) * (innerR + 1));
                    g.DrawLine(toothPen, x1, y1, x2, y2);
                }
            }

            using (SolidBrush pinBrush = new SolidBrush(Color.FromArgb(220, 220, 224)))
            {
                g.FillEllipse(pinBrush, cx - 3, cy - 3, 6, 6);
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
        private readonly bool _skipSelfUpdate;
        private System.Windows.Forms.Timer _vhsTimer;
        private int _tickCount = 0;
        private bool _recDotVisible = true;

        private Panel _headerBar;
        private Label _recLabel;
        private Label _clockLabel;
        private Label _versionLabel;
        private VhsCassettePanel _cassettePanel;
        private BorderPanel _nameFrame;
        private TextBox _nameInput;
        private TextBox _installPathInput;
        private BwButton _browseBtn;
        private Label _statusLabel;
        private VhsProgressBar _progressBar;
        private BwButton _playBtn;
        private BwButton _checkBtn;
        private BwButton _openFolderBtn;

        private string _customInstallDir = "";
        private string _installedVersion = "";
        private string _launcherAssetId = "";
        private string _remoteVersion = "";
        private string _remoteZipUrl = "";
        private string _remoteHtmlUrl = "";
        private bool _isChecking = false;
        private bool _isDownloading = false;
        private bool _isUpdatingLauncher = false;
        private bool _updateNeeded = false;
        private bool _launchAfterInstall = false;
        private bool _loadingUi = true;

        private readonly Color _bgDeep = Color.FromArgb(6, 6, 8);
        private readonly Color _bgPanel = Color.FromArgb(12, 12, 14);
        private readonly Color _bgInput = Color.FromArgb(6, 6, 8);
        private readonly Color _borderDim = Color.FromArgb(90, 90, 96);
        private readonly Color _borderBright = Color.FromArgb(245, 245, 248);

        public LauncherForm(bool previewMode, bool skipSelfUpdate)
        {
            _previewMode = previewMode;
            _skipSelfUpdate = skipSelfUpdate;
            Text = "FAMILY // PC LAUNCHER";
            FormBorderStyle = FormBorderStyle.None;
            MaximizeBox = false;
            StartPosition = FormStartPosition.CenterScreen;
            ClientSize = new Size(820, 480);
            BackColor = _bgDeep;
            ForeColor = Color.FromArgb(236, 236, 240);
            Font = new Font("Consolas", 9.5f, FontStyle.Regular);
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
            _loadingUi = false;
            RefreshInstalledState();

            if (_previewMode)
            {
                _statusLabel.Text = "TAPE READY // INSERTED IN DRIVE";
                _versionLabel.Text = string.IsNullOrEmpty(_installedVersion) ? "v0.2.0-pre-alpha" : _installedVersion;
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
            if (e.KeyCode == Keys.Escape && !_isDownloading && !_isUpdatingLauncher)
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

            using (Pen scanPen = new Pen(Color.FromArgb(14, 255, 255, 255), 1))
            {
                for (int y = 2; y < r.Height - 2; y += 4)
                {
                    g.DrawLine(scanPen, 2, y, r.Width - 3, y);
                }
            }

            using (Pen outerBorder = new Pen(Color.FromArgb(95, 95, 102), 1))
            {
                g.DrawRectangle(outerBorder, 0, 0, r.Width - 1, r.Height - 1);
            }

            Rectangle innerShell = new Rectangle(10, 10, r.Width - 20, r.Height - 20);
            using (Pen innerBorder = new Pen(Color.FromArgb(52, 52, 56), 1))
            {
                g.DrawRectangle(innerBorder, innerShell);
            }

            LauncherLogic.DrawCornerBrackets(g, new Rectangle(4, 4, r.Width - 8, r.Height - 8), 16, 2, Color.FromArgb(245, 245, 245));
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
                if (_tickCount % 12 == 0)
                {
                    _recDotVisible = !_recDotVisible;
                    if (_headerBar != null) _headerBar.Invalidate();
                }
                if (_tickCount % 20 == 0 && _clockLabel != null)
                {
                    _clockLabel.Text = DateTime.Now.ToString("MMM dd yyyy  HH:mm:ss").ToUpperInvariant();
                }
                if (_cassettePanel != null)
                {
                    if (_isDownloading || _isUpdatingLauncher)
                    {
                        _cassettePanel.AdvanceReels(9.0f);
                    }
                    else if (_isChecking)
                    {
                        _cassettePanel.AdvanceReels(4.0f);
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
            int innerW = rightMargin - leftMargin;

            // Top VHS OSD Bar (replaces default Windows title bar)
            _headerBar = new Panel();
            _headerBar.Bounds = new Rectangle(leftMargin, 18, innerW, 38);
            _headerBar.BackColor = _bgPanel;
            _headerBar.Paint += delegate(object s, PaintEventArgs pe)
            {
                Graphics g = pe.Graphics;
                g.SmoothingMode = SmoothingMode.AntiAlias;
                Color dotCol = (_isDownloading || _isUpdatingLauncher)
                    ? Color.FromArgb(245, 245, 245)
                    : (_recDotVisible ? Color.FromArgb(220, 38, 38) : Color.FromArgb(68, 18, 18));
                using (SolidBrush dotBrush = new SolidBrush(dotCol))
                {
                    g.FillEllipse(dotBrush, 12, 14, 10, 10);
                }
                g.SmoothingMode = SmoothingMode.None;
                using (Pen borderPen = new Pen(Color.FromArgb(84, 84, 90), 1))
                {
                    g.DrawRectangle(borderPen, 0, 0, _headerBar.Width - 1, _headerBar.Height - 1);
                }
            };
            _headerBar.MouseDown += delegate(object s, MouseEventArgs me) { BeginWindowDrag(me); };
            Controls.Add(_headerBar);

            _recLabel = new Label();
            _recLabel.Text = "REC  //  SP  CH-03";
            _recLabel.Bounds = new Rectangle(28, 1, 185, _headerBar.Height - 2);
            _recLabel.TextAlign = ContentAlignment.MiddleLeft;
            _recLabel.Font = new Font("Consolas", 9.5f, FontStyle.Bold);
            _recLabel.ForeColor = Color.FromArgb(240, 240, 244);
            _recLabel.MouseDown += delegate(object s, MouseEventArgs me) { BeginWindowDrag(me); };
            _headerBar.Controls.Add(_recLabel);

            _clockLabel = new Label();
            _clockLabel.Text = DateTime.Now.ToString("MMM dd yyyy  HH:mm:ss").ToUpperInvariant();
            _clockLabel.Bounds = new Rectangle(220, 1, 230, _headerBar.Height - 2);
            _clockLabel.TextAlign = ContentAlignment.MiddleLeft;
            _clockLabel.Font = new Font("Consolas", 9.5f, FontStyle.Regular);
            _clockLabel.ForeColor = Color.FromArgb(172, 172, 178);
            _clockLabel.MouseDown += delegate(object s, MouseEventArgs me) { BeginWindowDrag(me); };
            _headerBar.Controls.Add(_clockLabel);

            _versionLabel = new Label();
            _versionLabel.Text = "NO TAPE";
            _versionLabel.Bounds = new Rectangle(_headerBar.Width - 235, 1, 160, _headerBar.Height - 2);
            _versionLabel.TextAlign = ContentAlignment.MiddleRight;
            _versionLabel.Font = new Font("Consolas", 9.5f, FontStyle.Bold);
            _versionLabel.ForeColor = Color.FromArgb(242, 242, 246);
            _versionLabel.MouseDown += delegate(object s, MouseEventArgs me) { BeginWindowDrag(me); };
            _headerBar.Controls.Add(_versionLabel);

            BwButton minBtn = new BwButton();
            minBtn.Text = "_";
            minBtn.Bounds = new Rectangle(_headerBar.Width - 66, 7, 26, 24);
            minBtn.Font = new Font("Consolas", 9.5f, FontStyle.Bold);
            minBtn.DrawBrackets = false;
            minBtn.Click += delegate { WindowState = FormWindowState.Minimized; };
            _headerBar.Controls.Add(minBtn);

            BwButton closeBtn = new BwButton();
            closeBtn.Text = "X";
            closeBtn.Bounds = new Rectangle(_headerBar.Width - 34, 7, 26, 24);
            closeBtn.Font = new Font("Consolas", 9.5f, FontStyle.Bold);
            closeBtn.DrawBrackets = false;
            closeBtn.Click += delegate { if (!_isDownloading && !_isUpdatingLauncher) Close(); };
            _headerBar.Controls.Add(closeBtn);

            int bodyTop = _headerBar.Bottom + 16;
            int bodyBottom = ClientSize.Height - 24;
            int rightColW = 216;
            int rightColX = rightMargin - rightColW;
            int leftColW = rightColX - 24 - leftMargin;

            // Vertical divider
            Panel vsep = new Panel();
            vsep.Bounds = new Rectangle(rightColX - 13, bodyTop, 1, bodyBottom - bodyTop);
            vsep.BackColor = Color.FromArgb(62, 62, 68);
            Controls.Add(vsep);

            // Hero VHS Cassette Panel
            _cassettePanel = new VhsCassettePanel();
            _cassettePanel.Bounds = new Rectangle(leftMargin, bodyTop, leftColW, 182);
            _cassettePanel.DragMouseDown += delegate(object s, MouseEventArgs me) { BeginWindowDrag(me); };
            Controls.Add(_cassettePanel);

            // Call-Sign Input
            int nameLabelY = _cassettePanel.Bottom + 14;
            Label nameTitle = new Label();
            nameTitle.Text = "SURVIVOR CALL-SIGN";
            nameTitle.Bounds = new Rectangle(leftMargin, nameLabelY, leftColW, 16);
            nameTitle.Font = new Font("Consolas", 8.5f, FontStyle.Bold);
            nameTitle.ForeColor = Color.FromArgb(186, 186, 192);
            Controls.Add(nameTitle);

            _nameFrame = new BorderPanel();
            _nameFrame.Bounds = new Rectangle(leftMargin, nameLabelY + 19, leftColW, 38);
            _nameFrame.BackColor = _bgInput;
            _nameFrame.BorderColor = _borderDim;
            _nameFrame.BorderThickness = 1;
            Controls.Add(_nameFrame);

            _nameInput = new TextBox();
            _nameInput.Bounds = new Rectangle(10, 9, _nameFrame.Width - 20, 20);
            _nameInput.BorderStyle = BorderStyle.None;
            _nameInput.BackColor = _bgInput;
            _nameInput.ForeColor = Color.FromArgb(245, 245, 248);
            _nameInput.Font = new Font("Consolas", 10.5f, FontStyle.Regular);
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
            int installLabelY = _nameFrame.Bottom + 12;
            Label installTitle = new Label();
            installTitle.Text = "TAPE DRIVE LOCATION";
            installTitle.Bounds = new Rectangle(leftMargin, installLabelY, leftColW, 16);
            installTitle.Font = new Font("Consolas", 8.5f, FontStyle.Bold);
            installTitle.ForeColor = Color.FromArgb(186, 186, 192);
            Controls.Add(installTitle);

            int browseW = 92;
            BorderPanel pathFrame = new BorderPanel();
            pathFrame.Bounds = new Rectangle(leftMargin, installLabelY + 19, leftColW - browseW - 8, 34);
            pathFrame.BackColor = _bgInput;
            pathFrame.BorderColor = _borderDim;
            pathFrame.BorderThickness = 1;
            Controls.Add(pathFrame);

            _installPathInput = new TextBox();
            _installPathInput.Bounds = new Rectangle(10, 8, pathFrame.Width - 20, 18);
            _installPathInput.BorderStyle = BorderStyle.None;
            _installPathInput.BackColor = _bgInput;
            _installPathInput.ForeColor = Color.FromArgb(182, 182, 188);
            _installPathInput.Font = new Font("Consolas", 8.5f, FontStyle.Regular);
            _installPathInput.ReadOnly = true;
            _installPathInput.TabStop = false;
            pathFrame.Controls.Add(_installPathInput);

            _browseBtn = new BwButton();
            _browseBtn.Text = "BROWSE";
            _browseBtn.Bounds = new Rectangle(leftMargin + leftColW - browseW, installLabelY + 19, browseW, 34);
            _browseBtn.Font = new Font("Consolas", 9f, FontStyle.Bold);
            _browseBtn.BracketArm = 6;
            _browseBtn.Click += delegate { OnBrowsePressed(); };
            Controls.Add(_browseBtn);

            // Status & VHS Tracking Bar
            _statusLabel = new Label();
            _statusLabel.Text = "LOADING DRIVE STATUS...";
            _statusLabel.Bounds = new Rectangle(leftMargin, bodyBottom - 34, leftColW, 18);
            _statusLabel.Font = new Font("Consolas", 8.75f, FontStyle.Regular);
            _statusLabel.ForeColor = Color.FromArgb(204, 204, 210);
            Controls.Add(_statusLabel);

            _progressBar = new VhsProgressBar();
            _progressBar.Bounds = new Rectangle(leftMargin, bodyBottom - 12, leftColW, 12);
            _progressBar.Visible = false;
            Controls.Add(_progressBar);

            // Right Command Deck (Exact Inverted / Dark B&W Game UI Style)
            _playBtn = new BwButton();
            _playBtn.Inverted = true;
            _playBtn.BracketArm = 11;
            _playBtn.Text = "PLAY TAPE";
            _playBtn.Bounds = new Rectangle(rightColX, bodyTop, rightColW, 56);
            _playBtn.Font = new Font("Consolas", 11.5f, FontStyle.Bold);
            _playBtn.Click += delegate { OnLaunchPressed(); };
            Controls.Add(_playBtn);

            _checkBtn = new BwButton();
            _checkBtn.BracketArm = 9;
            _checkBtn.Text = "CHECK UPDATES";
            _checkBtn.Bounds = new Rectangle(rightColX, bodyTop + 68, rightColW, 42);
            _checkBtn.Font = new Font("Consolas", 9.5f, FontStyle.Bold);
            _checkBtn.Click += delegate { CheckForUpdates(); };
            Controls.Add(_checkBtn);

            _openFolderBtn = new BwButton();
            _openFolderBtn.BracketArm = 9;
            _openFolderBtn.Text = "OPEN FOLDER";
            _openFolderBtn.Bounds = new Rectangle(rightColX, bodyTop + 120, rightColW, 42);
            _openFolderBtn.Font = new Font("Consolas", 9.5f, FontStyle.Bold);
            _openFolderBtn.Click += delegate { OnOpenFolderPressed(); };
            Controls.Add(_openFolderBtn);

            BwButton ejectBtn = new BwButton();
            ejectBtn.BracketArm = 9;
            ejectBtn.Text = "EJECT";
            ejectBtn.Bounds = new Rectangle(rightColX, bodyBottom - 42, rightColW, 42);
            ejectBtn.Font = new Font("Consolas", 9.5f, FontStyle.Bold);
            ejectBtn.Click += delegate { if (!_isDownloading && !_isUpdatingLauncher) Close(); };
            Controls.Add(ejectBtn);

            AcceptButton = _playBtn;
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
            _launcherAssetId = cfg.LauncherAssetId;
        }

        private void SaveConfig()
        {
            LauncherConfig cfg = new LauncherConfig();
            cfg.PlayerName = _nameInput != null ? _nameInput.Text.Trim() : "";
            cfg.InstallDir = _customInstallDir;
            cfg.InstalledVersion = _installedVersion;
            cfg.LauncherAssetId = _launcherAssetId;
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
                    _versionLabel.Text = exeExists ? "TAPE READY" : "NO TAPE";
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
                _checkBtn.Enabled = !_isChecking && !_isDownloading && !_isUpdatingLauncher;
                _openFolderBtn.Top = exeExists ? (_checkBtn.Bottom + 10) : (_playBtn.Bottom + 12);
            }

            if (_recLabel != null)
            {
                if (_isDownloading || _isUpdatingLauncher)
                {
                    _recLabel.Text = "LOAD //  SP  CH-03";
                }
                else if (exeExists && !_updateNeeded)
                {
                    _recLabel.Text = "PLAY //  SP  CH-03";
                }
                else
                {
                    _recLabel.Text = "REC  //  SP  CH-03";
                }
            }

            if (_isUpdatingLauncher)
            {
                _playBtn.Enabled = false;
                _playBtn.Text = "UPDATING DECK...";
                return;
            }

            if (_isDownloading)
            {
                _playBtn.Enabled = false;
                _playBtn.Text = exeExists ? "UPDATING TAPE..." : "LOADING TAPE...";
                return;
            }

            _playBtn.Enabled = true;
            if (!exeExists)
            {
                _playBtn.Text = "DOWNLOAD TAPE";
            }
            else if (_updateNeeded && !string.IsNullOrEmpty(_remoteZipUrl))
            {
                _playBtn.Text = string.Format("UPDATE ({0})", _remoteVersion);
            }
            else
            {
                _playBtn.Text = "PLAY TAPE";
            }
        }

        private void OnBrowsePressed()
        {
            if (_isDownloading || _isUpdatingLauncher) return;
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
                        _statusLabel.Text = "NO TAPE AT SELECTED DRIVE. CLICK DOWNLOAD TAPE.";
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
            if (_isDownloading || _isUpdatingLauncher || _isChecking) return;
            _isChecking = true;
            UpdateLaunchButtonText();
            _statusLabel.Text = "SCANNING GITHUB RELEASE FEED...";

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
                _statusLabel.Text = "OFFLINE OR SIGNAL UNREACHABLE.";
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
                _statusLabel.Text = "READY FOR PLAYBACK.";
                UpdateLaunchButtonText();
                return;
            }

            _remoteVersion = info.TagName;
            _remoteHtmlUrl = info.HtmlUrl;
            _remoteZipUrl = info.ZipUrl;

            if (!_skipSelfUpdate && !_previewMode)
            {
                string exePath = Application.ExecutablePath;
                string exeDir = Path.GetDirectoryName(exePath);
                if (LauncherLogic.NeedsLauncherSelfUpdate(exePath, info, _launcherAssetId) && LauncherLogic.CanWriteDirectory(exeDir))
                {
                    StartLauncherSelfUpdate(info);
                    return;
                }
            }

            ApplyGameUpdateStatus();
        }

        private void ApplyGameUpdateStatus()
        {
            bool exeExists = File.Exists(LauncherLogic.GetGameExePath(_customInstallDir));
            _updateNeeded = !string.IsNullOrEmpty(_remoteVersion) && (_installedVersion != _remoteVersion);

            if (!exeExists)
            {
                _statusLabel.Text = !string.IsNullOrEmpty(_remoteZipUrl)
                    ? "NO TAPE INSTALLED. CLICK DOWNLOAD TAPE."
                    : "NO WINDOWS BUILD FOUND IN LATEST RELEASE.";
            }
            else if (_updateNeeded && !string.IsNullOrEmpty(_remoteZipUrl))
            {
                _statusLabel.Text = string.Format("NEW TAPE AVAILABLE: {0}", _remoteVersion);
            }
            else
            {
                string shown = !string.IsNullOrEmpty(_installedVersion) ? _installedVersion : _remoteVersion;
                _statusLabel.Text = string.Format("TAPE UP TO DATE ({0}).", shown);
            }
            UpdateLaunchButtonText();
        }

        private void StartLauncherSelfUpdate(ReleaseInfo info)
        {
            _isUpdatingLauncher = true;
            if (_browseBtn != null) _browseBtn.Enabled = false;
            _progressBar.Value = 0f;
            _progressBar.Visible = true;
            UpdateLaunchButtonText();
            _statusLabel.Text = "UPDATING LAUNCHER...";

            string currentExe = Application.ExecutablePath;
            string newPath = currentExe + ".new";

            ThreadPool.QueueUserWorkItem(delegate
            {
                bool swapped = false;
                try
                {
                    HttpWebRequest req = (HttpWebRequest)WebRequest.Create(info.LauncherUrl);
                    req.Method = "GET";
                    req.UserAgent = "FamilyLauncher/2.0";
                    req.AllowAutoRedirect = true;
                    req.Timeout = 20000;
                    req.ReadWriteTimeout = 30000;

                    using (HttpWebResponse resp = (HttpWebResponse)req.GetResponse())
                    {
                        int code = (int)resp.StatusCode;
                        if (code >= 200 && code < 400)
                        {
                            long total = resp.ContentLength;
                            long got = 0;
                            byte[] buffer = new byte[32768];
                            using (Stream remoteStream = resp.GetResponseStream())
                            using (FileStream fs = new FileStream(newPath, FileMode.Create, FileAccess.Write, FileShare.None))
                            {
                                int read;
                                while ((read = remoteStream.Read(buffer, 0, buffer.Length)) > 0)
                                {
                                    fs.Write(buffer, 0, read);
                                    got += read;
                                    if (total > 0)
                                    {
                                        float pct = (float)((double)got / (double)total * 100.0);
                                        SafeUiInvoke(delegate { _progressBar.Value = pct; });
                                    }
                                }
                            }
                            swapped = LauncherLogic.SwapLauncherExecutable(currentExe, newPath, info);
                        }
                    }
                }
                catch
                {
                    swapped = false;
                }

                if (!swapped)
                {
                    try { if (File.Exists(newPath)) File.Delete(newPath); } catch { }
                }

                SafeUiInvoke(delegate
                {
                    OnLauncherSelfUpdateFinished(swapped, info.LauncherAssetId);
                });
            });
        }

        private void OnLauncherSelfUpdateFinished(bool swapped, string newAssetId)
        {
            _isUpdatingLauncher = false;
            _progressBar.Visible = false;
            if (_browseBtn != null) _browseBtn.Enabled = true;

            if (swapped)
            {
                _launcherAssetId = newAssetId ?? "";
                SaveConfig();
                try
                {
                    ProcessStartInfo psi = new ProcessStartInfo();
                    psi.FileName = Application.ExecutablePath;
                    psi.Arguments = "--skip-self-update";
                    psi.WorkingDirectory = Path.GetDirectoryName(Application.ExecutablePath);
                    Process.Start(psi);
                    Close();
                    return;
                }
                catch
                {
                }
            }

            ApplyGameUpdateStatus();
        }

        private void OnLaunchPressed()
        {
            string pName = _nameInput != null ? _nameInput.Text.Trim() : "";
            if (string.IsNullOrEmpty(pName))
            {
                _statusLabel.Text = "ENTER SURVIVOR CALL-SIGN BEFORE PLAYBACK.";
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
                _statusLabel.Text = "MISSING EXECUTABLE IN GAME FOLDER.";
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
            _statusLabel.Text = "INITIALIZING TAPE TRANSFER...";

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
                                                _statusLabel.Text = string.Format("TRANSFERRING TAPE... {0:0.0} / {1:0.0} MB",
                                                    gotSnap / 1048576.0, totalSnap / 1048576.0);
                                            }
                                            else
                                            {
                                                _statusLabel.Text = string.Format("TRANSFERRING TAPE... {0:0.0} MB",
                                                    gotSnap / 1048576.0);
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
                            _statusLabel.Text = "UNPACKING TAPE ARCHIVE...";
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
                _statusLabel.Text = string.Format("TRANSFER FAILED (HTTP {0}).", httpCode);
                UpdateLaunchButtonText();
                return;
            }

            if (extractOk)
            {
                _installedVersion = _remoteVersion;
                _updateNeeded = false;
                SaveConfig();
                RefreshInstalledState();
                _statusLabel.Text = string.Format("UPDATED TO {0}.", _installedVersion);
                if (_launchAfterInstall)
                {
                    string pName = _nameInput != null ? _nameInput.Text.Trim() : "";
                    LaunchGame(pName);
                }
            }
            else
            {
                _statusLabel.Text = "ARCHIVE EXTRACTION FAILED.";
                UpdateLaunchButtonText();
            }
        }

        private void LaunchGame(string playerName)
        {
            string exePath = LauncherLogic.GetGameExePath(_customInstallDir);
            if (!File.Exists(exePath))
            {
                _statusLabel.Text = string.Format("MISSING {0}", exePath);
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
                Close();
            }
            catch (Exception ex)
            {
                _statusLabel.Text = "LAUNCH ERROR: " + ex.Message;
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
