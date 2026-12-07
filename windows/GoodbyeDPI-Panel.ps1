#requires -Version 5.1
<#
    GoodbyeDPI Türkiye - Kontrol Paneli

    Masaüstü kısayolundan açılan grafik arayüz:
      - Standart mod      : tüm sitelere DPI atlatma uygulanır
      - Güvenli Liste modu : yalnızca listedeki adreslere (ve alt alan adlarına) uygulanır
      - Kapat              : servis ve WinDivert sürücüsü kaldırılır
      - İnternet sağlayıcı ve yöntem seçimi (ayarlar.json içinde saklanır)
      - Strateji testi     : yöntemleri tek tek deneyip çalışanları listeler

    Seçilen mod "GoodbyeDPI" Windows servisi olarak otomatik başlatmayla kurulur,
    bu yüzden bilgisayar yeniden başlatıldığında da aynı ayarlarla çalışmaya devam eder.

    NOT: Bu dosya Türkçe karakterler içerdiği için UTF-8 (BOM'lu) olarak kaydedilmelidir.

    GoodbyeDPI Türkiye QOL - https://github.com/atiince/GoodbyeDPI-Turkey-QOL
    Bu dosya, projenin geri kalanı gibi Apache License 2.0 ile lisanslanmıştır (bkz. LICENSE).
#>

$ErrorActionPreference = 'Stop'

$ScriptPath   = $MyInvocation.MyCommand.Path
$Root         = Split-Path -Parent $ScriptPath
$ServiceName  = 'GoodbyeDPI'
$SettingsPath = Join-Path $Root 'ayarlar.json'
$ListPath     = Join-Path $Root 'guvenli_liste.txt'
$Arch         = if ([Environment]::Is64BitOperatingSystem) { 'x86_64' } else { 'x86' }
$ExePath      = Join-Path $Root "$Arch\goodbyedpi.exe"
$AppTitle     = 'GoodbyeDPI Türkiye Paneli'
$ShortcutName = 'GoodbyeDPI Paneli.lnk'

# ---------------------------------------------------------------------------
# Masaüstü kısayolu
# ---------------------------------------------------------------------------
function New-DesktopShortcut {
    param([switch]$Force)
    $desktop = [Environment]::GetFolderPath('Desktop')
    $lnkPath = Join-Path $desktop $ShortcutName
    if ((Test-Path -LiteralPath $lnkPath) -and -not $Force) { return $lnkPath }

    $shell = New-Object -ComObject WScript.Shell
    $lnk = $shell.CreateShortcut($lnkPath)
    $lnk.TargetPath       = Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'
    $lnk.Arguments        = "-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File `"$ScriptPath`""
    $lnk.WorkingDirectory = $Root
    $lnk.Description      = $AppTitle
    if (Test-Path -LiteralPath $ExePath) { $lnk.IconLocation = "$ExePath,0" }
    $lnk.Save()
    return $lnkPath
}

# ---------------------------------------------------------------------------
# Yönetici yetkisi: değilse kısayolu (kullanıcının masaüstüne) oluştur ve yükseltilmiş olarak yeniden başlat
# ---------------------------------------------------------------------------
$principal = New-Object Security.Principal.WindowsPrincipal([Security.Principal.WindowsIdentity]::GetCurrent())
if (-not $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    try { New-DesktopShortcut | Out-Null } catch { }
    try {
        Start-Process -FilePath 'powershell.exe' -Verb RunAs -ArgumentList @(
            '-NoProfile', '-ExecutionPolicy', 'Bypass', '-WindowStyle', 'Hidden', '-File', "`"$ScriptPath`"")
    } catch { }
    exit
}

Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing
Add-Type -AssemblyName System.Net.Http
[Windows.Forms.Application]::EnableVisualStyles()

# ---------------------------------------------------------------------------
# Yöntemler (orijinal depodaki .cmd dosyalarıyla birebir aynı parametreler)
# ---------------------------------------------------------------------------
$YandexDns = '--dns-addr 77.88.8.8 --dns-port 1253 --dnsv6-addr 2a02:6b8::feed:0ff --dnsv6-port 1253'
$Methods = [ordered]@{
    'varsayilan' = @{ Name = 'Varsayılan (-5, TTL 5, Yandex DNS)';           Args = "-5 --set-ttl 5 $YandexDns"; Dns = $true  }
    'alt1'       = @{ Name = 'Alternatif 1 (TTL 3)';                          Args = '--set-ttl 3';               Dns = $false }
    'alt2'       = @{ Name = 'Alternatif 2 (-5)';                             Args = '-5';                        Dns = $false }
    'alt3'       = @{ Name = 'Alternatif 3 (TTL 3, Yandex DNS)';              Args = "--set-ttl 3 $YandexDns";    Dns = $true  }
    'alt4'       = @{ Name = 'Alternatif 4 (-5, Yandex DNS)';                 Args = "-5 $YandexDns";             Dns = $true  }
    'alt5'       = @{ Name = 'Alternatif 5 (-9, Yandex DNS)';                 Args = "-9 $YandexDns";             Dns = $true  }
    'alt6'       = @{ Name = 'Alternatif 6 (-9)';                             Args = '-9';                        Dns = $false }
}
$MethodKeys = @($Methods.Keys)
$Isps = @('Türk Telekom', 'Superonline', 'Vodafone', 'TurkNet', 'Millenicom', 'Diğer')

