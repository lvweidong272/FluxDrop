using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.Drawing;
using System.Drawing.Imaging;
using System.IO;
using System.Linq;
using System.Net;
using System.Net.Http;
using System.Net.Sockets;
using System.Runtime.InteropServices;
using System.Security.Cryptography;
using System.Text;
using System.Threading.Tasks;
using System.Web.Script.Serialization;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Input;
using System.Windows.Media;
using System.Windows.Media.Imaging;
using System.Windows.Shapes;
using System.Windows.Threading;

using WColor = System.Windows.Media.Color;
using WBrush = System.Windows.Media.Brush;
using WSolidBrush = System.Windows.Media.SolidColorBrush;
using WLinearBrush = System.Windows.Media.LinearGradientBrush;
using WPoint = System.Windows.Point;
using WPath = System.IO.Path;

public class SyncItemModel {
    public string id { get; set; }
    public string type { get; set; }
    public string title { get; set; }
    public string content { get; set; }
    public string domain { get; set; }
    public string fileExt { get; set; }
    public string originalFileName { get; set; }
    public double sizeMB { get; set; }
    public long createdAtMs { get; set; }
    public double? ttlHours { get; set; }
    public long? expiresAtMs { get; set; }
    public bool pinned { get; set; }
    public bool topped { get; set; }
    public string sha256 { get; set; }
    public bool hasBlob { get; set; }
    public string previewBase64 { get; set; }
    public string originDevice { get; set; }
    public long updatedAtMs { get; set; }
}

public class VaultPullModel {
    public bool ok { get; set; }
    public List<SyncItemModel> items { get; set; }
    public List<string> deletedIds { get; set; }
}

public class FluxDropPCWindow : Window {
    [DllImport("user32.dll")]
    private static extern bool SetProcessDPIAware();

    private const double AUTO_SYNC_MAX_MB = 2.0;
    private readonly HttpClient http = new HttpClient() { Timeout = TimeSpan.FromSeconds(60) };
    private readonly JavaScriptSerializer json = new JavaScriptSerializer() { MaxJsonLength = 64 * 1024 * 1024 };

    private string appDir;
    private string downloadsDir;
    private string configPath;
    private string syncKey = "KEVIN-8899";
    private string syncEndpoint = "http://127.0.0.1:5178";
    private string activeFilter = "all";
    private bool isDark = true;
    private List<SyncItemModel> items = new List<SyncItemModel>();

    // UI Controls
    private TextBox txtSyncKey;
    private TextBox txtEndpoint;
    private TextBlock lblStatus;
    private TextBlock lblLanAddress;
    private TextBox txtSearch;
    private TextBox txtComposer;
    private StackPanel pnlFilters;
    private StackPanel pnlCards;
    private Border dropOverlay;
    private Border toastBanner;
    private TextBlock lblToast;
    private DispatcherTimer pollTimer;
    private DispatcherTimer toastTimer;

    [STAThread]
    public static void Main() {
        try { SetProcessDPIAware(); } catch { }
        Application app = new Application();
        app.Run(new FluxDropPCWindow());
    }

    public FluxDropPCWindow() {
        appDir = AppDomain.CurrentDomain.BaseDirectory;
        downloadsDir = WPath.Combine(appDir, "Downloads");
        configPath = WPath.Combine(appDir, "pc_settings.txt");
        Directory.CreateDirectory(downloadsDir);
        LoadConfig();
        EnsureLocalSyncHubRunning();

        Title = "闪存舱 FluxDrop · Windows 跨端桌面工作台 (by KevinStudio)";
        Width = 1160;
        Height = 760;
        MinWidth = 920;
        MinHeight = 620;
        WindowStartupLocation = WindowStartupLocation.CenterScreen;
        AllowDrop = true;

        string icoPath = WPath.Combine(appDir, "AppIcon.ico");
        if (File.Exists(icoPath)) {
            try { Icon = new BitmapImage(new Uri(icoPath, UriKind.Absolute)); } catch { }
        }

        PreviewKeyDown += OnWindowKeyDown;
        DragEnter += (s, e) => {
            if (e.Data.GetDataPresent(DataFormats.FileDrop)) {
                e.Effects = DragDropEffects.Copy;
                dropOverlay.Visibility = Visibility.Visible;
            }
        };
        DragLeave += (s, e) => { dropOverlay.Visibility = Visibility.Collapsed; };
        Drop += async (s, e) => {
            dropOverlay.Visibility = Visibility.Collapsed;
            if (e.Data.GetDataPresent(DataFormats.FileDrop)) {
                string[] files = (string[])e.Data.GetData(DataFormats.FileDrop);
                if (files != null && files.Length > 0) {
                    await UploadFilesAsync(files);
                }
            }
        };

        BuildUI();

        pollTimer = new DispatcherTimer { Interval = TimeSpan.FromSeconds(3.5) };
        pollTimer.Tick += async (s, e) => await PullVaultAsync(true);
        pollTimer.Start();

        Loaded += async (s, e) => await PullVaultAsync(false);
    }

    private void LoadConfig() {
        if (File.Exists(configPath)) {
            try {
                string[] lines = File.ReadAllLines(configPath, Encoding.UTF8);
                if (lines.Length >= 1 && !string.IsNullOrWhiteSpace(lines[0])) syncKey = lines[0].Trim();
                if (lines.Length >= 2 && !string.IsNullOrWhiteSpace(lines[1])) syncEndpoint = lines[1].Trim();
                if (lines.Length >= 3) isDark = lines[2].Trim() != "light";
            } catch { }
        }
    }

    private void SaveConfig() {
        try {
            File.WriteAllLines(configPath, new[] { syncKey, syncEndpoint, isDark ? "dark" : "light" }, Encoding.UTF8);
        } catch { }
    }

    private void EnsureLocalSyncHubRunning() {
        try {
            using (TcpClient tcp = new TcpClient()) {
                var ar = tcp.BeginConnect("127.0.0.1", 5178, null, null);
                if (ar.AsyncWaitHandle.WaitOne(250) && tcp.Connected) return;
            }
            string hubScript = WPath.Combine(appDir, "sync-hub.mjs");
            if (File.Exists(hubScript)) {
                ProcessStartInfo psi = new ProcessStartInfo("node", "\"" + hubScript + "\"") {
                    WorkingDirectory = appDir,
                    CreateNoWindow = true,
                    UseShellExecute = false
                };
                Process.Start(psi);
            }
        } catch { }
    }

