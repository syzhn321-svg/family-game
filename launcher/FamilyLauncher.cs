using System;
using System.Collections;
using System.Collections.Generic;
using System.Diagnostics;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.IO;
using System.IO.Compression;
using System.Net;
using System.Runtime.InteropServices;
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

            for (int i = 0; i < args.Length; i++)
            {
                if (string.Equals(args[i], "--self-test", StringComparison.OrdinalIgnoreCase))
                {
                    return RunSelfTest() ? 0 : 1;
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
            Application.Run(new LauncherForm());
            return 0;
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
                cfg.Save(cfgPath);

                LauncherConfig loaded = LauncherConfig.Load(cfgPath);
                if (loaded.PlayerName != cfg.PlayerName ||
                    loaded.InstallDir != cfg.InstallDir ||
                    loaded.InstalledVersion != cfg.InstalledVersion)
                {
                    Console.Error.WriteLine("Config round-trip mismatch.");
                    return false;
                }

                string sampleJson = "[{\"tag_name\":\"v0.2.0-pre-alpha\",\"html_url\":\"https://example.com/rel\",\"assets\":[{\"name\":\"Family-Windows-v0.2.0-pre-alpha.zip\",\"browser_download_url\":\"https://example.com/win.zip\"}]}]";
                ReleaseInfo parsed = LauncherLogic.ParseLatestReleaseJson(sampleJson);
                if (parsed == null || parsed.TagName != "v0.2.0-pre-alpha" || parsed.ZipUrl != "https://example.com/win.zip")
                {
                    Console.Error.WriteLine("Release JSON parse failed.");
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
    }

    internal sealed class LauncherConfig
    {
        public string PlayerName = "";
        public string InstallDir = "";
        public string InstalledVersion = "";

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
                        if (assetName.EndsWith(".zip", StringComparison.OrdinalIgnoreCase))
                        {
                            info.ZipUrl = GetDictString(asset, "browser_download_url");
                            break;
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
    }

    internal sealed class AccentButton : Button
    {
        public Color NormalBg = Color.FromArgb(20, 24, 32);
        public Color HoverBg = Color.FromArgb(36, 43, 56);
        public Color DisabledBg = Color.FromArgb(14, 17, 23);
        public Color NormalBorder = Color.FromArgb(97, 112, 138);
        public Color HoverBorder = Color.FromArgb(219, 189, 107);
        public int NormalLeftWidth = 2;
        public int HoverLeftWidth = 4;
        public int NormalBorderWidth = 1;
        public int HoverBorderWidth = 1;

        private bool _hovered = false;
        private bool _pressed = false;

        public AccentButton()
        {
            SetStyle(ControlStyles.UserPaint | ControlStyles.AllPaintingInWmPaint | ControlStyles.OptimizedDoubleBuffer | ControlStyles.ResizeRedraw, true);
            TabStop = false;
            Cursor = Cursors.Hand;
            ForeColor = Color.FromArgb(232, 236, 244);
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
            Rectangle r = ClientRectangle;
            bool hot = Enabled && (_hovered || _pressed);

            Color bg = !Enabled ? DisabledBg : (hot ? HoverBg : NormalBg);
            Color border = !Enabled ? Color.FromArgb(52, 60, 74) : (hot ? HoverBorder : NormalBorder);
            int leftW = hot ? HoverLeftWidth : NormalLeftWidth;
            int borderW = hot ? HoverBorderWidth : NormalBorderWidth;

            using (SolidBrush bgBrush = new SolidBrush(bg))
            {
                g.FillRectangle(bgBrush, r);
            }

            using (SolidBrush brBrush = new SolidBrush(border))
            {
                g.FillRectangle(brBrush, 0, 0, leftW, r.Height);
                g.FillRectangle(brBrush, 0, 0, r.Width, borderW);
                g.FillRectangle(brBrush, r.Width - borderW, 0, borderW, r.Height);
                g.FillRectangle(brBrush, 0, r.Height - borderW, r.Width, borderW);
            }

            Color textCol = Enabled ? ForeColor : Color.FromArgb(120, 128, 140);
            TextFormatFlags flags = TextFormatFlags.HorizontalCenter | TextFormatFlags.VerticalCenter | TextFormatFlags.EndEllipsis | TextFormatFlags.NoPrefix;
            TextRenderer.DrawText(g, Text ?? "", Font, r, textCol, flags);
        }
    }

    internal sealed class GoldProgressBar : Control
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

        public GoldProgressBar()
        {
            SetStyle(ControlStyles.UserPaint | ControlStyles.AllPaintingInWmPaint | ControlStyles.OptimizedDoubleBuffer | ControlStyles.ResizeRedraw, true);
        }

        protected override void OnPaint(PaintEventArgs e)
        {
            Graphics g = e.Graphics;
            Rectangle r = ClientRectangle;
            using (SolidBrush bg = new SolidBrush(Color.FromArgb(20, 26, 36)))
            {
                g.FillRectangle(bg, r);
            }
            if (_value > 0f)
            {
                int fillW = (int)Math.Round((r.Width - 2) * (_value / 100f));
                if (fillW > 0)
                {
                    using (SolidBrush fill = new SolidBrush(Color.FromArgb(219, 189, 107)))
                    {
                        g.FillRectangle(fill, 1, 1, fillW, Math.Max(1, r.Height - 2));
                    }
                }
            }
            using (Pen pen = new Pen(Color.FromArgb(71, 84, 107), 1))
            {
                g.DrawRectangle(pen, 0, 0, Math.Max(1, r.Width - 1), Math.Max(1, r.Height - 1));
            }
        }
    }

    internal sealed class BorderPanel : Panel
    {
        public Color BorderColor = Color.FromArgb(66, 79, 102);
        public int BorderThickness = 1;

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

    internal sealed class LauncherForm : Form
    {
        [DllImport("dwmapi.dll")]
        private static extern int DwmSetWindowAttribute(IntPtr hwnd, int attr, ref int attrValue, int attrSize);

        [DllImport("user32.dll", CharSet = CharSet.Unicode)]
        private static extern IntPtr SendMessage(IntPtr hWnd, int msg, IntPtr wParam, string lParam);

        private const int EM_SETCUEBANNER = 0x1501;

        private Label _versionLabel;
        private BorderPanel _nameFrame;
        private TextBox _nameInput;
        private TextBox _installPathInput;
        private AccentButton _browseBtn;
        private Label _statusLabel;
        private GoldProgressBar _progressBar;
        private AccentButton _launchBtn;
        private AccentButton _checkBtn;
        private AccentButton _openFolderBtn;

        private string _customInstallDir = "";
        private string _installedVersion = "";
        private string _remoteVersion = "";
        private string _remoteZipUrl = "";
        private string _remoteHtmlUrl = "";
        private bool _isChecking = false;
        private bool _isDownloading = false;
        private bool _updateNeeded = false;
        private bool _launchAfterInstall = false;
        private bool _loadingUi = true;

        private readonly Color _bgOuter = Color.FromArgb(8, 9, 12);
        private readonly Color _bgFrame = Color.FromArgb(13, 15, 19);
        private readonly Color _bgTopBar = Color.FromArgb(19, 22, 29);
        private readonly Color _bgHero = Color.FromArgb(8, 10, 13);
        private readonly Color _bgInput = Color.FromArgb(8, 9, 12);
        private readonly Color _borderFrame = Color.FromArgb(92, 107, 133);
        private readonly Color _borderInput = Color.FromArgb(92, 107, 133);
        private readonly Color _gold = Color.FromArgb(219, 189, 107);

        public LauncherForm()
        {
            Text = "Family Launcher";
            FormBorderStyle = FormBorderStyle.FixedSingle;
            MaximizeBox = false;
            StartPosition = FormStartPosition.CenterScreen;
            ClientSize = new Size(800, 480);
            BackColor = _bgOuter;
            ForeColor = Color.FromArgb(232, 236, 244);
            Font = new Font("Segoe UI", 9.5f, FontStyle.Regular);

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
            CheckForUpdates();
        }

        protected override void OnHandleCreated(EventArgs e)
        {
            base.OnHandleCreated(e);
            try
            {
                int dark = 1;
                if (DwmSetWindowAttribute(Handle, 20, ref dark, sizeof(int)) != 0)
                {
                    DwmSetWindowAttribute(Handle, 19, ref dark, sizeof(int));
                }
            }
            catch
            {
            }

            if (_nameInput != null && _nameInput.IsHandleCreated)
            {
                SendMessage(_nameInput.Handle, EM_SETCUEBANNER, (IntPtr)1, "Enter your name...");
            }
        }

        private void BuildUi()
        {
            BorderPanel outerFrame = new BorderPanel();
            outerFrame.Bounds = new Rectangle(16, 16, ClientSize.Width - 32, ClientSize.Height - 32);
            outerFrame.BackColor = _bgFrame;
            outerFrame.BorderColor = _borderFrame;
            outerFrame.BorderThickness = 2;
            Controls.Add(outerFrame);

            // Top bar
            Panel topBar = new Panel();
            topBar.Bounds = new Rectangle(2, 2, outerFrame.Width - 4, 40);
            topBar.BackColor = _bgTopBar;
            topBar.Paint += delegate(object s, PaintEventArgs pe)
            {
                using (Pen p = new Pen(Color.FromArgb(77, 92, 117), 1))
                {
                    pe.Graphics.DrawLine(p, 0, topBar.Height - 1, topBar.Width, topBar.Height - 1);
                }
            };
            outerFrame.Controls.Add(topBar);

            Label barTitle = new Label();
            barTitle.Text = "FAMILY  //  PC LAUNCHER";
            barTitle.Bounds = new Rectangle(18, 0, 420, topBar.Height);
            barTitle.TextAlign = ContentAlignment.MiddleLeft;
            barTitle.Font = new Font("Segoe UI", 9.75f, FontStyle.Bold);
            barTitle.ForeColor = Color.FromArgb(209, 219, 235);
            topBar.Controls.Add(barTitle);

            _versionLabel = new Label();
            _versionLabel.Text = "";
            _versionLabel.Bounds = new Rectangle(topBar.Width - 260, 0, 242, topBar.Height);
            _versionLabel.TextAlign = ContentAlignment.MiddleRight;
            _versionLabel.Font = new Font("Segoe UI", 9.25f, FontStyle.Bold);
            _versionLabel.ForeColor = _gold;
            topBar.Controls.Add(_versionLabel);

            int bodyLeft = 22;
            int bodyTop = 60;
            int bodyBottom = outerFrame.Height - 20;
            int rightColW = 215;
            int rightColX = outerFrame.Width - 22 - rightColW;
            int leftColW = rightColX - 40 - bodyLeft;

            // Vertical divider between panes
            Panel vsep = new Panel();
            vsep.Bounds = new Rectangle(rightColX - 20, bodyTop, 1, bodyBottom - bodyTop);
            vsep.BackColor = Color.FromArgb(46, 54, 68);
            outerFrame.Controls.Add(vsep);

            // Hero Banner Box
            BorderPanel heroPanel = new BorderPanel();
            heroPanel.Bounds = new Rectangle(bodyLeft, bodyTop, leftColW, 120);
            heroPanel.BackColor = _bgHero;
            heroPanel.BorderColor = Color.FromArgb(66, 79, 102);
            heroPanel.BorderThickness = 1;
            outerFrame.Controls.Add(heroPanel);

            Label titleLbl = new Label();
            titleLbl.Text = "F A M I L Y";
            titleLbl.Bounds = new Rectangle(18, 12, heroPanel.Width - 36, 48);
            titleLbl.Font = new Font("Segoe UI", 26f, FontStyle.Bold);
            titleLbl.ForeColor = Color.FromArgb(242, 245, 250);
            heroPanel.Controls.Add(titleLbl);

            Label subLbl = new Label();
            subLbl.Text = "CO-OP SURVIVAL HORROR";
            subLbl.Bounds = new Rectangle(20, 64, heroPanel.Width - 40, 20);
            subLbl.Font = new Font("Segoe UI", 9f, FontStyle.Bold);
            subLbl.ForeColor = _gold;
            heroPanel.Controls.Add(subLbl);

            Label tagLbl = new Label();
            tagLbl.Text = "Laluan 189  |  Kandiez Beach Resort";
            tagLbl.Bounds = new Rectangle(20, 86, heroPanel.Width - 40, 20);
            tagLbl.Font = new Font("Segoe UI", 8.5f, FontStyle.Regular);
            tagLbl.ForeColor = Color.FromArgb(133, 148, 173);
            heroPanel.Controls.Add(tagLbl);

            // Player Name Input
            Label nameTitle = new Label();
            nameTitle.Text = "SURVIVOR CALL-SIGN";
            nameTitle.Bounds = new Rectangle(bodyLeft, bodyTop + 134, leftColW, 18);
            nameTitle.Font = new Font("Segoe UI", 8.5f, FontStyle.Bold);
            nameTitle.ForeColor = Color.FromArgb(158, 178, 209);
            outerFrame.Controls.Add(nameTitle);

            _nameFrame = new BorderPanel();
            _nameFrame.Bounds = new Rectangle(bodyLeft, bodyTop + 155, leftColW, 40);
            _nameFrame.BackColor = _bgInput;
            _nameFrame.BorderColor = _borderInput;
            _nameFrame.BorderThickness = 1;
            outerFrame.Controls.Add(_nameFrame);

            _nameInput = new TextBox();
            _nameInput.Bounds = new Rectangle(10, 9, _nameFrame.Width - 20, 22);
            _nameInput.BorderStyle = BorderStyle.None;
            _nameInput.BackColor = _bgInput;
            _nameInput.ForeColor = Color.FromArgb(238, 242, 248);
            _nameInput.Font = new Font("Segoe UI", 10.5f, FontStyle.Regular);
            _nameInput.MaxLength = 24;
            _nameInput.TextChanged += delegate
            {
                if (!_loadingUi) SaveConfig();
            };
            _nameInput.GotFocus += delegate
            {
                _nameFrame.BorderColor = _gold;
                _nameFrame.Invalidate();
            };
            _nameInput.LostFocus += delegate
            {
                _nameFrame.BorderColor = _borderInput;
                _nameFrame.Invalidate();
            };
            _nameFrame.Click += delegate { _nameInput.Focus(); };
            _nameFrame.Controls.Add(_nameInput);

            // Install Location
            Label installTitle = new Label();
            installTitle.Text = "INSTALL LOCATION";
            installTitle.Bounds = new Rectangle(bodyLeft, bodyTop + 210, leftColW, 18);
            installTitle.Font = new Font("Segoe UI", 8.5f, FontStyle.Bold);
            installTitle.ForeColor = Color.FromArgb(158, 178, 209);
            outerFrame.Controls.Add(installTitle);

            int browseW = 92;
            BorderPanel pathFrame = new BorderPanel();
            pathFrame.Bounds = new Rectangle(bodyLeft, bodyTop + 231, leftColW - browseW - 8, 36);
            pathFrame.BackColor = _bgInput;
            pathFrame.BorderColor = _borderInput;
            pathFrame.BorderThickness = 1;
            outerFrame.Controls.Add(pathFrame);

            _installPathInput = new TextBox();
            _installPathInput.Bounds = new Rectangle(10, 9, pathFrame.Width - 20, 18);
            _installPathInput.BorderStyle = BorderStyle.None;
            _installPathInput.BackColor = _bgInput;
            _installPathInput.ForeColor = Color.FromArgb(184, 194, 209);
            _installPathInput.Font = new Font("Segoe UI", 8.5f, FontStyle.Regular);
            _installPathInput.ReadOnly = true;
            _installPathInput.TabStop = false;
            pathFrame.Controls.Add(_installPathInput);

            _browseBtn = new AccentButton();
            _browseBtn.Text = "BROWSE";
            _browseBtn.Bounds = new Rectangle(bodyLeft + leftColW - browseW, bodyTop + 231, browseW, 36);
            _browseBtn.Font = new Font("Segoe UI", 8.5f, FontStyle.Bold);
            _browseBtn.NormalBorder = Color.FromArgb(97, 112, 138);
            _browseBtn.Click += delegate { OnBrowsePressed(); };
            outerFrame.Controls.Add(_browseBtn);

            // Status & Progress at bottom of left pane
            _statusLabel = new Label();
            _statusLabel.Text = "Checking for updates...";
            _statusLabel.Bounds = new Rectangle(bodyLeft, bodyBottom - 40, leftColW, 20);
            _statusLabel.Font = new Font("Segoe UI", 9f, FontStyle.Regular);
            _statusLabel.ForeColor = Color.FromArgb(194, 204, 219);
            outerFrame.Controls.Add(_statusLabel);

            _progressBar = new GoldProgressBar();
            _progressBar.Bounds = new Rectangle(bodyLeft, bodyBottom - 14, leftColW, 12);
            _progressBar.Visible = false;
            outerFrame.Controls.Add(_progressBar);

            // Right Command Stack
            _launchBtn = new AccentButton();
            _launchBtn.Text = "LAUNCH GAME";
            _launchBtn.Bounds = new Rectangle(rightColX, bodyTop, rightColW, 56);
            _launchBtn.Font = new Font("Segoe UI", 11f, FontStyle.Bold);
            _launchBtn.NormalBg = Color.FromArgb(36, 41, 54);
            _launchBtn.HoverBg = Color.FromArgb(56, 61, 77);
            _launchBtn.NormalBorder = Color.FromArgb(219, 189, 107);
            _launchBtn.HoverBorder = Color.FromArgb(245, 219, 143);
            _launchBtn.ForeColor = Color.FromArgb(245, 240, 224);
            _launchBtn.NormalLeftWidth = 5;
            _launchBtn.HoverLeftWidth = 6;
            _launchBtn.HoverBorderWidth = 2;
            _launchBtn.Click += delegate { OnLaunchPressed(); };
            outerFrame.Controls.Add(_launchBtn);

            _checkBtn = new AccentButton();
            _checkBtn.Text = "CHECK UPDATES";
            _checkBtn.Bounds = new Rectangle(rightColX, bodyTop + 66, rightColW, 44);
            _checkBtn.Font = new Font("Segoe UI", 9.5f, FontStyle.Bold);
            _checkBtn.Click += delegate { CheckForUpdates(); };
            outerFrame.Controls.Add(_checkBtn);

            _openFolderBtn = new AccentButton();
            _openFolderBtn.Text = "OPEN FOLDER";
            _openFolderBtn.Bounds = new Rectangle(rightColX, bodyTop + 120, rightColW, 44);
            _openFolderBtn.Font = new Font("Segoe UI", 9.5f, FontStyle.Bold);
            _openFolderBtn.Click += delegate { OnOpenFolderPressed(); };
            outerFrame.Controls.Add(_openFolderBtn);

            AccentButton exitBtn = new AccentButton();
            exitBtn.Text = "EXIT";
            exitBtn.Bounds = new Rectangle(rightColX, bodyBottom - 42, rightColW, 42);
            exitBtn.Font = new Font("Segoe UI", 9.5f, FontStyle.Bold);
            exitBtn.Click += delegate { Close(); };
            outerFrame.Controls.Add(exitBtn);

            AcceptButton = _launchBtn;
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
        }

        private void SaveConfig()
        {
            LauncherConfig cfg = new LauncherConfig();
            cfg.PlayerName = _nameInput != null ? _nameInput.Text.Trim() : "";
            cfg.InstallDir = _customInstallDir;
            cfg.InstalledVersion = _installedVersion;
            cfg.Save(LauncherLogic.GetConfigPath());
        }

        private void RefreshInstalledState()
        {
            if (_installPathInput != null)
            {
                _installPathInput.Text = LauncherLogic.GetGameDir(_customInstallDir);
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
                    _versionLabel.Text = exeExists ? "Installed" : "Not Installed";
                }
            }
            UpdateLaunchButtonText();
        }

        private void UpdateLaunchButtonText()
        {
            if (_launchBtn == null) return;
            bool exeExists = File.Exists(LauncherLogic.GetGameExePath(_customInstallDir));
            if (_checkBtn != null)
            {
                _checkBtn.Visible = exeExists;
                _checkBtn.Enabled = !_isChecking && !_isDownloading;
                _openFolderBtn.Top = exeExists ? (_checkBtn.Bottom + 10) : (_launchBtn.Bottom + 10);
            }

            if (_isDownloading)
            {
                _launchBtn.Enabled = false;
                _launchBtn.Text = exeExists ? "UPDATING..." : "DOWNLOADING...";
                return;
            }

            _launchBtn.Enabled = true;
            if (!exeExists)
            {
                _launchBtn.Text = "DOWNLOAD GAME";
            }
            else if (_updateNeeded && !string.IsNullOrEmpty(_remoteZipUrl))
            {
                _launchBtn.Text = string.Format("UPDATE & PLAY ({0})", _remoteVersion);
            }
            else
            {
                _launchBtn.Text = "LAUNCH GAME";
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
                        _statusLabel.Text = "Game not installed at selected location. Click Download Game.";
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
            _statusLabel.Text = "Checking GitHub for updates...";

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
                _statusLabel.Text = "Offline or unable to reach update server.";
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
                _statusLabel.Text = "Ready to launch.";
                UpdateLaunchButtonText();
                return;
            }

            _remoteVersion = info.TagName;
            _remoteHtmlUrl = info.HtmlUrl;
            _remoteZipUrl = info.ZipUrl;

            bool exeExists = File.Exists(LauncherLogic.GetGameExePath(_customInstallDir));
            _updateNeeded = !string.IsNullOrEmpty(_remoteVersion) && (_installedVersion != _remoteVersion);

            if (!exeExists)
            {
                _statusLabel.Text = !string.IsNullOrEmpty(_remoteZipUrl)
                    ? "Game not installed yet. Click Download Game."
                    : "No Windows build found in latest release.";
            }
            else if (_updateNeeded && !string.IsNullOrEmpty(_remoteZipUrl))
            {
                _statusLabel.Text = string.Format("Update available: {0}", _remoteVersion);
            }
            else
            {
                string shown = !string.IsNullOrEmpty(_installedVersion) ? _installedVersion : _remoteVersion;
                _statusLabel.Text = string.Format("Up to date ({0}).", shown);
            }
            UpdateLaunchButtonText();
        }

        private void OnLaunchPressed()
        {
            string pName = _nameInput != null ? _nameInput.Text.Trim() : "";
            if (string.IsNullOrEmpty(pName))
            {
                _statusLabel.Text = "Please enter your call-sign before launching.";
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
                _statusLabel.Text = "Game executable not found in game/ folder.";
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
            _statusLabel.Text = "Starting download...";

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
                                                _statusLabel.Text = string.Format("Downloading update... {0:0.0} / {1:0.0} MB",
                                                    gotSnap / 1048576.0, totalSnap / 1048576.0);
                                            }
                                            else
                                            {
                                                _statusLabel.Text = string.Format("Downloading update... {0:0.0} MB",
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
                            _statusLabel.Text = "Extracting game files...";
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
                _statusLabel.Text = string.Format("Download failed (HTTP {0}).", httpCode);
                UpdateLaunchButtonText();
                return;
            }

            if (extractOk)
            {
                _installedVersion = _remoteVersion;
                _updateNeeded = false;
                SaveConfig();
                RefreshInstalledState();
                _statusLabel.Text = string.Format("Updated to {0}.", _installedVersion);
                if (_launchAfterInstall)
                {
                    string pName = _nameInput != null ? _nameInput.Text.Trim() : "";
                    LaunchGame(pName);
                }
            }
            else
            {
                _statusLabel.Text = "Failed to extract update archive.";
                UpdateLaunchButtonText();
            }
        }

        private void LaunchGame(string playerName)
        {
            string exePath = LauncherLogic.GetGameExePath(_customInstallDir);
            if (!File.Exists(exePath))
            {
                _statusLabel.Text = string.Format("Missing {0}", exePath);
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
                _statusLabel.Text = "Launch error: " + ex.Message;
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