$DefaultList = @(
    'discord.com', 'discord.gg', 'discord.co', 'discord.dev', 'discord.new', 'discord.gift',
    'discord.media', 'discordapp.com', 'discordapp.net', 'discordcdn.com', 'discordstatus.com', 'dis.gd'
)

# ---------------------------------------------------------------------------
# Ayarlar
# ---------------------------------------------------------------------------
function Get-Settings {
    $s = @{ Isp = $Isps[0]; Mode = 'kapali'; TestUrl = 'https://discord.com'; Methods = @{} }
    if (Test-Path -LiteralPath $SettingsPath) {
        try {
            $j = Get-Content -LiteralPath $SettingsPath -Raw -Encoding UTF8 | ConvertFrom-Json
            if ($j.Isp -and ($Isps -contains $j.Isp))               { $s.Isp = $j.Isp }
            if ($j.Mode -in @('standart', 'liste', 'kapali'))        { $s.Mode = $j.Mode }
            if ($j.TestUrl)                                          { $s.TestUrl = [string]$j.TestUrl }
            if ($j.Methods) {
                foreach ($p in $j.Methods.PSObject.Properties) {
                    if ($Methods.Contains([string]$p.Value)) { $s.Methods[$p.Name] = [string]$p.Value }
                }
            }
        } catch { }
    }
    return $s
}

function Save-Settings {
    $Settings | ConvertTo-Json -Depth 4 | Set-Content -LiteralPath $SettingsPath -Encoding UTF8
}

function Get-MethodKey {
    $k = $Settings.Methods[$Settings.Isp]
    if ($k -and $Methods.Contains($k)) { return $k }
    return 'varsayilan'
}

$FirstRun = -not (Test-Path -LiteralPath $SettingsPath)
$Settings = Get-Settings

# ---------------------------------------------------------------------------
# Güvenli liste dosyası
# ---------------------------------------------------------------------------
function ConvertTo-HostName([string]$Line) {
    $h = $Line.Trim().ToLowerInvariant()
    if (-not $h -or $h.StartsWith('#')) { return $null }
    $h = $h -replace '^[a-z][a-z0-9+.-]*://', ''
    $h = ($h -split '[/?#\s]')[0]
    $h = $h -replace ':\d+$', ''
    $h = $h -replace '^\*\.', ''
    $h = $h -replace '^www\.', ''
    $h = $h.Trim('.')
    if (-not $h) { return $null }
    try { $h = (New-Object Globalization.IdnMapping).GetAscii($h) } catch { return $null }
    if ($h.Length -lt 2 -or $h -notmatch '^[a-z0-9.-]+$' -or $h -notmatch '\.') { return $null }
    return $h
}

function Get-ListHosts {
    if (-not (Test-Path -LiteralPath $ListPath)) { Save-ListHosts $DefaultList }
    return @(Get-Content -LiteralPath $ListPath -Encoding UTF8 | Where-Object { $_.Trim() })
}

function Save-ListHosts([string[]]$Hosts) {
    # goodbyedpi dosyayı ham okur: BOM olmadan, satır başına bir adres yazılmalı.
    [IO.File]::WriteAllLines($ListPath, [string[]]@($Hosts), (New-Object Text.UTF8Encoding($false)))
}

# ---------------------------------------------------------------------------
# Servis işlemleri
# ---------------------------------------------------------------------------
function Test-ServiceExists([string]$Name) {
    & sc.exe query $Name | Out-Null
    return ($LASTEXITCODE -ne 1060)   # 1060 = servis yok
}

function Remove-GdpiService {
    param([switch]$Drivers)
    $names = @($ServiceName)
    if ($Drivers) { $names += 'WinDivert', 'WinDivert14' }
    foreach ($n in $names) {
        if (-not (Test-ServiceExists $n)) { continue }
        & sc.exe stop $n | Out-Null
        for ($i = 0; $i -lt 40; $i++) {
            $q = (& sc.exe query $n) -join ' '
            if ($q -match 'STOPPED' -or $LASTEXITCODE -eq 1060) { break }
            Start-Sleep -Milliseconds 250
        }
        & sc.exe delete $n | Out-Null
        for ($i = 0; $i -lt 40; $i++) {
            if (-not (Test-ServiceExists $n)) { break }
            Start-Sleep -Milliseconds 250
        }
    }
}