    private string GetLanUrl() {
        try {
            foreach (var ip in Dns.GetHostEntry(Dns.GetHostName()).AddressList) {
                if (ip.AddressFamily == AddressFamily.InterNetwork && !IPAddress.IsLoopback(ip)) {
                    string s = ip.ToString();
                    if (!s.StartsWith("198.18.") && !s.StartsWith("169.254."))
                        return "http://" + s + ":5178";
                }
            }
        } catch { }
        return "http://127.0.0.1:5178";
    }

    private WBrush Hex(string hex) {
        return new WSolidBrush((WColor)System.Windows.Media.ColorConverter.ConvertFromString(hex));
    }

    private WBrush AccentBrush() {
        var lg = new WLinearBrush { StartPoint = new WPoint(0, 0), EndPoint = new WPoint(1, 1) };
        if (isDark) {
            lg.GradientStops.Add(new GradientStop((WColor)System.Windows.Media.ColorConverter.ConvertFromString("#8B5CF6"), 0));
            lg.GradientStops.Add(new GradientStop((WColor)System.Windows.Media.ColorConverter.ConvertFromString("#4F46E5"), 1));
        } else {
            lg.GradientStops.Add(new GradientStop((WColor)System.Windows.Media.ColorConverter.ConvertFromString("#3B82F6"), 0));
            lg.GradientStops.Add(new GradientStop((WColor)System.Windows.Media.ColorConverter.ConvertFromString("#2563EB"), 1));
        }
        return lg;
    }