function Get-GdpiArgs([string]$Mode) {
    $a = $Methods[(Get-MethodKey)].Args
    if ($Mode -eq 'liste') { $a += " --blacklist `"$ListPath`"" }
    return $a
}

function Wait-ServiceStopped([int]$TimeoutMs = 10000) {
    $sw = [Diagnostics.Stopwatch]::StartNew()
    while ($sw.ElapsedMilliseconds -lt $TimeoutMs) {
        $svc = Get-CimInstance -ClassName Win32_Service -Filter "Name='$ServiceName'" -ErrorAction SilentlyContinue
        if (-not $svc -or $svc.State -eq 'Stopped') { return $true }
        [Windows.Forms.Application]::DoEvents()
        Start-Sleep -Milliseconds 250
    }
    return $false
}

# Servisi kurar ya da (zaten kuruluysa) silmeden parametrelerini günceller, otomatik başlatmaya alır ve başlatır.
function Install-GdpiService([string]$Mode) {
    if (-not (Test-Path -LiteralPath $ExePath)) {
        throw "goodbyedpi.exe bulunamadı:`n$ExePath`n`nSürüm (release) ZIP'indeki x86 ve x86_64 klasörlerini bu panelin yanına çıkarın."
    }
    $bin  = "`"$ExePath`" " + (Get-GdpiArgs $Mode)
    $desc = if ($Mode -eq 'liste') { 'Türkiye için DPI atlatma - Güvenli Liste modu (GoodbyeDPI Paneli)' }
            else                   { 'Türkiye için DPI atlatma - Standart mod (GoodbyeDPI Paneli)' }

    $svc = Get-CimInstance -ClassName Win32_Service -Filter "Name='$ServiceName'" -ErrorAction SilentlyContinue
    if ($svc) {
        if ($svc.State -ne 'Stopped') {
            & sc.exe stop $ServiceName | Out-Null
            if (-not (Wait-ServiceStopped)) { throw 'Servis durdurulamadı. Biraz bekleyip tekrar deneyin.' }
        }
        $r = Invoke-CimMethod -InputObject $svc -MethodName Change -Arguments @{ PathName = $bin; StartMode = 'Automatic' }
        if ($r.ReturnValue -ne 0) {
            throw "Servis ayarları güncellenemedi (hata kodu: $($r.ReturnValue))."
        }
        Set-Service -Name $ServiceName -Description $desc
    } else {
        New-Service -Name $ServiceName -DisplayName 'GoodbyeDPI' -BinaryPathName $bin `
            -StartupType Automatic -Description $desc | Out-Null
    }
    & sc.exe start $ServiceName | Out-Null
    if (-not (Wait-ServiceRunning)) {
        throw "Servis çalıştırılamadı. Antivirüs WinDivert sürücüsünü engellemiş olabilir ya da seçilen parametreler geçersiz olabilir."
    }
}

# Kapat: servisi silmeden durdurur ve açılışta başlamaması için "Elle" başlatmaya alır.
function Stop-GdpiService {
    if (-not (Test-ServiceExists $ServiceName)) { return }
    & sc.exe stop $ServiceName | Out-Null
    if (-not (Wait-ServiceStopped)) { throw 'Servis durdurulamadı. Biraz bekleyip tekrar deneyin.' }
    Set-Service -Name $ServiceName -StartupType Manual
}

function Wait-ServiceRunning([int]$TimeoutMs = 10000) {
    # WinDivert sürücüsünün ilk yüklenmesi birkaç saniye sürebilir; durumu CIM'den yokla.
    $sw = [Diagnostics.Stopwatch]::StartNew()
    while ($sw.ElapsedMilliseconds -lt $TimeoutMs) {
        $svc = Get-CimInstance -ClassName Win32_Service -Filter "Name='$ServiceName'" -ErrorAction SilentlyContinue
        if ($svc -and $svc.State -eq 'Running') {
            # Hemen çöken bir süreci "çalışıyor" saymamak için kısa bir süre sonra tekrar kontrol et.
            Start-Sleep -Milliseconds 1000
            $svc = Get-CimInstance -ClassName Win32_Service -Filter "Name='$ServiceName'" -ErrorAction SilentlyContinue
            return ($svc -and $svc.State -eq 'Running')
        }
        if ($svc -and $svc.State -eq 'Stopped' -and $sw.ElapsedMilliseconds -gt 3000) { return $false }
        [Windows.Forms.Application]::DoEvents()
        Start-Sleep -Milliseconds 250
    }
    return $false
}

# Servisin komut satırındaki parametrelerden yöntemi bulur (bulamazsa $null).
function Find-MethodKey([string]$PathName) {
    $a = $PathName -replace '^\s*"[^"]*"\s*', '' -replace '^\s*\S+\.exe\s*', ''
    $a = ($a -replace '--blacklist\s+("[^"]*"|\S+)', '' -replace '\s+', ' ').Trim()
    foreach ($k in $MethodKeys) {
        if ((($Methods[$k].Args -replace '\s+', ' ').Trim()) -eq $a) { return $k }
    }
    return $null
}

function Get-ServiceState {
    $svc = Get-CimInstance -ClassName Win32_Service -Filter "Name='$ServiceName'" -ErrorAction SilentlyContinue
    if (-not $svc) { return @{ Exists = $false; Mode = 'kapali' } }
    $path = [string]$svc.PathName
    return @{
        Exists    = $true
        Running   = ($svc.State -eq 'Running')
        Auto      = ($svc.StartMode -eq 'Auto')
        Ours      =$path.IndexOf($ExePath, [StringComparison]::OrdinalIgnoreCase) -ge 0
        Path      = $path
        Mode      = if ($path -match '--blacklist') { 'liste' } else { 'standart' }
        MethodKey = Find-MethodKey $path
    }
}

# ---------------------------------------------------------------------------
# Strateji testi yardımcıları
# ---------------------------------------------------------------------------
function Wait-WithUi([int]$Ms) {
    $sw = [Diagnostics.Stopwatch]::StartNew()
    while ($sw.ElapsedMilliseconds -lt $Ms) {
        [Windows.Forms.Application]::DoEvents()
        Start-Sleep -Milliseconds 30
    }
}