    private void BuildUI() {
        Background = Hex(isDark ? "#0B0D18" : "#F4F6FB");
        Grid root = new Grid();
        root.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(330) });
        root.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(1, GridUnitType.Star) });

        // ==================== LEFT SIDEBAR ====================
        Border sidebar = new Border {
            Background = Hex(isDark ? "#111425" : "#FFFFFF"),
            BorderBrush = Hex(isDark ? "#232946" : "#E2E8F0"),
            BorderThickness = new Thickness(0, 0, 1, 0),
            Padding = new Thickness(20, 22, 20, 18)
        };
        DockPanel sideDock = new DockPanel { LastChildFill = false };

        // Brand Header
        StackPanel brand = new StackPanel { Orientation = Orientation.Horizontal, Margin = new Thickness(0, 0, 0, 18) };
        string pngLogo = WPath.Combine(appDir, "..", "prototype", "apple-touch-icon.png");
        if (File.Exists(pngLogo)) {
            Border logoWrap = new Border { Width = 46, Height = 46, CornerRadius = new CornerRadius(12), Margin = new Thickness(0, 0, 12, 0), ClipToBounds = true };
            logoWrap.Child = new System.Windows.Controls.Image { Source = new BitmapImage(new Uri(WPath.GetFullPath(pngLogo))) };
            brand.Children.Add(logoWrap);
        }
        StackPanel brandTxt = new StackPanel();
        StackPanel titleRow = new StackPanel { Orientation = Orientation.Horizontal };
        titleRow.Children.Add(new TextBlock { Text = "闪存舱", FontSize = 24, FontWeight = FontWeights.ExtraBold, Foreground = Hex(isDark ? "#F8FAFC" : "#0F172A") });
        titleRow.Children.Add(new TextBlock { Text = " FluxDrop PC", FontSize = 15, FontWeight = FontWeights.Bold, Foreground = Hex(isDark ? "#A78BFA" : "#2563EB"), VerticalAlignment = VerticalAlignment.Bottom, Margin = new Thickness(4, 0, 0, 3) });
        brandTxt.Children.Add(titleRow);
        brandTxt.Children.Add(new TextBlock { Text = "直接拖入文件 · Ctrl+V 粘贴截图直传手机", FontSize = 12.5, Foreground = Hex(isDark ? "#94A3B8" : "#64748B"), Margin = new Thickness(0, 2, 0, 0) });
        brand.Children.Add(brandTxt);
        DockPanel.SetDock(brand, Dock.Top);
        sideDock.Children.Add(brand);

        // Sync Key Pairing Card
        Border syncCard = new Border {
            Background = Hex(isDark ? "#171C32" : "#F8FAFF"),
            BorderBrush = Hex(isDark ? "#283054" : "#E2E8F0"),
            BorderThickness = new Thickness(1),
            CornerRadius = new CornerRadius(18),
            Padding = new Thickness(14),
            Margin = new Thickness(0, 0, 0, 16)
        };
        StackPanel syncStack = new StackPanel();
        DockPanel syncHead = new DockPanel { Margin = new Thickness(0, 0, 0, 8) };
        syncHead.Children.Add(new TextBlock { Text = "跨端配对密钥 (Sync Key)", FontSize = 14, FontWeight = FontWeights.Bold, Foreground = Hex(isDark ? "#CBD5E1" : "#334155") });
        lblStatus = new TextBlock { Text = "连接中…", FontSize = 12.5, FontWeight = FontWeights.SemiBold, Foreground = Hex("#10B981"), HorizontalAlignment = HorizontalAlignment.Right };
        syncHead.Children.Add(lblStatus);
        syncStack.Children.Add(syncHead);

        txtSyncKey = MakeTextBox(syncKey, 16, true);
        syncStack.Children.Add(txtSyncKey);

        TextBlock epLabel = new TextBlock { Text = "同步中枢地址（局域网或免费云 Worker）：", FontSize = 12, Foreground = Hex(isDark ? "#94A3B8" : "#64748B"), Margin = new Thickness(0, 8, 0, 4) };
        syncStack.Children.Add(epLabel);
        txtEndpoint = MakeTextBox(syncEndpoint, 13.5, true);
        syncStack.Children.Add(txtEndpoint);

        Grid keyBtns = new Grid { Margin = new Thickness(0, 10, 0, 8) };
        keyBtns.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(1, GridUnitType.Star) });
        keyBtns.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(8) });
        keyBtns.ColumnDefinitions.Add(new ColumnDefinition { Width = GridLength.Auto });
        Button btnConnect = MakeButton("连接并同步", true, async () => {
            syncKey = txtSyncKey.Text.Trim();
            syncEndpoint = txtEndpoint.Text.Trim();
            SaveConfig();
            await PullVaultAsync(false);
            ShowToast("已连接同步舱：" + syncKey);
        });
        Button btnGen = MakeButton("生成密钥", false, async () => {
            string chars = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789";
            Random rnd = new Random();
            Func<string> seg = () => new string(Enumerable.Range(0, 4).Select(_ => chars[rnd.Next(chars.Length)]).ToArray());
            txtSyncKey.Text = "FD-" + seg() + "-" + seg();
            syncKey = txtSyncKey.Text;
            SaveConfig();
            await PullVaultAsync(false);
            ShowToast("已生成新专属密钥：" + syncKey);
        });
        Grid.SetColumn(btnConnect, 0);
        Grid.SetColumn(btnGen, 2);
        keyBtns.Children.Add(btnConnect);
        keyBtns.Children.Add(btnGen);
        syncStack.Children.Add(keyBtns);

        lblLanAddress = new TextBlock {
            Text = "手机配对填入地址：" + GetLanUrl(),
            FontSize = 12.5,
            Foreground = Hex(isDark ? "#38BDF8" : "#0284C7"),
            TextWrapping = TextWrapping.Wrap,
            Cursor = Cursors.Hand
        };
        lblLanAddress.MouseLeftButtonUp += (s, e) => {
            Clipboard.SetText(GetLanUrl());
            ShowToast("已复制手机配对地址到剪贴板");
        };
        syncStack.Children.Add(lblLanAddress);
        syncCard.Child = syncStack;
        DockPanel.SetDock(syncCard, Dock.Top);
        sideDock.Children.Add(syncCard);

        // Category Filters
        pnlFilters = new StackPanel { Margin = new Thickness(0, 0, 0, 12) };
        DockPanel.SetDock(pnlFilters, Dock.Top);
        sideDock.Children.Add(pnlFilters);

        // Colophon at bottom
        StackPanel colophon = new StackPanel { Margin = new Thickness(0, 12, 0, 0) };
        colophon.Children.Add(new TextBlock { Text = "by KevinStudio", FontSize = 13, FontWeight = FontWeights.Bold, Foreground = Hex(isDark ? "#94A3B8" : "#475569"), HorizontalAlignment = HorizontalAlignment.Center });
        colophon.Children.Add(new TextBlock { Text = "等待上架 iOS · 后续会适配 Android、HarmonyOS", FontSize = 11.5, Foreground = Hex(isDark ? "#64748B" : "#94A3B8"), HorizontalAlignment = HorizontalAlignment.Center, Margin = new Thickness(0, 2, 0, 0) });
        DockPanel.SetDock(colophon, Dock.Bottom);
        sideDock.Children.Add(colophon);

        sidebar.Child = sideDock;
        Grid.SetColumn(sidebar, 0);
        root.Children.Add(sidebar);

        // ==================== RIGHT MAIN WORKSPACE ====================
        Grid mainGrid = new Grid();
        DockPanel mainDock = new DockPanel();

        // Top Bar
        Border topBar = new Border {
            BorderBrush = Hex(isDark ? "#232946" : "#E2E8F0"),
            BorderThickness = new Thickness(0, 0, 0, 1),
            Padding = new Thickness(24, 16, 24, 16)
        };
        Grid topRow = new Grid();
        topRow.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(1, GridUnitType.Star) });
        topRow.ColumnDefinitions.Add(new ColumnDefinition { Width = GridLength.Auto });
        topRow.ColumnDefinitions.Add(new ColumnDefinition { Width = GridLength.Auto });
        topRow.ColumnDefinitions.Add(new ColumnDefinition { Width = GridLength.Auto });

        txtSearch = MakeTextBox("", 15.5, false, "搜索文字、取件码、链接或文件名…");
        txtSearch.TextChanged += (s, e) => RenderAll();
        Grid.SetColumn(txtSearch, 0);
        topRow.Children.Add(txtSearch);

        Button btnPaste = MakeButton("粘贴截图/剪贴板", false, async () => await PasteFromClipboardAsync());
        btnPaste.Margin = new Thickness(10, 0, 0, 0);
        Grid.SetColumn(btnPaste, 1);
        topRow.Children.Add(btnPaste);

        Button btnWeb = MakeButton("打开网页端", false, () => {
            Process.Start(new ProcessStartInfo("http://127.0.0.1:5178") { UseShellExecute = true });
        });
        btnWeb.Margin = new Thickness(8, 0, 0, 0);
        Grid.SetColumn(btnWeb, 2);
        topRow.Children.Add(btnWeb);

        Button btnTheme = MakeButton(isDark ? "极简浅色" : "暗夜流光", false, () => {
            isDark = !isDark;
            SaveConfig();
            BuildUI();
            RenderAll();
        });
        btnTheme.Margin = new Thickness(8, 0, 0, 0);
        Grid.SetColumn(btnTheme, 3);
        topRow.Children.Add(btnTheme);

        topBar.Child = topRow;
        DockPanel.SetDock(topBar, Dock.Top);
        mainDock.Children.Add(topBar);

        // Auto-Triage Composer Bar
        Border composer = new Border {
            Background = Hex(isDark ? "#161B30" : "#FFFFFF"),
            BorderBrush = Hex(isDark ? "#2A3358" : "#CBD5E1"),
            BorderThickness = new Thickness(1),
            CornerRadius = new CornerRadius(20),
            Margin = new Thickness(24, 16, 24, 10),
            Padding = new Thickness(14, 11, 14, 11)
        };
        Grid compGrid = new Grid();
        compGrid.ColumnDefinitions.Add(new ColumnDefinition { Width = GridLength.Auto });
        compGrid.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(1, GridUnitType.Star) });
        compGrid.ColumnDefinitions.Add(new ColumnDefinition { Width = GridLength.Auto });

        Button btnPickFile = MakeButton("选择图片 / 文件", false, async () => {
            var dlg = new Microsoft.Win32.OpenFileDialog { Multiselect = true, Title = "选择要存入跨端闪存舱的图片或文件" };
            if (dlg.ShowDialog() == true) {
                await UploadFilesAsync(dlg.FileNames);
            }
        });
        Grid.SetColumn(btnPickFile, 0);
        compGrid.Children.Add(btnPickFile);

        txtComposer = MakeTextBox("", 16, false, "输入文字、网页链接或取件码，按 Enter 直接同步至手机…");
        txtComposer.BorderThickness = new Thickness(0);
        txtComposer.Background = System.Windows.Media.Brushes.Transparent;
        txtComposer.Margin = new Thickness(10, 0, 10, 0);
        txtComposer.KeyDown += async (s, e) => { if (e.Key == Key.Enter) await SendTextAsync(); };
        Grid.SetColumn(txtComposer, 1);
        compGrid.Children.Add(txtComposer);

        Button btnSend = MakeButton("发送至闪存舱", true, async () => await SendTextAsync());
        Grid.SetColumn(btnSend, 2);
        compGrid.Children.Add(btnSend);
        composer.Child = compGrid;
        DockPanel.SetDock(composer, Dock.Top);
        mainDock.Children.Add(composer);

        // Card Scroll Feed
        ScrollViewer scroll = new ScrollViewer { VerticalScrollBarVisibility = ScrollBarVisibility.Auto, Padding = new Thickness(24, 6, 24, 28) };
        pnlCards = new StackPanel();
        scroll.Content = pnlCards;
        mainDock.Children.Add(scroll);
        mainGrid.Children.Add(mainDock);

        // Drag & Drop Overlay
        dropOverlay = new Border {
            Background = Hex("#DD0B0D18"),
            BorderBrush = Hex("#8B5CF6"),
            BorderThickness = new Thickness(3),
            CornerRadius = new CornerRadius(24),
            Margin = new Thickness(18),
            Visibility = Visibility.Collapsed
        };
        StackPanel dropTxt = new StackPanel { VerticalAlignment = VerticalAlignment.Center, HorizontalAlignment = HorizontalAlignment.Center };
        dropTxt.Children.Add(new TextBlock { Text = "松开鼠标，立即存入跨端闪存舱", FontSize = 26, FontWeight = FontWeights.ExtraBold, Foreground = System.Windows.Media.Brushes.White, HorizontalAlignment = HorizontalAlignment.Center });
        dropTxt.Children.Add(new TextBlock { Text = "小于 2 MB 自动秒同步 · 大文件自动生成 SHA-256 指纹供手机按需下载", FontSize = 15.5, Foreground = Hex("#CBD5E1"), Margin = new Thickness(0, 8, 0, 0), HorizontalAlignment = HorizontalAlignment.Center });
        dropOverlay.Child = dropTxt;
        mainGrid.Children.Add(dropOverlay);

        // Toast Pill
        toastBanner = new Border {
            Background = Hex("#F0090C16"),
            BorderBrush = Hex("#38BDF8"),
            BorderThickness = new Thickness(1),
            CornerRadius = new CornerRadius(20),
            Padding = new Thickness(18, 9, 18, 9),
            HorizontalAlignment = HorizontalAlignment.Center,
            VerticalAlignment = VerticalAlignment.Top,
            Margin = new Thickness(0, 14, 0, 0),
            Visibility = Visibility.Collapsed
        };
        lblToast = new TextBlock { FontSize = 14.5, FontWeight = FontWeights.SemiBold, Foreground = System.Windows.Media.Brushes.White };
        toastBanner.Child = lblToast;
        mainGrid.Children.Add(toastBanner);

        Grid.SetColumn(mainGrid, 1);
        root.Children.Add(mainGrid);
        Content = root;
    }

    private TextBox MakeTextBox(string initial, double fontSize, bool mono, string placeholder = "") {
        Grid wrap = new Grid();
        TextBox tb = new TextBox {
            Text = initial,
            FontSize = fontSize,
            FontWeight = mono ? FontWeights.Bold : FontWeights.Normal,
            FontFamily = mono ? new System.Windows.Media.FontFamily("Consolas, Microsoft YaHei UI") : new System.Windows.Media.FontFamily("Microsoft YaHei UI"),
            Foreground = Hex(isDark ? "#F8FAFC" : "#0F172A"),
            CaretBrush = Hex("#8B5CF6"),
            Background = Hex(isDark ? "#1E2540" : "#EEF2FA"),
            BorderBrush = Hex(isDark ? "#2E3860" : "#CBD5E1"),
            BorderThickness = new Thickness(1),
            Padding = new Thickness(11, 8, 11, 8),
            VerticalContentAlignment = VerticalAlignment.Center,
            Tag = placeholder
        };
        return tb;
    }

    private Button MakeButton(string text, bool primary, Action onClick) {
        Button b = new Button {
            Cursor = Cursors.Hand,
            BorderThickness = new Thickness(primary ? 0 : 1),
            BorderBrush = Hex(isDark ? "#2E3860" : "#CBD5E1"),
            Background = primary ? AccentBrush() : Hex(isDark ? "#1E2540" : "#EEF2FA"),
            Foreground = primary ? System.Windows.Media.Brushes.White : Hex(isDark ? "#F1F5F9" : "#1E293B"),
            Padding = new Thickness(14, 9, 14, 9),
            FontSize = 14,
            FontWeight = FontWeights.SemiBold,
            Content = text
        };
        ControlTemplate tpl = new ControlTemplate(typeof(Button));
        FrameworkElementFactory bd = new FrameworkElementFactory(typeof(Border));
        bd.SetValue(Border.BackgroundProperty, new TemplateBindingExtension(Button.BackgroundProperty));
        bd.SetValue(Border.BorderBrushProperty, new TemplateBindingExtension(Button.BorderBrushProperty));
        bd.SetValue(Border.BorderThicknessProperty, new TemplateBindingExtension(Button.BorderThicknessProperty));
        bd.SetValue(Border.CornerRadiusProperty, new CornerRadius(11));
        bd.SetValue(Border.PaddingProperty, new TemplateBindingExtension(Button.PaddingProperty));
        FrameworkElementFactory cp = new FrameworkElementFactory(typeof(ContentPresenter));
        cp.SetValue(ContentPresenter.HorizontalAlignmentProperty, HorizontalAlignment.Center);
        cp.SetValue(ContentPresenter.VerticalAlignmentProperty, VerticalAlignment.Center);
        bd.AppendChild(cp);
        tpl.VisualTree = bd;
        b.Template = tpl;
        b.Click += (s, e) => onClick();
        return b;
    }

    private void ShowToast(string msg) {
        lblToast.Text = msg;
        toastBanner.Visibility = Visibility.Visible;
        if (toastTimer == null) {
            toastTimer = new DispatcherTimer { Interval = TimeSpan.FromSeconds(2.6) };
            toastTimer.Tick += (s, e) => { toastBanner.Visibility = Visibility.Collapsed; toastTimer.Stop(); };
        }
        toastTimer.Stop();
        toastTimer.Start();
    }

    private async void OnWindowKeyDown(object sender, KeyEventArgs e) {
        if (e.Key == Key.V && (Keyboard.Modifiers & ModifierKeys.Control) == ModifierKeys.Control) {
            if (!(Keyboard.FocusedElement is TextBox)) {
                e.Handled = true;
                await PasteFromClipboardAsync();
            } else if (Clipboard.ContainsImage() || Clipboard.ContainsFileDropList()) {
                e.Handled = true;
                await PasteFromClipboardAsync();
            }
        }
    }

    private async Task PasteFromClipboardAsync() {
        if (Clipboard.ContainsFileDropList()) {
            var list = Clipboard.GetFileDropList();
            string[] arr = new string[list.Count];
            list.CopyTo(arr, 0);
            await UploadFilesAsync(arr);
            return;
        }
        if (Clipboard.ContainsImage()) {
            BitmapSource bmp = Clipboard.GetImage();
            if (bmp != null) {
                string tempImg = WPath.Combine(downloadsDir, "屏幕截图_" + DateTime.Now.ToString("HHmmss") + ".png");
                using (FileStream fs = new FileStream(tempImg, FileMode.Create)) {
                    PngBitmapEncoder enc = new PngBitmapEncoder();
                    enc.Frames.Add(BitmapFrame.Create(bmp));
                    enc.Save(fs);
                }
                await UploadFilesAsync(new[] { tempImg });
                return;
            }
        }
        if (Clipboard.ContainsText()) {
            txtComposer.Text = Clipboard.GetText();
            await SendTextAsync();
        }
    }

    private static string Sha256Hex(byte[] bytes) {
        using (var sha = SHA256.Create()) {
            byte[] hash = sha.ComputeHash(bytes);
            StringBuilder sb = new StringBuilder(64);
            foreach (byte b in hash) sb.Append(b.ToString("x2"));
            return sb.ToString();
        }
    }

    private string ComputeVaultId() {
        string norm = (syncKey ?? "").Trim().ToUpperInvariant();
        if (string.IsNullOrEmpty(norm)) return "";
        return Sha256Hex(Encoding.UTF8.GetBytes("FluxDropVaultV2::" + norm));
    }

    private string NormalizedEndpoint() {
        string ep = (syncEndpoint ?? "").Trim().TrimEnd('/');
        if (!ep.StartsWith("http://") && !ep.StartsWith("https://")) ep = "http://" + ep;
        return ep;
    }

    private string LocalSyncedFilePath(SyncItemModel item) {
        if (string.IsNullOrEmpty(item.sha256)) return null;
        string safeName = string.Join("_", (item.originalFileName ?? item.title ?? "file").Split(WPath.GetInvalidFileNameChars()));
        string path = WPath.Combine(downloadsDir, item.sha256.Substring(0, 8) + "_" + safeName);
        return File.Exists(path) ? path : null;
    }

    private async Task PullVaultAsync(bool silent) {
        string vid = ComputeVaultId();
        if (string.IsNullOrEmpty(vid)) return;
        try {
            var req = new HttpRequestMessage(HttpMethod.Get, NormalizedEndpoint() + "/api/v1/vault");
            req.Headers.Add("X-Vault-Id", vid);
            var resp = await http.SendAsync(req);
            resp.EnsureSuccessStatusCode();
            string body = await resp.Content.ReadAsStringAsync();
            var data = json.Deserialize<VaultPullModel>(body);
            items = data.items ?? new List<SyncItemModel>();
            lblStatus.Text = "已连接 (" + items.Count + " 项)";
            lblStatus.Foreground = Hex("#10B981");

            // Auto-download < 2MB files into PC Downloads folder silently!
            foreach (var it in items) {
                if (it.hasBlob && !string.IsNullOrEmpty(it.sha256) && it.sizeMB <= AUTO_SYNC_MAX_MB && LocalSyncedFilePath(it) == null) {
                    var bgDl = DownloadAndVerifyAsync(it, true);
                }
            }
            RenderAll();
        } catch {
            lblStatus.Text = "等待同步服务";
            lblStatus.Foreground = Hex("#F59E0B");
        }
    }

    private async Task SendTextAsync() {
        string raw = (txtComposer.Text ?? "").Trim();
        if (string.IsNullOrEmpty(raw)) return;
        string vid = ComputeVaultId();
        if (string.IsNullOrEmpty(vid)) { ShowToast("请先输入配对密钥"); return; }

        string type = "note";
        string title = raw.Split('\n')[0];
        if (title.Length > 26) title = title.Substring(0, 26) + "…";
        string content = raw;
        double ttl = 168;

        if (raw.StartsWith("http://") || raw.StartsWith("https://")) {
            type = "link";
            try { title = new Uri(raw).Host.Replace("www.", ""); } catch { title = "网页链接"; }
        } else if (raw.Length <= 48 && (raw.Contains("码") || raw.All(char.IsDigit))) {
            type = "code";
            ttl = 24;
            if (!raw.Contains("码")) title = "取件码：" + raw;
        }

        long now = DateTimeOffset.UtcNow.ToUnixTimeMilliseconds();
        var item = new SyncItemModel {
            id = Guid.NewGuid().ToString().ToLowerInvariant(),
            type = type,
            title = title,
            content = content,
            sizeMB = Math.Max(0.01, Encoding.UTF8.GetByteCount(raw) / 1048576.0),
            createdAtMs = now,
            ttlHours = ttl,
            expiresAtMs = now + (long)(ttl * 3600 * 1000),
            pinned = false,
            topped = false,
            hasBlob = false,
            originDevice = "Windows PC",
            updatedAtMs = now
        };
        txtComposer.Text = "";
        await PushItemAsync(item);
        ShowToast("已发送并同步至手机");
        await PullVaultAsync(true);
    }

    private string CreatePreviewBase64(string filePath) {
        try {
            using (var img = System.Drawing.Image.FromFile(filePath)) {
                double ratio = Math.Min(180.0 / img.Width, Math.Min(180.0 / img.Height, 1.0));
                int w = Math.Max(1, (int)(img.Width * ratio));
                int h = Math.Max(1, (int)(img.Height * ratio));
                using (var thumb = new Bitmap(w, h))
                using (var g = Graphics.FromImage(thumb))
                using (var ms = new MemoryStream()) {
                    g.InterpolationMode = System.Drawing.Drawing2D.InterpolationMode.HighQualityBicubic;
                    g.DrawImage(img, 0, 0, w, h);
                    thumb.Save(ms, ImageFormat.Jpeg);
                    return Convert.ToBase64String(ms.ToArray());
                }
            }
        } catch { return null; }
    }

    private async Task UploadFilesAsync(string[] paths) {
        string vid = ComputeVaultId();
        if (string.IsNullOrEmpty(vid)) { ShowToast("请先输入配对密钥"); return; }

        foreach (string fp in paths) {
            if (!File.Exists(fp)) continue;
            string name = WPath.GetFileName(fp);
            ShowToast("正在计算 SHA-256 哈希并上传：" + name);
            byte[] bytes = File.ReadAllBytes(fp);
            string sha = Sha256Hex(bytes);

            // Check deduplication via HEAD
            var headReq = new HttpRequestMessage(HttpMethod.Head, NormalizedEndpoint() + "/api/v1/blobs/" + sha);
            headReq.Headers.Add("X-Vault-Id", vid);
            var headResp = await http.SendAsync(headReq);
            if (headResp.StatusCode != HttpStatusCode.OK) {
                var putReq = new HttpRequestMessage(HttpMethod.Put, NormalizedEndpoint() + "/api/v1/blobs/" + sha);
                putReq.Headers.Add("X-Vault-Id", vid);
                putReq.Content = new ByteArrayContent(bytes);
                var putResp = await http.SendAsync(putReq);
                putResp.EnsureSuccessStatusCode();
            }

            string ext = (WPath.GetExtension(fp) ?? "").TrimStart('.').ToUpperInvariant();
            bool isImg = new[] { "JPG", "JPEG", "PNG", "WEBP", "BMP", "GIF" }.Contains(ext);
            string previewB64 = isImg ? CreatePreviewBase64(fp) : null;
            double mb = Math.Max(0.05, bytes.Length / 1048576.0);
            long now = DateTimeOffset.UtcNow.ToUnixTimeMilliseconds();

            // Cache copy in local Downloads by hash prefix so PC immediately recognizes it as local
            string localCopy = WPath.Combine(downloadsDir, sha.Substring(0, 8) + "_" + name);
            if (!File.Exists(localCopy)) { try { File.Copy(fp, localCopy, true); } catch { } }

            var item = new SyncItemModel {
                id = Guid.NewGuid().ToString().ToLowerInvariant(),
                type = isImg ? "image" : "file",
                title = name,
                content = (isImg ? "跨端图片" : "跨端文件") + " · " + mb.ToString("F2") + " MB · SHA-256: " + sha.Substring(0, 12) + "…",
                fileExt = ext,
                originalFileName = name,
                sizeMB = mb,
                createdAtMs = now,
                ttlHours = 168,
                expiresAtMs = now + 168L * 3600L * 1000L,
                pinned = false,
                topped = false,
                sha256 = sha,
                hasBlob = true,
                previewBase64 = previewB64,
                originDevice = "Windows PC",
                updatedAtMs = now
            };
            await PushItemAsync(item);
            ShowToast(mb > AUTO_SYNC_MAX_MB
                ? string.Format("大文件已就绪 ({0:F1} MB) · 手机端将按需询问下载", mb)
                : "已秒同步至手机：" + name);
        }
        await PullVaultAsync(true);
    }

    private async Task PushItemAsync(SyncItemModel item) {
        string vid = ComputeVaultId();
        var req = new HttpRequestMessage(HttpMethod.Post, NormalizedEndpoint() + "/api/v1/vault/upsert");
        req.Headers.Add("X-Vault-Id", vid);
        req.Content = new StringContent(json.Serialize(item), Encoding.UTF8, "application/json");
        await http.SendAsync(req);
    }

    private async Task DeleteItemAsync(string id) {
        string vid = ComputeVaultId();
        var req = new HttpRequestMessage(HttpMethod.Post, NormalizedEndpoint() + "/api/v1/vault/delete");
        req.Headers.Add("X-Vault-Id", vid);
        req.Content = new StringContent(json.Serialize(new { id = id }), Encoding.UTF8, "application/json");
        await http.SendAsync(req);
        ShowToast("已删除并同步");
        await PullVaultAsync(true);
    }

    private async Task<string> DownloadAndVerifyAsync(SyncItemModel item, bool silent) {
        if (string.IsNullOrEmpty(item.sha256)) return null;
        string existing = LocalSyncedFilePath(item);
        if (existing != null) return existing;

        if (!silent && item.sizeMB > AUTO_SYNC_MAX_MB) {
            var res = MessageBox.Show(
                string.Format("跨端文件「{0}」大小为 {1:F2} MB（超过 2 MB 自动免流阈值）。\n\n是否立即拉取到本地并执行 SHA-256 哈希完整性校验？", item.title, item.sizeMB),
                "按需下载大文件确认",
                MessageBoxButton.YesNo,
                MessageBoxImage.Question
            );
            if (res != MessageBoxResult.Yes) return null;
        }

        if (!silent) ShowToast("正在下载并执行 SHA-256 校验…");
        string vid = ComputeVaultId();
        var req = new HttpRequestMessage(HttpMethod.Get, NormalizedEndpoint() + "/api/v1/blobs/" + item.sha256);
        req.Headers.Add("X-Vault-Id", vid);
        var resp = await http.SendAsync(req);
        resp.EnsureSuccessStatusCode();
        byte[] bytes = await resp.Content.ReadAsByteArrayAsync();
        string actual = Sha256Hex(bytes);
        if (!string.Equals(actual, item.sha256, StringComparison.OrdinalIgnoreCase)) {
            if (!silent) MessageBox.Show("SHA-256 哈希校验不一致，已拦截损坏文件！", "安全校验拦截", MessageBoxButton.OK, MessageBoxImage.Error);
            return null;
        }

        string safeName = string.Join("_", (item.originalFileName ?? item.title ?? "download").Split(WPath.GetInvalidFileNameChars()));
        string outPath = WPath.Combine(downloadsDir, item.sha256.Substring(0, 8) + "_" + safeName);
        File.WriteAllBytes(outPath, bytes);
        if (!silent) {
            ShowToast("SHA-256 哈希校验通过！已存入 Downloads");
            RenderAll();
        }
        return outPath;
    }

    private string PromptRename(string current) {
        Window dlg = new Window {
            Title = "自定义重命名",
            Width = 420, Height = 190,
            WindowStartupLocation = WindowStartupLocation.CenterOwner,
            Owner = this, ResizeMode = ResizeMode.NoResize,
            Background = Hex(isDark ? "#161B30" : "#FFFFFF")
        };
        StackPanel sp = new StackPanel { Margin = new Thickness(20) };
        sp.Children.Add(new TextBlock { Text = "输入新的标题（修改后将自动同步至手机端）：", FontSize = 14.5, Foreground = Hex(isDark ? "#CBD5E1" : "#334155"), Margin = new Thickness(0, 0, 0, 10) });
        TextBox tb = MakeTextBox(current, 15.5, false);
        sp.Children.Add(tb);
        StackPanel btns = new StackPanel { Orientation = Orientation.Horizontal, HorizontalAlignment = HorizontalAlignment.Right, Margin = new Thickness(0, 16, 0, 0) };
        string result = null;
        Button ok = MakeButton("保存名称", true, () => { result = tb.Text.Trim(); dlg.Close(); });
        Button cancel = MakeButton("取消", false, () => dlg.Close());
        cancel.Margin = new Thickness(8, 0, 0, 0);
        btns.Children.Add(ok);
        btns.Children.Add(cancel);
        sp.Children.Add(btns);
        dlg.Content = sp;
        dlg.ShowDialog();
        return result;
    }

    private void RenderAll() {
        // 1. Filters
        pnlFilters.Children.Clear();
        var defs = new[] {
            Tuple.Create("all", "全部内容"),
            Tuple.Create("note", "文本与取件码"),
            Tuple.Create("link", "网页链接"),
            Tuple.Create("image", "图片与截图"),
            Tuple.Create("file", "跨端文件"),
            Tuple.Create("pinned", "永久保存")
        };
        foreach (var d in defs) {
            int cnt = items.Count(it => {
                if (d.Item1 == "all") return true;
                if (d.Item1 == "note") return it.type == "note" || it.type == "code";
                if (d.Item1 == "pinned") return it.pinned;
                return it.type == d.Item1;
            });
            bool active = activeFilter == d.Item1;
            Button fb = MakeButton(d.Item2 + "   (" + cnt + ")", active, () => { activeFilter = d.Item1; RenderAll(); });
            fb.HorizontalContentAlignment = HorizontalAlignment.Left;
            fb.Margin = new Thickness(0, 0, 0, 6);
            pnlFilters.Children.Add(fb);
        }

        // 2. Cards
        pnlCards.Children.Clear();
        string q = (txtSearch.Text ?? "").Trim().ToLowerInvariant();
        var filtered = items.Where(it => {
            if (activeFilter == "note" && !(it.type == "note" || it.type == "code")) return false;
            if (activeFilter == "link" && it.type != "link") return false;
            if (activeFilter == "image" && it.type != "image") return false;
            if (activeFilter == "file" && it.type != "file") return false;
            if (activeFilter == "pinned" && !it.pinned) return false;
            if (!string.IsNullOrEmpty(q) && !((it.title ?? "").ToLowerInvariant().Contains(q) || (it.content ?? "").ToLowerInvariant().Contains(q))) return false;
            return true;
        }).ToList();

        if (filtered.Count == 0) {
            pnlCards.Children.Add(new TextBlock {
                Text = "当前列表为空 · 直接将电脑文件拖入窗口、按 Ctrl+V 粘贴截图或在上方输入文字即可跨端同步",
                FontSize = 16,
                Foreground = Hex(isDark ? "#64748B" : "#94A3B8"),
                HorizontalAlignment = HorizontalAlignment.Center,
                Margin = new Thickness(0, 80, 0, 0)
            });
            return;
        }

        foreach (var it in filtered) {
            string localPath = LocalSyncedFilePath(it);
            bool isPendingLarge = it.hasBlob && it.sizeMB > AUTO_SYNC_MAX_MB && localPath == null;

            Border card = new Border {
                Background = Hex(isDark ? "#161B30" : "#FFFFFF"),
                BorderBrush = Hex(it.topped ? "#38BDF8" : (isDark ? "#262F52" : "#E2E8F0")),
                BorderThickness = new Thickness(1),
                CornerRadius = new CornerRadius(20),
                Padding = new Thickness(16, 14, 16, 14),
                Margin = new Thickness(0, 0, 0, 11)
            };
            Grid row = new Grid();
            row.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(56) });
            row.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(14) });
            row.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(1, GridUnitType.Star) });
            row.ColumnDefinitions.Add(new ColumnDefinition { Width = GridLength.Auto });

            // Left Tile / Thumbnail
            Border tile = new Border {
                Width = 54, Height = 54, CornerRadius = new CornerRadius(14),
                Background = Hex(isDark ? "#1E2644" : "#EEF2FA"), ClipToBounds = true
            };
            bool drewThumb = false;
            if (it.type == "image") {
                try {
                    BitmapImage bi = null;
                    if (localPath != null) {
                        bi = new BitmapImage();
                        bi.BeginInit();
                        bi.CacheOption = BitmapCacheOption.OnLoad;
                        bi.UriSource = new Uri(localPath);
                        bi.EndInit();
                    } else if (!string.IsNullOrEmpty(it.previewBase64)) {
                        byte[] raw = Convert.FromBase64String(it.previewBase64);
                        bi = new BitmapImage();
                        bi.BeginInit();
                        bi.CacheOption = BitmapCacheOption.OnLoad;
                        bi.StreamSource = new MemoryStream(raw);
                        bi.EndInit();
                    }
                    if (bi != null) {
                        tile.Child = new System.Windows.Controls.Image { Source = bi, Stretch = Stretch.UniformToFill };
                        drewThumb = true;
                    }
                } catch { }
            }
            if (!drewThumb) {
                string tag = it.type == "code" ? "码" : it.type == "link" ? "URL" : it.type == "image" ? "IMG" : it.type == "file" ? (it.fileExt ?? "FILE") : "TXT";
                tile.Child = new TextBlock { Text = tag, FontSize = 13.5, FontWeight = FontWeights.ExtraBold, Foreground = Hex(isDark ? "#A78BFA" : "#2563EB"), HorizontalAlignment = HorizontalAlignment.Center, VerticalAlignment = VerticalAlignment.Center };
            }
            Grid.SetColumn(tile, 0);
            row.Children.Add(tile);

            // Body
            StackPanel body = new StackPanel { VerticalAlignment = VerticalAlignment.Center };
            StackPanel tRow = new StackPanel { Orientation = Orientation.Horizontal };
            if (it.topped) {
                Border bTop = new Border { Background = Hex("#2238BDF8"), CornerRadius = new CornerRadius(6), Padding = new Thickness(6, 2, 6, 2), Margin = new Thickness(0, 0, 7, 0) };
                bTop.Child = new TextBlock { Text = "↑ 置顶", FontSize = 12, FontWeight = FontWeights.Bold, Foreground = Hex("#38BDF8") };
                tRow.Children.Add(bTop);
            }
            if (isPendingLarge) {
                Border bPend = new Border { Background = Hex("#338B5CF6"), CornerRadius = new CornerRadius(6), Padding = new Thickness(7, 2, 7, 2), Margin = new Thickness(0, 0, 7, 0) };
                bPend.Child = new TextBlock { Text = string.Format("待拉取 · {0:F1} MB", it.sizeMB), FontSize = 12, FontWeight = FontWeights.Bold, Foreground = Hex("#C4B5FD") };
                tRow.Children.Add(bPend);
            }
            tRow.Children.Add(new TextBlock { Text = it.title, FontSize = 17.5, FontWeight = FontWeights.Bold, Foreground = Hex(isDark ? "#F8FAFC" : "#0F172A"), TextTrimming = TextTrimming.CharacterEllipsis, MaxWidth = 460 });
            body.Children.Add(tRow);

            body.Children.Add(new TextBlock { Text = (it.content ?? "").Replace("\r\n", " ").Replace("\n", " "), FontSize = 14.5, Foreground = Hex(isDark ? "#94A3B8" : "#475569"), TextTrimming = TextTrimming.CharacterEllipsis, Margin = new Thickness(0, 3, 12, 3) });

            string life = it.pinned ? "永久保存" : "默认7天自动清理";
            if (!it.pinned && it.expiresAtMs.HasValue) {
                long rem = it.expiresAtMs.Value - DateTimeOffset.UtcNow.ToUnixTimeMilliseconds();
                life = rem <= 0 ? "已过期" : Math.Max(1, (int)Math.Ceiling(rem / 86400000.0)) + "天后过期";
            }
            body.Children.Add(new TextBlock {
                Text = string.Format("来自 {0} · {1}{2}", it.originDevice ?? "设备", life, !string.IsNullOrEmpty(it.sha256) ? " · SHA-256: " + it.sha256.Substring(0, 10) + "…" : ""),
                FontSize = 12.5,
                Foreground = it.pinned ? Hex("#F59E0B") : Hex(isDark ? "#64748B" : "#94A3B8")
            });
            Grid.SetColumn(body, 2);
            row.Children.Add(body);

            // Action Buttons
            StackPanel actions = new StackPanel { Orientation = Orientation.Horizontal, VerticalAlignment = VerticalAlignment.Center };
            var captured = it;
            if (it.hasBlob) {
                if (localPath != null) {
                    Button bOpen = MakeButton("打开文件位置", false, () => {
                        Process.Start("explorer.exe", "/select,\"" + localPath + "\"");
                    });
                    bOpen.Margin = new Thickness(4, 0, 0, 0);
                    actions.Children.Add(bOpen);
                } else {
                    Button bDl = MakeButton(string.Format("校验下载 ({0:F1}MB)", it.sizeMB), true, async () => {
                        string saved = await DownloadAndVerifyAsync(captured, false);
                        if (saved != null) Process.Start("explorer.exe", "/select,\"" + saved + "\"");
                    });
                    bDl.Margin = new Thickness(4, 0, 0, 0);
                    actions.Children.Add(bDl);
                }
            } else {
                Button bCopy = MakeButton("复制", false, () => {
                    Clipboard.SetText(captured.content ?? "");
                    ShowToast("已复制到电脑剪贴板");
                });
                bCopy.Margin = new Thickness(4, 0, 0, 0);
                actions.Children.Add(bCopy);
            }

            Button bRen = MakeButton("改名", false, async () => {
                string next = PromptRename(captured.title);
                if (!string.IsNullOrEmpty(next)) {
                    captured.title = next;
                    captured.updatedAtMs = DateTimeOffset.UtcNow.ToUnixTimeMilliseconds();
                    await PushItemAsync(captured);
                    await PullVaultAsync(true);
                }
            });
            bRen.Margin = new Thickness(6, 0, 0, 0);
            actions.Children.Add(bRen);

            Button btnTopAction = MakeButton(it.topped ? "取消置顶" : "置顶", false, async () => {
                captured.topped = !captured.topped;
                captured.updatedAtMs = DateTimeOffset.UtcNow.ToUnixTimeMilliseconds();
                await PushItemAsync(captured);
                await PullVaultAsync(true);
            });
            btnTopAction.Margin = new Thickness(6, 0, 0, 0);
            actions.Children.Add(btnTopAction);

            Button bPin = MakeButton(it.pinned ? "取消永存" : "永久保存", false, async () => {
                captured.pinned = !captured.pinned;
                captured.ttlHours = captured.pinned ? (double?)null : 168.0;
                captured.expiresAtMs = captured.pinned ? (long?)null : DateTimeOffset.UtcNow.ToUnixTimeMilliseconds() + 168L * 3600L * 1000L;
                captured.updatedAtMs = DateTimeOffset.UtcNow.ToUnixTimeMilliseconds();
                await PushItemAsync(captured);
                await PullVaultAsync(true);
            });
            bPin.Margin = new Thickness(6, 0, 0, 0);
            actions.Children.Add(bPin);

            Button bDel = MakeButton("删除", false, async () => await DeleteItemAsync(captured.id));
            bDel.Margin = new Thickness(6, 0, 0, 0);
            actions.Children.Add(bDel);

            Grid.SetColumn(actions, 3);
            row.Children.Add(actions);

            card.Child = row;
            pnlCards.Children.Add(card);
        }
    }
}