function Test-Url([string]$Url, [int]$TimeoutSec = 8) {
    [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
    [Net.ServicePointManager]::DnsRefreshTimeout = 0
    try { Clear-DnsClientCache } catch { }

    $handler = New-Object Net.Http.HttpClientHandler
    $handler.AllowAutoRedirect = $false
    $client = New-Object Net.Http.HttpClient($handler)
    $client.Timeout = [TimeSpan]::FromSeconds($TimeoutSec)
    $client.DefaultRequestHeaders.ConnectionClose = $true
    $client.DefaultRequestHeaders.UserAgent.ParseAdd('Mozilla/5.0 (Windows NT 10.0; Win64; x64)')

    $sw = [Diagnostics.Stopwatch]::StartNew()
    $task = $client.GetAsync($Url)
    while (-not $task.IsCompleted) {
        [Windows.Forms.Application]::DoEvents()
        Start-Sleep -Milliseconds 30
    }
    $sw.Stop()

    $ok = ($task.Status -eq [Threading.Tasks.TaskStatus]::RanToCompletion)
    $info = ''
    if ($ok) {
        $info = 'HTTP ' + [int]$task.Result.StatusCode
        $task.Result.Dispose()
    } elseif ($task.IsCanceled) {
        $info = 'zaman aşımı'
    } else {
        $info = $task.Exception.GetBaseException().Message
    }
    $client.Dispose()
    return [pscustomobject]@{ Ok = $ok; Ms = $sw.ElapsedMilliseconds; Info = $info }
}

# ---------------------------------------------------------------------------
# Arayüz
# ---------------------------------------------------------------------------
$fontBase  = New-Object Drawing.Font('Segoe UI', 9)
$fontBold  = New-Object Drawing.Font('Segoe UI', 9, [Drawing.FontStyle]::Bold)
$fontTitle = New-Object Drawing.Font('Segoe UI', 14, [Drawing.FontStyle]::Bold)
$colorOn   = [Drawing.Color]::FromArgb(198, 239, 206)
$colorOff  = [Drawing.SystemColors]::Control

function New-Ctl([string]$Type, [int]$X, [int]$Y, [int]$W, [int]$H, [string]$Text = '') {
    $c = New-Object "Windows.Forms.$Type"
    $c.Location = New-Object Drawing.Point($X, $Y)
    $c.Size     = New-Object Drawing.Size($W, $H)
    if ($Text) { $c.Text = $Text }
    return $c
}

$form = New-Object Windows.Forms.Form
$form.Text            = $AppTitle
$form.ClientSize      = New-Object Drawing.Size(460, 628)
$form.FormBorderStyle = 'FixedSingle'
$form.MaximizeBox     = $false
$form.StartPosition   = 'CenterScreen'
$form.Font            = $fontBase
if (Test-Path -LiteralPath $ExePath) {
    try { $form.Icon = [Drawing.Icon]::ExtractAssociatedIcon($ExePath) } catch { }
}

$lblTitle = New-Ctl Label 12 10 436 30 'GoodbyeDPI Türkiye'
$lblTitle.Font = $fontTitle
$lblStatus = New-Ctl Label 12 44 436 42
$lblStatus.Font = $fontBold
$form.Controls.AddRange(@($lblTitle, $lblStatus))

# --- Mod ---
$grpMode = New-Ctl GroupBox 12 92 436 132 'Çalışma Modu'
$btnStd  = New-Ctl Button 12 24 132 56 "Standart`n(tüm siteler)"
$btnList = New-Ctl Button 152 24 132 56 "Güvenli Liste`n(sadece listedekiler)"
$btnOff  = New-Ctl Button 292 24 132 56 "Kapat`n(servisi durdur)"
$btnManage = New-Ctl Button 12 90 412 30 'Güvenli Listeyi Yönet'
foreach ($b in @($btnStd, $btnList, $btnOff)) { $b.UseVisualStyleBackColor = $false; $b.BackColor = $colorOff }
$grpMode.Controls.AddRange(@($btnStd, $btnList, $btnOff, $btnManage))

# --- Ayarlar ---
$grpSet = New-Ctl GroupBox 12 232 436 124 'Ayarlar'
$lblIsp = New-Ctl Label 12 28 110 20 'İnternet sağlayıcı:'
$cmbIsp = New-Ctl ComboBox 130 25 294 24
$cmbIsp.DropDownStyle = 'DropDownList'
$cmbIsp.Items.AddRange([object[]]$Isps)
$lblMethod = New-Ctl Label 12 60 110 20 'Yöntem:'
$cmbMethod = New-Ctl ComboBox 130 57 294 24
$cmbMethod.DropDownStyle = 'DropDownList'
foreach ($k in $MethodKeys) { [void]$cmbMethod.Items.Add($Methods[$k].Name) }
$lblDnsWarn = New-Ctl Label 12 88 412 30
$lblDnsWarn.ForeColor = [Drawing.Color]::DarkRed
$grpSet.Controls.AddRange(@($lblIsp, $cmbIsp, $lblMethod, $cmbMethod, $lblDnsWarn))

# --- Strateji testi ---
$grpTest = New-Ctl GroupBox 12 364 436 224 'Strateji Testi'
$lblUrl  = New-Ctl Label 12 29 90 20 'Test adresi:'
$txtUrl  = New-Ctl TextBox 104 26 196 24
$btnTest = New-Ctl Button 308 24 116 28 'Testi Başlat'
$txtLog  = New-Ctl TextBox 12 60 412 152
$txtLog.Multiline = $true
$txtLog.ReadOnly  = $true
$txtLog.ScrollBars = 'Vertical'
$txtLog.Font = New-Object Drawing.Font('Consolas', 8.5)
$grpTest.Controls.AddRange(@($lblUrl, $txtUrl, $btnTest, $txtLog))

$btnShortcut  = New-Ctl Button 12 594 214 26 'Masaüstü kısayolunu yeniden oluştur'
$btnUninstall = New-Ctl Button 232 594 120 26 'Tamamen Kaldır'
$lblVer = New-Ctl Label 358 599 90 20 "Mimari: $Arch"
$lblVer.TextAlign = 'TopRight'
$lblVer.ForeColor = [Drawing.Color]::Gray
$form.Controls.AddRange(@($grpMode, $grpSet, $grpTest, $btnShortcut, $btnUninstall, $lblVer))

$script:Loading = $false

function Write-Log([string]$Text) {
    $txtLog.AppendText($Text + "`r`n")
    [Windows.Forms.Application]::DoEvents()
}

$script:IsBusy = $false

function Set-Busy([bool]$Busy) {
    $script:IsBusy = $Busy
    foreach ($c in @($btnStd, $btnList, $btnOff, $btnManage, $cmbIsp, $cmbMethod, $btnTest, $txtUrl, $btnShortcut, $btnUninstall)) {
        $c.Enabled = -not $Busy
    }
    $form.UseWaitCursor = $Busy
    [Windows.Forms.Application]::DoEvents()
}

function Show-Error([string]$Text) {
    [void][Windows.Forms.MessageBox]::Show($form, $Text, $AppTitle, 'OK', 'Error')
}

function Update-ListButton {
    $btnManage.Text = 'Güvenli Listeyi Yönet (' + @(Get-ListHosts).Count + ' adres)'
}

function Update-Status {
    $st = Get-ServiceState
    $modeName = @{ standart = 'Standart'; liste = 'Güvenli Liste'; kapali = 'Kapalı' }[$st.Mode]
    $methodName = if ($st.MethodKey) { $Methods[$st.MethodKey].Name } else { 'özel parametreler' }

    $active = ''
    if (-not $st.Exists) {
        $lblStatus.Text = "Durum: KAPALI`nServis kurulu değil; bir mod seçtiğinizde kurulur."
        $lblStatus.ForeColor = [Drawing.Color]::DimGray
        $active = 'kapali'
    } elseif ($st.Running -and -not $st.Ours) {
        $lblStatus.Text = "Durum: Başka bir yerden kurulmuş GoodbyeDPI servisi çalışıyor.`nBir mod seçerseniz bu panelin ayarlarıyla güncellenir."
        $lblStatus.ForeColor = [Drawing.Color]::DarkOrange
    } elseif ($st.Running) {
        $lblStatus.Text = "Durum: ÇALIŞIYOR - $modeName`n$($Settings.Isp) / $methodName"
        $lblStatus.ForeColor = [Drawing.Color]::DarkGreen
        $active = $st.Mode
    } elseif (-not $st.Auto) {
        $lblStatus.Text = "Durum: KAPALI`nServis durduruldu; bilgisayar açılışında başlamaz."
        $lblStatus.ForeColor = [Drawing.Color]::DimGray
        $active = 'kapali'
    } else {
        $lblStatus.Text = "Durum: Servis otomatik başlatmada ama DURMUŞ ($modeName).`nModu yeniden seçerek başlatmayı deneyin."
        $lblStatus.ForeColor = [Drawing.Color]::DarkRed
    }

    $btnStd.BackColor  = if ($active -eq 'standart') { $colorOn } else { $colorOff }
    $btnList.BackColor = if ($active -eq 'liste')    { $colorOn } else { $colorOff }
    $btnOff.BackColor  = if ($active -eq 'kapali')   { $colorOn } else { $colorOff }
    Update-ListButton
}

function Update-MethodUi {
    $script:Loading = $true
    $cmbIsp.SelectedItem = $Settings.Isp
    $key = Get-MethodKey
    $cmbMethod.SelectedIndex = [array]::IndexOf($MethodKeys, $key)
    $lblDnsWarn.Text = if ($Methods[$key].Dns) { '' } else {
        'Bu yöntem DNS yönlendirmesi yapmaz: Windows ağ ayarlarından DNS''i (ör. Yandex 77.88.8.8 veya Cloudflare 1.1.1.1) değiştirmeniz gerekir.'
    }
    $txtUrl.Text = $Settings.TestUrl
    $script:Loading = $false
}

function Set-Mode([string]$Mode) {
    if ($Mode -eq 'liste' -and @(Get-ListHosts).Count -eq 0) {
        Show-Error 'Güvenli liste boş. Önce "Güvenli Listeyi Yönet" ile en az bir adres ekleyin.'
        return
    }
    if ($Mode -eq 'kaldir') {
        $r = [Windows.Forms.MessageBox]::Show($form,
            "GoodbyeDPI servisi ve WinDivert sürücüsü bilgisayardan tamamen silinecek.`n" +
            "Ayarlarınız ve güvenli listeniz korunur; tekrar bir mod seçtiğinizde servis yeniden kurulur.`n`nDevam edilsin mi?",
            $AppTitle, 'YesNo', 'Warning')
        if ($r -ne 'Yes') { return }
    }
    Set-Busy $true
    try {
        switch ($Mode) {
            'kapali' { Stop-GdpiService }
            'kaldir' { Remove-GdpiService -Drivers }
            default  { Install-GdpiService $Mode }
        }
        $Settings.Mode = if ($Mode -eq 'kaldir') { 'kapali' } else { $Mode }
        Save-Settings
    } catch {
        Show-Error $_.Exception.Message
    } finally {
        Set-Busy $false
        Update-Status
    }
}

# Ayar değiştiğinde, bu panelin servisi çalışıyorsa onu yeni ayarla yeniden başlatır.
# Servis kapalıysa yalnızca ayar kaydedilir; bir sonraki mod seçiminde uygulanır.
function Invoke-ReapplyIfActive {
    $st = Get-ServiceState
    if ($st.Running -and $st.Ours) { Set-Mode $st.Mode } else { Update-Status }
}

function Show-ListEditor {
    $dlg = New-Object Windows.Forms.Form
    $dlg.Text = 'Güvenli Liste'
    $dlg.ClientSize = New-Object Drawing.Size(400, 440)
    $dlg.FormBorderStyle = 'FixedDialog'
    $dlg.MaximizeBox = $false
    $dlg.MinimizeBox = $false
    $dlg.StartPosition = 'CenterParent'
    $dlg.Font = $fontBase

    $info = New-Ctl Label 12 10 376 46 ("Her satıra bir adres yazın (ör. discord.com veya https://x.com/...).`n" +
        "Alt alan adları otomatik kapsanır. Bu adresler dışındaki sitelere dokunulmaz.")
    $box = New-Ctl TextBox 12 60 376 330
    $box.Multiline = $true
    $box.ScrollBars = 'Vertical'
    $box.AcceptsReturn = $true
    $box.Font = New-Object Drawing.Font('Consolas', 10)
    $box.Text = (Get-ListHosts) -join "`r`n"
    $btnDefault = New-Ctl Button 12 400 150 30 'Discord varsayılanları ekle'
    $btnSave = New-Ctl Button 212 400 84 30 'Kaydet'
    $btnCancel = New-Ctl Button 304 400 84 30 'İptal'
    $btnCancel.DialogResult = 'Cancel'
    $dlg.CancelButton = $btnCancel
    $dlg.Controls.AddRange(@($info, $box, $btnDefault, $btnSave, $btnCancel))

    $btnDefault.add_Click({
        $existing = @($box.Lines | ForEach-Object { ConvertTo-HostName $_ } | Where-Object { $_ })
        $add = @($DefaultList | Where-Object { $existing -notcontains $_ })
        if ($add.Count) {
            $box.Text = ((@($box.Lines | Where-Object { $_.Trim() }) + $add) -join "`r`n")
        }
    })

    $btnSave.add_Click({
        $good = New-Object Collections.Generic.List[string]
        $bad  = New-Object Collections.Generic.List[string]
        foreach ($line in $box.Lines) {
            if (-not $line.Trim() -or $line.Trim().StartsWith('#')) { continue }
            $h = ConvertTo-HostName $line
            if ($h) { if (-not $good.Contains($h)) { $good.Add($h) } } else { $bad.Add($line.Trim()) }
        }
        if ($bad.Count) {
            $r = [Windows.Forms.MessageBox]::Show($dlg,
                "Şu satırlar geçerli bir adres değil ve atlanacak:`n`n" + ($bad -join "`n") + "`n`nDevam edilsin mi?",
                'Güvenli Liste', 'YesNo', 'Warning')
            if ($r -ne 'Yes') { return }
        }
        $cur = Get-ServiceState
        if ($good.Count -eq 0 -and $cur.Running -and $cur.Ours -and $cur.Mode -eq 'liste') {
            [void][Windows.Forms.MessageBox]::Show($dlg, 'Güvenli Liste modu açıkken liste boş bırakılamaz.', 'Güvenli Liste', 'OK', 'Warning')
            return
        }
        Save-ListHosts $good.ToArray()
        $dlg.DialogResult = 'OK'
        $dlg.Close()
    })

    if ($dlg.ShowDialog($form) -eq 'OK') {
        $cur = Get-ServiceState
        if ($cur.Running -and $cur.Ours -and $cur.Mode -eq 'liste') { Invoke-ReapplyIfActive } else { Update-Status }
    }
    $dlg.Dispose()
}

function Start-StrategyTest {
    $url = $txtUrl.Text.Trim()
    if (-not $url) { return }
    if ($url -match '^http://') {
        # Sağlayıcıların engel sayfası HTTP 200 döndüğü için http:// testi yanıltıcı olur.
        Show-Error 'Lütfen https:// ile başlayan bir adres kullanın (http:// sonuçları yanıltıcıdır).'
        return
    }
    if ($url -notmatch '^https://') { $url = 'https://' + $url }
    try { [void][Uri]$url } catch { Show-Error 'Test adresi geçersiz.'; return }
    if (-not (Test-Path -LiteralPath $ExePath)) { Show-Error "goodbyedpi.exe bulunamadı:`n$ExePath"; return }

    $r = [Windows.Forms.MessageBox]::Show($form,
        "Test sırasında GoodbyeDPI servisi geçici olarak durdurulacak ve $($MethodKeys.Count) yöntem sırayla denenecek (en fazla ~1-2 dakika).`n" +
        "Açık olan diğer goodbyedpi.exe pencereleri de kapatılacak. Test bitince önceki durum geri yüklenir.`n`nDevam edilsin mi?",
        $AppTitle, 'YesNo', 'Question')
    if ($r -ne 'Yes') { return }

    $Settings.TestUrl = $url
    Save-Settings
    Set-Busy $true
    $txtLog.Clear()
    $results = New-Object Collections.Generic.List[object]
    $st = Get-ServiceState
    $wasRunning = $st.Exists -and $st.Running
    try {
        if ($wasRunning) {
            Write-Log 'Servis durduruluyor...'
            & sc.exe stop $ServiceName | Out-Null
            Wait-WithUi 2000
        }
        Get-Process -Name goodbyedpi -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue

        Write-Log "Test adresi: $url"
        Write-Log 'Önce DPI atlatma OLMADAN deneniyor...'
        $base = Test-Url $url
        Write-Log ('  Atlatmasız: ' + $(if ($base.Ok) { "AÇILDI ($($base.Ms) ms)" } else { "açılmadı ($($base.Info))" }))
        if ($base.Ok) {
            Write-Log ''
            Write-Log 'Bu adres atlatma olmadan da açılıyor; test anlamlı sonuç vermez.'
            Write-Log 'Engelli bir adres yazıp tekrar deneyin.'
            return
        }

        $first = $true
        foreach ($k in $MethodKeys) {
            $m = $Methods[$k]
            Write-Log ("Deneniyor: " + $m.Name)
            $p = Start-Process -FilePath $ExePath -ArgumentList $m.Args -WorkingDirectory (Split-Path $ExePath) `
                    -WindowStyle Hidden -PassThru
            # İlk denemede WinDivert sürücüsü yükleneceği için daha uzun bekle.
            Wait-WithUi $(if ($first) { 3500 } else { 1500 })
            $first = $false
            if ($p.HasExited) {
                Write-Log '  goodbyedpi başlatılamadı (antivirüs/sürücü sorunu olabilir).'
                continue
            }
            $t = Test-Url $url
            try { Stop-Process -Id $p.Id -Force -ErrorAction Stop } catch { }
            [void]$p.WaitForExit(3000)
            Wait-WithUi 300
            $note = if (-not $m.Dns) { ' [DNS yönlendirmesi yok]' } else { '' }
            if ($t.Ok) {
                Write-Log ("  ÇALIŞIYOR - $($t.Ms) ms ($($t.Info))$note")
                $results.Add([pscustomobject]@{ Key = $k; Ms = $t.Ms })
            } else {
                Write-Log ("  başarısız - $($t.Info)$note")
            }
        }
    } catch {
        Write-Log ('HATA: ' + $_.Exception.Message)
    } finally {
        Get-Process -Name goodbyedpi -ErrorAction SilentlyContinue |
            Where-Object { $_.Path -eq $ExePath } | Stop-Process -Force -ErrorAction SilentlyContinue
        if ($wasRunning) {
            Write-Log 'Servis yeniden başlatılıyor...'
            & sc.exe start $ServiceName | Out-Null
            Wait-WithUi 1000
        }
        Set-Busy $false
        Update-Status
    }

    if ($results.Count -eq 0) {
        if (-not $base.Ok) { Write-Log ''; Write-Log 'Hiçbir yöntem çalışmadı.' }
        return
    }
    $best = $results | Sort-Object Ms | Select-Object -First 1
    Write-Log ''
    Write-Log ("En hızlı çalışan yöntem: " + $Methods[$best.Key].Name)
    $r = [Windows.Forms.MessageBox]::Show($form,
        "Çalışan yöntem sayısı: $($results.Count)`nEn hızlısı: $($Methods[$best.Key].Name)`n`n" +
        "Bu yöntem '$($Settings.Isp)' için seçilsin mi?",
        $AppTitle, 'YesNo', 'Question')
    if ($r -eq 'Yes') {
        $Settings.Methods[$Settings.Isp] = $best.Key
        Save-Settings
        Update-MethodUi
        Invoke-ReapplyIfActive
    }
}

# --- Olaylar ---
$btnStd.add_Click({  Set-Mode 'standart' })
$btnList.add_Click({ Set-Mode 'liste' })
$btnOff.add_Click({  Set-Mode 'kapali' })
$btnUninstall.add_Click({ Set-Mode 'kaldir' })
$btnManage.add_Click({ Show-ListEditor })
$btnTest.add_Click({ Start-StrategyTest })

$cmbIsp.add_SelectedIndexChanged({
    if ($script:Loading) { return }
    $Settings.Isp = [string]$cmbIsp.SelectedItem
    Save-Settings
    Update-MethodUi
    Invoke-ReapplyIfActive
})

$cmbMethod.add_SelectedIndexChanged({
    if ($script:Loading -or $cmbMethod.SelectedIndex -lt 0) { return }
    $Settings.Methods[$Settings.Isp] = $MethodKeys[$cmbMethod.SelectedIndex]
    Save-Settings
    Update-MethodUi
    Invoke-ReapplyIfActive
})

$btnShortcut.add_Click({
    try {
        $p = New-DesktopShortcut -Force
        [void][Windows.Forms.MessageBox]::Show($form, "Kısayol oluşturuldu:`n$p", $AppTitle, 'OK', 'Information')
    } catch { Show-Error $_.Exception.Message }
})

$form.add_FormClosing({
    param($sender, $e)
    if ($script:IsBusy) { $e.Cancel = $true }
})

$form.add_Shown({
    if (-not (Test-Path -LiteralPath $ExePath)) {
        Show-Error "goodbyedpi.exe bulunamadı:`n$ExePath`n`nSürüm (release) ZIP'indeki x86 ve x86_64 klasörlerini bu panelin yanına çıkarın."
    }
    try { New-DesktopShortcut | Out-Null } catch { }
})

# İlk açılışta mevcut bir servis varsa onun yöntemini başlangıç seçimi yap.
if ($FirstRun) {
    $st0 = Get-ServiceState
    if ($st0.Exists -and $st0.MethodKey) {
        $Settings.Methods[$Settings.Isp] = $st0.MethodKey
        Save-Settings
    }
}

Update-MethodUi
Update-Status
[void]$form.ShowDialog()
