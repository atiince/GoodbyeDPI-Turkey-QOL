#requires -Version 5.1
<#
    GoodbyeDPI Türkiye - Kontrol Paneli

    Masaüstü kısayolundan açılan grafik arayüz:
      - Standart mod      : tüm sitelere DPI atlatma uygulanır
      - Güvenli Liste modu : yalnızca listedeki adreslere (ve alt alan adlarına) uygulanır
      - Kapat              : servis ve WinDivert sürücüsü kaldırılır
      - İnternet sağlayıcı ve yöntem seçimi (ayarlar.json içinde saklanır)
      - Otomatik Bul       : bu bağlantıda çalışan yöntemi dener, bulur ve kaydeder
      - Sistem tepsisi     : pencere kapatılınca panel saatin yanındaki simgede kalır, mod oradan değiştirilir

    -Tray parametresiyle pencere açılmadan, yalnızca sistem tepsisinde başlar.

    Seçilen mod "GoodbyeDPI" Windows servisi olarak otomatik başlatmayla kurulur,
    bu yüzden bilgisayar yeniden başlatıldığında da aynı ayarlarla çalışmaya devam eder.

    NOT: Bu dosya Türkçe karakterler içerdiği için UTF-8 (BOM'lu) olarak kaydedilmelidir.

    GoodbyeDPI Türkiye QOL - https://github.com/atiince/GoodbyeDPI-Turkey-QOL
    Bu dosya, projenin geri kalanı gibi Apache License 2.0 ile lisanslanmıştır (bkz. LICENSE).
#>
param([switch]$Tray)

$ErrorActionPreference = 'Stop'

$ScriptPath   = $MyInvocation.MyCommand.Path
$Root         = Split-Path -Parent $ScriptPath
$ServiceName  = 'GoodbyeDPI'
$SettingsPath = Join-Path $Root 'ayarlar.json'
$ListPath     = Join-Path $Root 'guvenli_liste.txt'
$LogPath      = Join-Path $Root 'panel-gunluk.txt'
$Arch         = if ([Environment]::Is64BitOperatingSystem) { 'x86_64' } else { 'x86' }
$ExePath      = Join-Path $Root "$Arch\goodbyedpi.exe"
$AppTitle     = 'GoodbyeDPI Türkiye Paneli'
$ShortcutName = 'GoodbyeDPI Paneli.lnk'
$TaskName     = 'GoodbyeDPI Paneli'
$ShowEventName = 'Local\GoodbyeDPI-Turkiye-Paneli-Goster'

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
# Tek kopya: panel zaten açıksa (ör. sistem tepsisindeyse) yönetici izni sormadan onun penceresini göster.
# Olay nesnesine erişilemezse aşağıda normal yoldan devam edilir; yükseltilmiş kopya aynı denetimi tekrarlar.
# ---------------------------------------------------------------------------
try {
    $running = [Threading.EventWaitHandle]::OpenExisting($ShowEventName, 'Modify, Synchronize')
    if (-not $Tray) { [void]$running.Set() }
    $running.Dispose()
    exit
} catch { }

# ---------------------------------------------------------------------------
# Yönetici yetkisi: değilse kısayolu (kullanıcının masaüstüne) oluştur ve yükseltilmiş olarak yeniden başlat
# ---------------------------------------------------------------------------
$principal = New-Object Security.Principal.WindowsPrincipal([Security.Principal.WindowsIdentity]::GetCurrent())
if (-not $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    try { New-DesktopShortcut | Out-Null } catch { }
    try {
        $relaunch = @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-WindowStyle', 'Hidden', '-File', "`"$ScriptPath`"")
        if ($Tray) { $relaunch += '-Tray' }
        Start-Process -FilePath 'powershell.exe' -Verb RunAs -ArgumentList $relaunch
    } catch { }
    exit
}

# Oturumdaki (yükseltilmemiş) kullanıcı da bu olayı tetikleyebilmeli; tek etkisi pencereyi göstermektir.
$evtSec = New-Object Security.AccessControl.EventWaitHandleSecurity
foreach ($rule in @(@('S-1-5-4', 'Modify, Synchronize'), @('S-1-5-32-544', 'FullControl'))) {
    $sid = New-Object Security.Principal.SecurityIdentifier($rule[0])
    $evtSec.AddAccessRule((New-Object Security.AccessControl.EventWaitHandleAccessRule($sid, $rule[1], 'Allow')))
}
$createdNew = $false
$ShowEvent = New-Object Threading.EventWaitHandle($false, [Threading.EventResetMode]::AutoReset, $ShowEventName, [ref]$createdNew, $evtSec)
if (-not $createdNew) {
    if (-not $Tray) { [void]$ShowEvent.Set() }
    exit
}

Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing
Add-Type -AssemblyName System.Net.Http
[Windows.Forms.Application]::EnableVisualStyles()

# ---------------------------------------------------------------------------
# Yöntemler. 'varsayilan' ve 'alt1'-'alt6' orijinal depodaki .cmd dosyalarıyla birebir aynı parametrelerdir.
# ---------------------------------------------------------------------------
# Args: DNS parametreleri hariç. Dns = $true olan yöntemlere seçilen DNS'in yönlendirme parametreleri eklenir
# (orijinal .cmd dosyalarında bunlar Yandex DNS'e yönlendirir).
# Seqovl = $true olanlar bu fork'un goodbyedpi.exe'sini gerektirir; eski dosya varsa listede görünmez.
$Methods = [ordered]@{
    'varsayilan' = @{ Name = 'Varsayılan (-5, TTL 5, DNS yönlendirmeli)';    Args = '-5 --set-ttl 5'; Dns = $true  }
    'alt1'       = @{ Name = 'Alternatif 1 (TTL 3)';                          Args = '--set-ttl 3';    Dns = $false }
    'alt2'       = @{ Name = 'Alternatif 2 (-5)';                             Args = '-5';             Dns = $false }
    'alt3'       = @{ Name = 'Alternatif 3 (TTL 3, DNS yönlendirmeli)';       Args = '--set-ttl 3';    Dns = $true  }
    'alt4'       = @{ Name = 'Alternatif 4 (-5, DNS yönlendirmeli)';          Args = '-5';             Dns = $true  }
    'alt5'       = @{ Name = 'Alternatif 5 (-9, DNS yönlendirmeli)';          Args = '-9';             Dns = $true  }
    'alt6'       = @{ Name = 'Alternatif 6 (-9)';                             Args = '-9';             Dns = $false }
    'ters'       = @{ Name = 'Ters sıra (sahte paketsiz)';                    Args = '-f 2 -e 2 --reverse-frag --max-payload'; Dns = $true }
    'ortusme'    = @{ Name = 'Örtüşmeli ters sıra';                           Args = '-f 2 -e 2 --seqovl 1 --seqovl-same --max-payload'; Dns = $true; Seqovl = $true }
    'ortusme0'   = @{ Name = 'Örtüşmeli ters sıra (sahte bayt)';              Args = '-f 2 -e 2 --seqovl 1 --max-payload'; Dns = $true; Seqovl = $true }
    'yanlisseq'  = @{ Name = 'Yanlış sıra numarası (-6)';                     Args = '-6';             Dns = $true  }
    'ttl5'       = @{ Name = 'Sahte paket (TTL 5)';                           Args = '--set-ttl 5';    Dns = $true  }
    'ttl6'       = @{ Name = 'Sahte paket (TTL 6)';                           Args = '--set-ttl 6';    Dns = $true  }
    'bos5'       = @{ Name = 'Boş sahte paket (TTL 5)';                       Args = '--set-ttl 5 --fake-from-hex 00000000'; Dns = $true }
}

# goodbyedpi.exe örtüşmeli bölmeyi (--seqovl) destekliyor mu? Seçenek adı programın içinde düz metin olarak geçer.
$HasSeqovl = $false
if (Test-Path -LiteralPath $ExePath) {
    try { $HasSeqovl = [Text.Encoding]::ASCII.GetString([IO.File]::ReadAllBytes($ExePath)).Contains('seqovl') } catch { }
}
if (-not $HasSeqovl) {
    foreach ($k in @($Methods.Keys | Where-Object { $Methods[$_].Seqovl })) { $Methods.Remove($k) }
}

# Otomatik Bul'un deneme sırası: sahte paket göndermeyen sade yöntemler önce.
$AutoOrder = @('ters', 'ortusme', 'ortusme0', 'alt5', 'varsayilan', 'yanlisseq', 'alt4', 'ttl5', 'ttl6', 'alt3', 'bos5')
$CurlPath  = Join-Path $env:SystemRoot 'System32\curl.exe'
$TestBlocked  = @('discord.com', 'updates.discord.com', 'gateway.discord.gg', 'cdn.discordapp.com', 'www.roblox.com')
# Yöntemin bozmaması gereken siteler; ilk ikisi Windows sunucusu (örtüşmeye duyarlı olabilir).
$TestControls = @('www.iis.net', 'login.live.com', 'www.google.com', 'github.com', 'www.sgk.gov.tr', 'www.ziraatbank.com.tr')
$MethodKeys = @($Methods.Keys)

# DNS seçenekleri.
#  - Doh = $false: GoodbyeDPI, 53. porta giden DNS sorgularını bu sunucunun standart dışı portuna yönlendirir.
#    Sağlayıcılar 53. porttaki (ve bazı bilinen alternatif portlardaki, ör. 5353) sorgulara müdahale ettiği için
#    yalnızca engelli alan adlarını doğru çözdüğü (Türk Telekom, IPv4) denenmiş sunucu/port çiftleri burada.
#    goodbyedpi --dns-port'taki TÜM UDP trafiğini yakaladığı için 443 gibi yaygın portlar (QUIC) kullanılmamalı.
#  - Doh = $true : Windows 11'in yerleşik şifreli DNS'i (DNS over HTTPS) kullanılır; ağ bağdaştırıcılarının
#    DNS ayarı değiştirilir, Kapat / Tamamen Kaldır ile eski haline getirilir.
$DnsOptions = [ordered]@{
    'yandex'     = @{ Name = 'Yandex (77.88.8.8, port 1253)';               Short = 'Yandex';     Doh = $false
                      Args = '--dns-addr 77.88.8.8 --dns-port 1253 --dnsv6-addr 2a02:6b8::feed:0ff --dnsv6-port 1253' }
    'quad9'      = @{ Name = 'Quad9 (9.9.9.9, port 9953)';                  Short = 'Quad9';      Doh = $false
                      Args = '--dns-addr 9.9.9.9 --dns-port 9953 --dnsv6-addr 2620:fe::fe --dnsv6-port 9953' }
    'cloudflare' = @{ Name = 'Cloudflare 1.1.1.1 (şifreli, Windows 11)';    Short = 'Cloudflare'; Doh = $true
                      Servers = @('1.1.1.1', '1.0.0.1', '2606:4700:4700::1111', '2606:4700:4700::1001')
                      Template = 'https://cloudflare-dns.com/dns-query' }
    'google'     = @{ Name = 'Google 8.8.8.8 (şifreli, Windows 11)';        Short = 'Google';     Doh = $true
                      Servers = @('8.8.8.8', '8.8.4.4', '2001:4860:4860::8888', '2001:4860:4860::8844')
                      Template = 'https://dns.google/dns-query' }
}
$DnsKeys = @($DnsOptions.Keys)
$DnsArgPattern = '--dns(v6)?-(addr|port)\s+\S+'
$Isps = @('Türk Telekom', 'Superonline', 'Vodafone', 'TurkNet', 'Millenicom', 'Diğer')

$DefaultList = @(
    'discord.com', 'discord.gg', 'discord.co', 'discord.dev', 'discord.new', 'discord.gift',
    'discord.media', 'discordapp.com', 'discordapp.net', 'discordcdn.com', 'discordstatus.com', 'dis.gd'
)

# ---------------------------------------------------------------------------
# Ayarlar
# ---------------------------------------------------------------------------
function Get-Settings {
    $s = @{ Isp = $Isps[0]; Mode = 'kapali'; TestUrl = 'https://discord.com'; Methods = @{}; Dns = 'yandex' }
    if (Test-Path -LiteralPath $SettingsPath) {
        try {
            $j = Get-Content -LiteralPath $SettingsPath -Raw -Encoding UTF8 | ConvertFrom-Json
            if ($j.Isp -and ($Isps -contains $j.Isp))               { $s.Isp = $j.Isp }
            if ($j.Mode -in @('standart', 'liste', 'kapali'))        { $s.Mode = $j.Mode }
            if ($j.TestUrl)                                          { $s.TestUrl = [string]$j.TestUrl }
            if ($j.Dns -and $DnsOptions.Contains([string]$j.Dns))   { $s.Dns = [string]$j.Dns }
            if ($j.TrayHintShown)                                    { $s.TrayHintShown = $true }
            # Şifreli DNS açılmadan önceki özgün ağ ayarları (geri yükleme için).
            if ($j.DnsBackup)                                        { $s.DnsBackup = @($j.DnsBackup) }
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

function Get-DnsKey {
    if ($DnsOptions.Contains([string]$Settings.Dns)) { return [string]$Settings.Dns }
    return 'yandex'
}

# Yöntemin goodbyedpi parametreleri (seçili DNS'e göre yönlendirme parametreleriyle birlikte).
function Get-MethodArgs([string]$Key) {
    $m = $Methods[$Key]
    $d = $DnsOptions[(Get-DnsKey)]
    if ($m.Dns -and -not $d.Doh) { return "$($m.Args) $($d.Args)" }
    return $m.Args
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
    $a = Get-MethodArgs (Get-MethodKey)
    if ($Mode -eq 'liste') { $a += " --blacklist `"$ListPath`"" }
    return $a
}

# ---------------------------------------------------------------------------
# Şifreli DNS (DoH) - Windows ağ ayarları
# ---------------------------------------------------------------------------
function Test-DohSupported {
    return ([Environment]::OSVersion.Version.Build -ge 22000) -and
           [bool](Get-Command Set-DnsClientDohServerAddress -ErrorAction SilentlyContinue)
}

function Get-DnsAdapters {
    return @(Get-NetAdapter -Physical -ErrorAction SilentlyContinue | Where-Object { $_.InterfaceGuid })
}

# Bağdaştırıcıya elle girilmiş DNS sunucuları (boşsa DNS otomatik / DHCP'den alınıyordur).
function Get-StaticDns([string]$Guid, [string]$Stack) {
    $p = "HKLM:\SYSTEM\CurrentControlSet\Services\$Stack\Parameters\Interfaces\$Guid"
    $v = (Get-ItemProperty -LiteralPath $p -Name NameServer -ErrorAction SilentlyContinue).NameServer
    if ($v) { return @($v -split '[,\s]+' | Where-Object { $_ }) }
    return @()
}

function Enable-DohDns([string]$Key) {
    if (-not (Test-DohSupported)) {
        throw 'Şifreli DNS (Cloudflare / Google) için Windows 11 gerekir. DNS olarak Yandex veya Quad9 seçin.'
    }
    $opt = $DnsOptions[$Key]
    $adapters = Get-DnsAdapters
    if ($adapters.Count -eq 0) { throw 'DNS ayarı yapılacak ağ bağdaştırıcısı bulunamadı.' }

    # Değiştirmeden önce her bağdaştırıcının özgün ayarını yedekle. Yedeği olan bağdaştırıcının
    # yedeği, geri yüklenene kadar asla üzerine yazılmaz (sonradan eklenen bağdaştırıcılar yedeğe eklenir).
    $backup = @($Settings.DnsBackup | Where-Object { $_ })
    $known  = @($backup | ForEach-Object { [string]$_.Guid })
    $added  = $false
    foreach ($a in $adapters) {
        if ($known -contains [string]$a.InterfaceGuid) { continue }
        $backup += [pscustomobject]@{
            Guid = [string]$a.InterfaceGuid
            Name = [string]$a.Name
            V4   = @(Get-StaticDns $a.InterfaceGuid 'Tcpip')
            V6   = @(Get-StaticDns $a.InterfaceGuid 'Tcpip6')
        }
        $added = $true
    }
    if ($added) {
        $Settings.DnsBackup = $backup
        Save-Settings
    }

    foreach ($ip in $opt.Servers) {
        if (Get-DnsClientDohServerAddress -ServerAddress $ip -ErrorAction SilentlyContinue) {
            Set-DnsClientDohServerAddress -ServerAddress $ip -DohTemplate $opt.Template -AllowFallbackToUdp $false -AutoUpgrade $true | Out-Null
        } else {
            Add-DnsClientDohServerAddress -ServerAddress $ip -DohTemplate $opt.Template -AllowFallbackToUdp $false -AutoUpgrade $true | Out-Null
        }
    }
    foreach ($a in $adapters) {
        try {
            Set-DnsClientServerAddress -InterfaceIndex $a.ifIndex -ServerAddresses $opt.Servers
        } catch {
            # IPv6'sı kapalı bağdaştırıcılar IPv6 adreslerini reddedebilir; yalnızca IPv4 ile dene.
            Set-DnsClientServerAddress -InterfaceIndex $a.ifIndex -ServerAddresses @($opt.Servers | Where-Object { -not $_.Contains(':') })
        }
    }
    try { Clear-DnsClientCache } catch { }
}

# Şifreli DNS'ten önceki ağ ayarlarını geri yükler (yedek yoksa hiçbir şey yapmaz).
function Restore-SystemDns {
    if (-not $Settings.DnsBackup) { return }
    foreach ($b in @($Settings.DnsBackup)) {
        $a = Get-DnsAdapters | Where-Object { [string]$_.InterfaceGuid -eq $b.Guid } | Select-Object -First 1
        if (-not $a) { continue }
        Set-DnsClientServerAddress -InterfaceIndex $a.ifIndex -ResetServerAddresses
        $static = @(@($b.V4) + @($b.V6) | Where-Object { $_ })
        if ($static.Count) { Set-DnsClientServerAddress -InterfaceIndex $a.ifIndex -ServerAddresses $static }
    }
    # DoH sunucu kayıtlarını Windows varsayılanına (otomatik yükseltme kapalı) döndür.
    foreach ($o in $DnsOptions.Values) {
        if (-not $o.Doh) { continue }
        foreach ($ip in $o.Servers) {
            try { Set-DnsClientDohServerAddress -ServerAddress $ip -AutoUpgrade $false -AllowFallbackToUdp $false -ErrorAction Stop | Out-Null } catch { }
        }
    }
    $Settings.Remove('DnsBackup')
    Save-Settings
    try { Clear-DnsClientCache } catch { }
}

# Seçili DNS'e göre Windows ağ ayarlarını uygular ya da eski haline getirir.
function Sync-SystemDns {
    $k = Get-DnsKey
    if ($DnsOptions[$k].Doh) { Enable-DohDns $k } else { Restore-SystemDns }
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
    try {
        Sync-SystemDns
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
    } catch {
        # Servis çalışmıyorsa şifreli DNS'i açık bırakma; önceki DNS ayarlarına dön.
        try { Restore-SystemDns } catch { }
        throw
    }
}

# WinDivert sürücüsü goodbyedpi durduktan sonra da yeniden başlatmaya kadar yüklü kalır. Yüklü kaldığı
# sürece bazı uygulamalar (ör. PS Remote Play) çöker. Burada sürücü durdurulur; goodbyedpi bir sonraki
# açılışta onu kendisi yeniden yükler. Başka bir program sürücüyü kullanıyorsa durmayabilir; hata verilmez.
function Stop-WinDivertDriver {
    foreach ($n in 'WinDivert', 'WinDivert14') {
        if (-not (Test-ServiceExists $n)) { continue }
        & sc.exe stop $n | Out-Null
        for ($i = 0; $i -lt 20; $i++) {
            $q = (& sc.exe query $n) -join ' '
            if ($q -match 'STOPPED' -or $LASTEXITCODE -eq 1060) { break }
            Start-Sleep -Milliseconds 250
        }
    }
}

# Kapat: servisi silmeden durdurur, açılışta başlamaması için "Elle" başlatmaya alır ve WinDivert
# sürücüsünü de durdurur. Şifreli DNS açıksa Windows'un önceki DNS ayarları da geri yüklenir.
function Stop-GdpiService {
    Restore-SystemDns
    if (Test-ServiceExists $ServiceName) {
        & sc.exe stop $ServiceName | Out-Null
        if (-not (Wait-ServiceStopped)) { throw 'Servis durdurulamadı. Biraz bekleyip tekrar deneyin.' }
        Set-Service -Name $ServiceName -StartupType Manual
    }
    Stop-WinDivertDriver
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
    $a = $a -replace '--blacklist\s+("[^"]*"|\S+)', ''
    $hasDns = $a -match '--dns-addr'
    $a = ($a -replace $DnsArgPattern, '' -replace '\s+', ' ').Trim()
    # DNS parametresi varsa yalnızca DNS yönlendirmeli yöntemler; yoksa (şifreli DNS seçili değilse) yalnızca diğerleri.
    $anyDns = -not $hasDns -and $DnsOptions[(Get-DnsKey)].Doh
    $found = @($MethodKeys | Where-Object {
        ((($Methods[$_].Args -replace '\s+', ' ').Trim()) -eq $a) -and ($anyDns -or ($Methods[$_].Dns -eq $hasDns))
    })
    if ($found.Count -eq 0) { return $null }
    # Aynı parametrelere denk gelen birden çok yöntem varsa kayıtlı seçimi tercih et.
    $cur = Get-MethodKey
    if ($found -contains $cur) { return $cur }
    return $found[0]
}

# Servisin komut satırındaki --dns-addr değerinden DNS seçeneğini bulur (yoksa $null).
function Find-DnsKey([string]$PathName) {
    if ($PathName -notmatch '--dns-addr\s+(\S+)') { return $null }
    $ip = $Matches[1]
    foreach ($k in $DnsKeys) {
        if (-not $DnsOptions[$k].Doh -and $DnsOptions[$k].Args -match "--dns-addr $([regex]::Escape($ip)) ") { return $k }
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
        DnsKey    = Find-DnsKey $path
        HasDnsArg = $path -match '--dns-addr'
    }
}

# ---------------------------------------------------------------------------
# Windows açılışında sistem tepsisinde başlatma
# ---------------------------------------------------------------------------
# Panel yönetici yetkisi istediği için Başlangıç klasörü her açılışta izin sorardı; zamanlanmış görev sormaz.
function Test-AutoStart {
    $t = Get-ScheduledTask -TaskName $TaskName -TaskPath '\' -ErrorAction SilentlyContinue
    # Klasör taşındıysa görev eski yolu gösterir; kapalı say ki yeniden işaretlenince düzelsin.
    return [bool]($t -and ([string]$t.Actions[0].Arguments).IndexOf("`"$ScriptPath`"", [StringComparison]::OrdinalIgnoreCase) -ge 0)
}

function Enable-AutoStart {
    $user = [Security.Principal.WindowsIdentity]::GetCurrent().Name
    $action = New-ScheduledTaskAction -Execute (Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe') `
        -Argument "-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File `"$ScriptPath`" -Tray" -WorkingDirectory $Root
    $trigger   = New-ScheduledTaskTrigger -AtLogOn -User $user
    $principal = New-ScheduledTaskPrincipal -UserId $user -LogonType Interactive -RunLevel Highest
    $options   = New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -ExecutionTimeLimit ([TimeSpan]::Zero)
    Register-ScheduledTask -TaskName $TaskName -TaskPath '\' -Action $action -Trigger $trigger -Principal $principal `
        -Settings $options -Description 'GoodbyeDPI Türkiye Paneli''ni oturum açılışında sistem tepsisinde başlatır.' -Force | Out-Null
}

function Disable-AutoStart {
    if (Get-ScheduledTask -TaskName $TaskName -TaskPath '\' -ErrorAction SilentlyContinue) {
        Unregister-ScheduledTask -TaskName $TaskName -TaskPath '\' -Confirm:$false
    }
}

# ---------------------------------------------------------------------------
# Deneme yardımcıları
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
$form.ClientSize      = New-Object Drawing.Size(460, 400)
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

# --- Otomatik bulma ---
$grpFind = New-Ctl GroupBox 12 232 436 124 'Çalışan Yöntemi Bul'
$lblIsp = New-Ctl Label 12 28 110 20 'İnternet sağlayıcı:'
$cmbIsp = New-Ctl ComboBox 130 25 294 24
$cmbIsp.DropDownStyle = 'DropDownList'
$cmbIsp.Items.AddRange([object[]]$Isps)
$btnAuto = New-Ctl Button 12 56 412 34 'Otomatik Bul'
$btnAuto.Font = $fontBold
$lblAuto = New-Ctl Label 12 97 412 20
$lblAuto.AutoEllipsis = $true
$grpFind.Controls.AddRange(@($lblIsp, $cmbIsp, $btnAuto, $lblAuto))

# --- Gelişmiş (kapalı başlar) ---
$btnAdv = New-Ctl Button 342 364 106 26 'Gelişmiş ▼'
$grpSet = New-Ctl GroupBox 12 398 436 124 'Gelişmiş Ayarlar'
$lblMethod = New-Ctl Label 12 28 110 20 'Yöntem:'
$cmbMethod = New-Ctl ComboBox 130 25 294 24
$cmbMethod.DropDownStyle = 'DropDownList'
foreach ($k in $MethodKeys) { [void]$cmbMethod.Items.Add($Methods[$k].Name) }
$lblDns = New-Ctl Label 12 60 110 20 'DNS:'
$cmbDns = New-Ctl ComboBox 130 57 294 24
$cmbDns.DropDownStyle = 'DropDownList'
foreach ($k in $DnsKeys) { [void]$cmbDns.Items.Add($DnsOptions[$k].Name) }
$lblDnsWarn = New-Ctl Label 12 88 412 30
$lblDnsWarn.ForeColor = [Drawing.Color]::DarkRed
$grpSet.Controls.AddRange(@($lblMethod, $cmbMethod, $lblDns, $cmbDns, $lblDnsWarn))

$grpTest = New-Ctl GroupBox 12 530 436 196 'Deneme Sonuçları'
$lblUrl  = New-Ctl Label 12 29 90 20 'Test adresi:'
$txtUrl  = New-Ctl TextBox 104 26 320 24
$txtLog  = New-Ctl TextBox 12 56 412 98
$txtLog.Multiline = $true
$txtLog.ReadOnly  = $true
$txtLog.ScrollBars = 'Vertical'
$txtLog.Font = New-Object Drawing.Font('Consolas', 8.5)
$btnTest = New-Ctl Button 12 160 202 28 'Tüm Yöntemleri Dene'
$btnCopy = New-Ctl Button 222 160 202 28 'Raporu Kopyala'
$grpTest.Controls.AddRange(@($lblUrl, $txtUrl, $txtLog, $btnTest, $btnCopy))

$btnShortcut  = New-Ctl Button 12 364 196 26 'Masaüstü kısayolu oluştur'
$btnUninstall = New-Ctl Button 216 364 118 26 'Tamamen Kaldır'
$lblVer = New-Ctl Label 348 14 100 20 "Mimari: $Arch"
$lblVer.TextAlign = 'TopRight'
$lblVer.ForeColor = [Drawing.Color]::Gray
$form.Controls.AddRange(@($grpMode, $grpFind, $btnAdv, $grpSet, $grpTest, $btnShortcut, $btnUninstall, $lblVer))
$lblVer.BringToFront()

function Set-AdvancedVisible([bool]$Visible) {
    $grpSet.Visible = $Visible
    $grpTest.Visible = $Visible
    $btnAdv.Text = if ($Visible) { 'Gelişmiş ▲' } else { 'Gelişmiş ▼' }
    $form.ClientSize = New-Object Drawing.Size(460, $(if ($Visible) { 736 } else { 400 }))
    # Küçük ekranlarda açılan bölüm görev çubuğunun altında kalmasın.
    $area = [Windows.Forms.Screen]::FromControl($form).WorkingArea
    if ($form.Visible -and $form.Bottom -gt $area.Bottom) { $form.Top = [Math]::Max($area.Top, $area.Bottom - $form.Height) }
}
Set-AdvancedVisible $false

# --- Sistem tepsisi ---
# Panelin simgesinin sağ altına durum rengini gösteren bir nokta çizer.
function New-TrayIcon([Drawing.Color]$Color) {
    $bmp = New-Object Drawing.Bitmap(32, 32)
    $g = [Drawing.Graphics]::FromImage($bmp)
    $g.SmoothingMode = 'AntiAlias'
    if ($form.Icon) { $g.DrawIcon($form.Icon, (New-Object Drawing.Rectangle(0, 0, 32, 32))) }
    $brush = New-Object Drawing.SolidBrush($Color)
    $g.FillEllipse([Drawing.Brushes]::White, 12, 12, 20, 20)
    $g.FillEllipse($brush, 14, 14, 16, 16)
    $brush.Dispose(); $g.Dispose()
    return [Drawing.Icon]::FromHandle($bmp.GetHicon())
}

$TrayIcons = @{
    standart = New-TrayIcon ([Drawing.Color]::FromArgb(22, 163, 74))
    liste    = New-TrayIcon ([Drawing.Color]::FromArgb(37, 99, 235))
    kapali   = New-TrayIcon ([Drawing.Color]::FromArgb(120, 120, 120))
    sorun    = New-TrayIcon ([Drawing.Color]::FromArgb(234, 88, 12))
}

$trayMenu = New-Object Windows.Forms.ContextMenuStrip
$miStatus = New-Object Windows.Forms.ToolStripMenuItem('GoodbyeDPI')
$miStatus.Enabled = $false
$miStd   = New-Object Windows.Forms.ToolStripMenuItem('Standart (tüm siteler)')
$miList  = New-Object Windows.Forms.ToolStripMenuItem('Güvenli Liste (sadece listedekiler)')
$miOff   = New-Object Windows.Forms.ToolStripMenuItem('Kapat')
$miPanel = New-Object Windows.Forms.ToolStripMenuItem('Paneli Aç')
$miPanel.Font = $fontBold
$miAuto  = New-Object Windows.Forms.ToolStripMenuItem('Windows açılınca tepside başlat')
$miExit  = New-Object Windows.Forms.ToolStripMenuItem('Panelden Çık (seçili mod çalışmaya devam eder)')
$trayMenu.Items.AddRange([Windows.Forms.ToolStripItem[]]@(
    $miStatus, (New-Object Windows.Forms.ToolStripSeparator),
    $miStd, $miList, $miOff, (New-Object Windows.Forms.ToolStripSeparator),
    $miPanel, $miAuto, (New-Object Windows.Forms.ToolStripSeparator), $miExit))

$trayIcon = New-Object Windows.Forms.NotifyIcon
$trayIcon.Icon = $TrayIcons.kapali
$trayIcon.Text = 'GoodbyeDPI'
$trayIcon.ContextMenuStrip = $trayMenu

$script:ActiveMode = ''
$script:Quitting   = $false

# Panelin açılma, gizlenme, kapanma ve hata kayıtları (panelin neden kapandığını anlamak için).
function Write-PanelLog([string]$Text) {
    try {
        if ((Test-Path -LiteralPath $LogPath) -and (Get-Item -LiteralPath $LogPath).Length -gt 100KB) { Remove-Item -LiteralPath $LogPath }
        Add-Content -LiteralPath $LogPath -Encoding UTF8 -Value ('{0:yyyy-MM-dd HH:mm:ss} [{1}] {2}' -f (Get-Date), $PID, $Text)
    } catch { }
}

# Beklenmeyen bir hatada .NET'in "Çık" düğmeli penceresi yerine hatayı kaydet ve göster; panel tepside kalsın.
[Windows.Forms.Application]::add_ThreadException({
    param($sender, $e)
    Write-PanelLog "HATA: $($e.Exception)"
    [void][Windows.Forms.MessageBox]::Show("Beklenmeyen bir hata oluştu:`n$($e.Exception.Message)`n`nAyrıntı: $LogPath", $AppTitle, 'OK', 'Error')
})

function Show-Panel {
    $form.Show()
    if ($form.WindowState -eq 'Minimized') { $form.WindowState = 'Normal' }
    # Başka bir pencerenin arkasında kalmaması için kısa süreliğine en üste al.
    $form.TopMost = $true
    $form.Activate()
    $form.TopMost = $false
}

function Show-TrayTip([string]$Text) {
    $trayIcon.ShowBalloonTip(3000, 'GoodbyeDPI', $Text, 'Info')
}

function Set-ModeFromTray([string]$Mode) {
    if ($script:IsBusy) { return }
    Set-Mode $Mode
    # Hata olduysa Set-Mode zaten mesaj gösterdi.
    if ($script:ActiveMode -eq $Mode) {
        Show-TrayTip (@{ standart = 'Standart mod açık.'; liste = 'Güvenli Liste modu açık.'; kapali = 'DPI atlatma kapatıldı.' }[$Mode])
    }
}

$script:Loading = $false

function Write-Log([string]$Text) {
    $txtLog.AppendText($Text + "`r`n")
    [Windows.Forms.Application]::DoEvents()
}

$script:IsBusy = $false

function Set-Busy([bool]$Busy) {
    $script:IsBusy = $Busy
    foreach ($c in @($btnStd, $btnList, $btnOff, $btnManage, $cmbIsp, $cmbMethod, $cmbDns, $btnAuto, $btnAdv, $btnTest, $btnCopy, $txtUrl, $btnShortcut, $btnUninstall)) {
        $c.Enabled = -not $Busy
    }
    $form.UseWaitCursor = $Busy
    foreach ($mi in @($miStd, $miList, $miOff, $miAuto, $miExit)) { $mi.Enabled = -not $Busy }
    if ($Busy) { $trayIcon.Text = 'GoodbyeDPI: işlem sürüyor...' }
    [Windows.Forms.Application]::DoEvents()
}

function Show-Error([string]$Text) {
    if (-not $form.Visible) { Show-Panel }
    [void][Windows.Forms.MessageBox]::Show($form, $Text, $AppTitle, 'OK', 'Error')
}

function Show-Info([string]$Text) {
    [void][Windows.Forms.MessageBox]::Show($form, $Text, $AppTitle, 'OK', 'Information')
}

function Update-ListButton {
    $btnManage.Text = 'Güvenli Listeyi Yönet (' + @(Get-ListHosts).Count + ' adres)'
}

function Update-Status {
    $st = Get-ServiceState
    $modeName = @{ standart = 'Standart'; liste = 'Güvenli Liste'; kapali = 'Kapalı' }[$st.Mode]
    $methodName = if ($st.MethodKey) { $Methods[$st.MethodKey].Name } else { 'özel parametreler' }
    $dnsName = if ($st.DnsKey) { $DnsOptions[$st.DnsKey].Short }
               elseif ($st.HasDnsArg) { 'özel' }
               elseif ($Settings.DnsBackup -and $DnsOptions[(Get-DnsKey)].Doh) { $DnsOptions[(Get-DnsKey)].Short + ' (şifreli)' }
               else { 'Windows ayarı' }

    $active = ''
    if (-not $st.Exists) {
        $lblStatus.Text = "Durum: KAPALI`nServis kurulu değil; bir mod seçtiğinizde kurulur."
        $lblStatus.ForeColor = [Drawing.Color]::DimGray
        $active = 'kapali'
    } elseif ($st.Running -and -not $st.Ours) {
        $lblStatus.Text = "Durum: Başka bir yerden kurulmuş GoodbyeDPI servisi çalışıyor.`nBir mod seçerseniz bu panelin ayarlarıyla güncellenir."
        $lblStatus.ForeColor = [Drawing.Color]::DarkOrange
    } elseif ($st.Running) {
        $lblStatus.Text = "Durum: ÇALIŞIYOR - $modeName`n$($Settings.Isp) / $methodName / DNS: $dnsName"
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

    $script:ActiveMode = $active
    $miStd.Checked  = $active -eq 'standart'
    $miList.Checked = $active -eq 'liste'
    $miOff.Checked  = $active -eq 'kapali'
    $short = switch ($active) {
        'standart' { 'Standart mod açık' }
        'liste'    { 'Güvenli Liste modu açık' }
        'kapali'   { 'Kapalı' }
        default    { if ($st.Running) { 'Başka bir servis çalışıyor' } else { 'Servis durmuş' } }
    }
    $miStatus.Text = "Durum: $short"
    $trayIcon.Text = "GoodbyeDPI: $short"
    $trayIcon.Icon = $TrayIcons[$(if ($active) { $active } else { 'sorun' })]
}

function Update-MethodUi {
    $script:Loading = $true
    $cmbIsp.SelectedItem = $Settings.Isp
    $key = Get-MethodKey
    $cmbMethod.SelectedIndex = [array]::IndexOf($MethodKeys, $key)
    $dk = Get-DnsKey
    $cmbDns.SelectedIndex = [array]::IndexOf($DnsKeys, $dk)
    if ($DnsOptions[$dk].Doh) {
        $lblDnsWarn.ForeColor = [Drawing.Color]::DimGray
        $lblDnsWarn.Text = 'Şifreli DNS, Windows ağ ayarlarına bir mod seçildiğinde uygulanır. Kapat veya Tamamen Kaldır önceki DNS ayarınızı geri yükler.'
    } elseif ($Methods[$key].Dns) {
        $lblDnsWarn.Text = ''
    } else {
        $lblDnsWarn.ForeColor = [Drawing.Color]::DarkRed
        $lblDnsWarn.Text = 'Bu yöntem DNS yönlendirmesi yapmaz: DNS olarak Cloudflare veya Google (şifreli) seçin ya da Windows ağ ayarlarından DNS''i değiştirin.'
    }
    $txtUrl.Text = $Settings.TestUrl
    $lblAuto.Text = "Seçili yöntem: $($Methods[$key].Name)"
    $script:Loading = $false
}

function Set-Mode([string]$Mode) {
    if ($Mode -eq 'liste' -and @(Get-ListHosts).Count -eq 0) {
        Show-Error 'Güvenli liste boş. Önce "Güvenli Listeyi Yönet" ile en az bir adres ekleyin.'
        return
    }
    if ($Mode -eq 'kaldir') {
        $r = [Windows.Forms.MessageBox]::Show($form,
            "GoodbyeDPI servisi, WinDivert sürücüsü ve panelin Windows açılışında başlatma görevi silinecek.`n" +
            "Ayarlarınız ve güvenli listeniz korunur; tekrar bir mod seçtiğinizde servis yeniden kurulur.`n`nDevam edilsin mi?",
            $AppTitle, 'YesNo', 'Warning')
        if ($r -ne 'Yes') { return }
    }
    Set-Busy $true
    try {
        switch ($Mode) {
            'kapali' { Stop-GdpiService }
            'kaldir' { Restore-SystemDns; Remove-GdpiService -Drivers; Disable-AutoStart }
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

# ---------------------------------------------------------------------------
# Otomatik yöntem bulma
# ---------------------------------------------------------------------------
# curl.exe'yi verilen her parametre dizisi için aynı anda çalıştırır, sonuçları aynı sırayla döndürür.
function Invoke-CurlMany([string[]]$ArgList) {
    $procs = @(foreach ($a in $ArgList) {
        $psi = New-Object Diagnostics.ProcessStartInfo($CurlPath, $a)
        $psi.UseShellExecute = $false
        $psi.CreateNoWindow = $true
        $psi.RedirectStandardOutput = $true
        [Diagnostics.Process]::Start($psi)
    })
    while (@($procs | Where-Object { -not $_.HasExited }).Count) {
        [Windows.Forms.Application]::DoEvents()
        Start-Sleep -Milliseconds 30
    }
    foreach ($p in $procs) {
        [pscustomobject]@{ Ok = ($p.ExitCode -eq 0); Out = $p.StandardOutput.ReadToEnd() }
        $p.Dispose()
    }
}

# Adresleri şifreli DNS ile çözer; böylece DNS engeli yöntem sonuçlarını etkilemez. Çözülemeyenler sonuçta yer almaz.
function Resolve-TestHosts([string[]]$Hosts) {
    $ips = @{}
    foreach ($server in 'https://1.1.1.1/dns-query', 'https://8.8.8.8/resolve', 'https://9.9.9.9:5053/dns-query') {
        $left = @($Hosts | Where-Object { -not $ips.ContainsKey($_) })
        if (-not $left.Count) { break }
        $res = @(Invoke-CurlMany @($left | ForEach-Object { "-s -m 6 -H `"accept: application/dns-json`" `"${server}?name=$_&type=A`"" }))
        for ($i = 0; $i -lt $left.Count; $i++) {
            if (-not $res[$i].Ok) { continue }
            try { $a = @(($res[$i].Out | ConvertFrom-Json).Answer | Where-Object { $_.type -eq 1 }) } catch { continue }
            if ($a.Count) { $ips[$left[$i]] = [string]$a[0].data }
        }
    }
    return $ips
}

# Her adrese TLS bağlantısı kurmayı iki kez dener; adres başına başarılı deneme sayısını döndürür.
# $StopIfAllFail içindeki adreslerin hiçbiri ilk turda açılmazsa ikinci tur atlanır.
function Measure-Hosts([hashtable]$Ips, [string[]]$StopIfAllFail = @()) {
    $hosts = @($Ips.Keys)
    $score = @{}
    foreach ($h in $hosts) { $score[$h] = 0 }
    for ($round = 0; $round -lt 2; $round++) {
        $res = @(Invoke-CurlMany @($hosts | ForEach-Object {
            "-s -o NUL -I --http1.1 -m 6 --resolve ${_}:443:$($Ips[$_]) -w %{http_code} https://$_/"
        }))
        for ($i = 0; $i -lt $hosts.Count; $i++) {
            if ($res[$i].Ok -and $res[$i].Out -match '^[1-5]\d\d$') { $score[$hosts[$i]]++ }
        }
        if ($StopIfAllFail.Count -and -not @($StopIfAllFail | Where-Object { $score[$_] }).Count) { break }
    }
    return $score
}

# Denenecek yöntemler: önce sade olanlar. Seçili DNS ile aynı parametrelere denk gelenler bir kez denenir.
function Get-TestOrder([switch]$All) {
    $keys = @($AutoOrder | Where-Object { $Methods.Contains($_) })
    if ($All) { $keys += @($MethodKeys | Where-Object { $keys -notcontains $_ }) }
    $seen = @{}
    foreach ($k in $keys) {
        $a = Get-MethodArgs $k
        if (-not $seen.ContainsKey($a)) { $seen[$a] = $true; $k }
    }
}

# Yöntem sonucu: engelli adreslerin kaçı açıldı, normal sitelerden hangileri bozuldu.
function Get-MethodResult([string]$Key, [hashtable]$Score, [string[]]$Blocked, [string[]]$Controls) {
    $opened = @($Blocked  | Where-Object { $Score[$_] -eq 2 })
    return [pscustomobject]@{
        Key    = $Key
        Opened = $opened.Count
        Closed = @($Blocked  | Where-Object { $Score[$_] -lt 2 })
        Broken = @($Controls | Where-Object { $Score[$_] -eq 0 })
        Good   = ($opened.Count -eq $Blocked.Count)
    }
}

# En iyi sonuç: normal siteleri bozmayanlar arasında en çok engelli adresi açan (eşitse önce denenen). Yoksa $null.
function Select-BestResult([object[]]$Results) {
    $best = $null
    foreach ($r in $Results) {
        if ($r.Broken.Count -or -not $r.Opened) { continue }
        if (-not $best -or $r.Opened -gt $best.Opened) { $best = $r }
    }
    return $best
}

function Set-Progress([string]$Text) {
    $lblAuto.Text = $Text
    [Windows.Forms.Application]::DoEvents()
}

# Çalışan yöntemi bulur ve kaydeder. Normalde uygun ilk yöntemde durur; -All verilirse hepsini dener.
function Start-AutoFind([switch]$All) {
    if (-not (Test-Path -LiteralPath $ExePath)) { Show-Error "goodbyedpi.exe bulunamadı:`n$ExePath"; return }
    if (-not (Test-Path -LiteralPath $CurlPath)) { Show-Error 'Bu özellik için Windows 10 (1803) veya daha yenisi gerekir. Yöntemi Gelişmiş bölümünden elle seçebilirsiniz.'; return }

    $custom = $null
    if ($txtUrl.Text.Trim()) {
        $custom = ConvertTo-HostName $txtUrl.Text
        if (-not $custom) { Show-Error 'Gelişmiş bölümündeki test adresi geçersiz. Örnek: discord.com'; return }
    }
    if (Get-Process -Name RemotePlay -ErrorAction SilentlyContinue) {
        Show-Error 'PS Remote Play açık. Deneme sırasında çökeceği için önce onu kapatın.'
        return
    }
    if (Get-Process -Name winws, winws2 -ErrorAction SilentlyContinue) {
        Show-Error 'Zapret (winws) çalışıyor. Sonuçlar yanıltıcı olacağı için önce onu kapatın.'
        return
    }

    $order = @(Get-TestOrder -All:$All)
    $r = [Windows.Forms.MessageBox]::Show($form,
        $(if ($All) { "$($order.Count) yöntemin hepsi sırayla denenecek (en fazla 3-4 dakika).`n" }
          else      { "Bağlantınızda çalışan yöntem aranacak. Çoğu zaman 1 dakikadan kısa sürer, en fazla 3-4 dakika.`n" }) +
        "Bu sırada engelli siteler açılmayabilir; açık olan diğer goodbyedpi.exe pencereleri kapatılır.`n`nDevam edilsin mi?",
        $AppTitle, 'YesNo', 'Question')
    if ($r -ne 'Yes') { return }

    if ($custom) { $Settings.TestUrl = "https://$custom"; Save-Settings }
    Set-Busy $true
    $txtLog.Clear()
    $script:ReportCustomHost = if ($custom -and $TestBlocked -notcontains $custom) { $custom } else { $null }
    $st = Get-ServiceState
    $wasRunning = [bool]($st.Exists -and $st.Running)
    $stopped = $false
    $results = New-Object Collections.Generic.List[object]
    $best = $null
    $blocked = @()
    $fail = ''
    try {
        Set-Progress 'Hazırlanıyor...'
        $candidates = @(@($custom) + $TestBlocked | Where-Object { $_ } | Select-Object -Unique)
        $ips = Resolve-TestHosts @(@($candidates + $TestControls) | Select-Object -Unique)
        if (-not $ips.Count) { throw 'Adresler çözülemedi. İnternet bağlantınızı kontrol edin.' }

        $stopped = $true
        if ($wasRunning) {
            & sc.exe stop $ServiceName | Out-Null
            if (-not (Wait-ServiceStopped)) { throw 'Servis durdurulamadı. Biraz bekleyip tekrar deneyin.' }
        }
        Get-Process -Name goodbyedpi -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
        Wait-WithUi 800

        Set-Progress 'Engelli adresler belirleniyor...'
        $base = Measure-Hosts $ips
        # Yöntemler yalnızca korumasız açılmayan adreslerle ayırt edilebilir.
        $blocked  = @($candidates   | Where-Object { $ips.ContainsKey($_) -and $base[$_] -eq 0 })
        $controls = @($TestControls | Where-Object { $ips.ContainsKey($_) -and $base[$_] -eq 2 })
        Write-Log "Korumasız: $($blocked.Count) adres engelli, $($controls.Count) normal site açık."
        if ($blocked.Count) { Write-Log ('  engelli: ' + ($blocked -join ', ')) }
        if (-not $controls.Count) { throw 'Normal siteler de açılmıyor. İnternet bağlantınızı kontrol edin.' }

        if ($blocked.Count) {
            $n = 0
            foreach ($k in $order) {
                $n++
                Set-Progress "Deneniyor ($n/$($order.Count)): $($Methods[$k].Name)"
                $p = Start-Process -FilePath $ExePath -ArgumentList (Get-MethodArgs $k) -WorkingDirectory (Split-Path $ExePath) `
                        -WindowStyle Hidden -PassThru
                # İlk denemede WinDivert sürücüsü yükleneceği için daha uzun bekle.
                Wait-WithUi $(if ($n -eq 1) { 3500 } else { 1500 })
                if ($p.HasExited) {
                    Write-Log "$($Methods[$k].Name): başlatılamadı"
                    continue
                }
                $score = Measure-Hosts $ips $blocked
                $died = $p.HasExited
                if (-not $died) { Stop-Process -Id $p.Id -Force -ErrorAction SilentlyContinue; [void]$p.WaitForExit(3000) }
                Wait-WithUi 300
                if ($died) { Write-Log "$($Methods[$k].Name): deneme sırasında kapandı"; continue }

                $res = Get-MethodResult $k $score $blocked $controls
                $results.Add($res)
                Write-Log ("$($Methods[$k].Name): $($res.Opened)/$($blocked.Count) engelli adres açıldı" +
                    $(if ($res.Broken.Count) { '; BOZULAN: ' + ($res.Broken -join ', ') }))
                if ($res.Opened -and $res.Closed.Count) { Write-Log ('  açılmayan: ' + ($res.Closed -join ', ')) }
                if (-not $All -and $res.Good -and -not $res.Broken.Count) { break }
            }
            $best = Select-BestResult $results.ToArray()
        }
    } catch {
        $fail = $_.Exception.Message
        Write-Log "HATA: $fail"
    } finally {
        Get-Process -Name goodbyedpi -ErrorAction SilentlyContinue |
            Where-Object { $_.Path -eq $ExePath } | Stop-Process -Force -ErrorAction SilentlyContinue
        if ($stopped) {
            if ($wasRunning) {
                & sc.exe start $ServiceName | Out-Null
                Wait-WithUi 1000
            } else {
                # Önceden kapalıydı; denemenin yüklediği WinDivert sürücüsünü de geride bırakma.
                Stop-WinDivertDriver
            }
        }
        Set-Busy $false
        Update-Status
        Update-MethodUi
    }

    if ($fail) { Show-Error $fail; return }
    if (-not $blocked.Count) {
        Show-Info 'Denenen adreslerin hepsi koruma olmadan da açılıyor; bu bağlantıda yöntem aramaya gerek yok.'
        return
    }
    if (-not $best) {
        Write-Log 'Uygun yöntem bulunamadı.'
        Show-Error ("Bu bağlantıda çalışan bir yöntem bulunamadı; ayarlarınız değiştirilmedi.`n`n" +
            'Gelişmiş bölümündeki "Raporu Kopyala" ile sonucu GitHub sayfamızda paylaşırsanız sağlayıcınız için yöntem ekleyebiliriz.')
        return
    }

    Write-Log "Seçilen: $($Methods[$best.Key].Name)"
    $Settings.Methods[$Settings.Isp] = $best.Key
    Save-Settings
    Update-MethodUi
    $note = if ($best.Closed.Count) { "`n`nŞu adresler yine de açılmadı: " + ($best.Closed -join ', ') } else { '' }

    if ($st.Running -and $st.Ours) {
        $mode = $st.Mode
    } else {
        $r = [Windows.Forms.MessageBox]::Show($form,
            "Çalışan yöntem bulundu ve kaydedildi: $($Methods[$best.Key].Name)$note`n`nStandart mod şimdi açılsın mı?",
            $AppTitle, 'YesNo', 'Question')
        if ($r -ne 'Yes') { return }
        $mode = 'standart'
    }
    Set-Mode $mode
    if ($script:ActiveMode -ne $mode) { return }   # Set-Mode hatayı zaten gösterdi

    # Son denetim: yöntem çalışıyor, seçili DNS de adresi doğru çözüyor mu? (Güvenli Liste'de olmayan adres denetlenmez.)
    $check = @($blocked | Where-Object { $best.Closed -notcontains $_ -and ($mode -ne 'liste' -or (Test-InList $_)) })[0]
    if ($check) {
        Set-Busy $true
        Set-Progress 'Son denetim yapılıyor...'
        $t = Test-Url "https://$check"
        if (-not $t.Ok) { $t = Test-Url "https://$check" }
        Set-Busy $false
        Update-Status
        Update-MethodUi
        if (-not $t.Ok) {
            Write-Log "Son denetim: $check açılmadı ($($t.Info))"
            Show-Error ("Yöntem bulundu ama $check seçili DNS ile açılmadı.`n" +
                'Gelişmiş bölümünden başka bir DNS seçip yeniden deneyin.')
            return
        }
        Write-Log "Son denetim: $check açıldı ($($t.Ms) ms)"
    }
    Show-Info "Hazır. Çalışan yöntem: $($Methods[$best.Key].Name)$note"
}

function Test-InList([string]$HostName) {
    foreach ($h in Get-ListHosts) {
        if ($HostName -eq $h -or $HostName.EndsWith(".$h")) { return $true }
    }
    return $false
}

# Paylaşılabilir rapor: IP adresi, bilgisayar adı veya elle yazılan test adresi içermez.
function Get-ReportText {
    $log = $txtLog.Text.Trim()
    if ($script:ReportCustomHost) { $log = $log.Replace($script:ReportCustomHost, '(özel adres)') }
    return @(
        'GoodbyeDPI Türkiye QOL - yöntem raporu'
        "Sağlayıcı: $($Settings.Isp)"
        "Tarih: $(Get-Date -Format 'yyyy-MM-dd')   Windows: $([Environment]::OSVersion.Version.Build)   Yeni motor: $(if ($HasSeqovl) { 'evet' } else { 'hayır' })"
        ''
        $log
    ) -join "`r`n"
}

# --- Olaylar ---
$btnStd.add_Click({  Set-Mode 'standart' })
$btnList.add_Click({ Set-Mode 'liste' })
$btnOff.add_Click({  Set-Mode 'kapali' })
$btnUninstall.add_Click({ Set-Mode 'kaldir' })
$btnManage.add_Click({ Show-ListEditor })
$btnAuto.add_Click({ Start-AutoFind })
$btnTest.add_Click({ Start-AutoFind -All })
$btnAdv.add_Click({ Set-AdvancedVisible (-not $grpSet.Visible) })
$btnCopy.add_Click({
    if (-not $txtLog.Text.Trim()) { Show-Info 'Henüz sonuç yok. Önce "Otomatik Bul" veya "Tüm Yöntemleri Dene" düğmesine basın.'; return }
    try {
        [Windows.Forms.Clipboard]::SetText((Get-ReportText))
        Show-Info 'Rapor kopyalandı. IP adresiniz veya kişisel bilginiz rapora yazılmaz.'
    } catch { Show-Error 'Rapor kopyalanamadı, yeniden deneyin.' }
})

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

$cmbDns.add_SelectedIndexChanged({
    if ($script:Loading -or $cmbDns.SelectedIndex -lt 0) { return }
    $k = $DnsKeys[$cmbDns.SelectedIndex]
    if ($DnsOptions[$k].Doh -and -not (Test-DohSupported)) {
        Show-Error 'Şifreli DNS (Cloudflare / Google) için Windows 11 gerekir. DNS olarak Yandex veya Quad9 seçin.'
        Update-MethodUi
        return
    }
    $Settings.Dns = $k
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
    if ($script:IsBusy) { $e.Cancel = $true; return }
    # Pencere kapatılınca panel kapanmaz, sistem tepsisine gizlenir. Dışarıdan gelen kapatma isteği (WM_CLOSE)
    # 'TaskManagerClosing' olarak gelir; o da gizlemeli, yoksa pencere yok edilir ve bir daha açılamaz.
    # Yalnızca Windows kapanırken veya panelden çıkılırken engel olunmaz.
    $quit = $script:Quitting -or $e.CloseReason -in @('WindowsShutDown', 'ApplicationExitCall')
    Write-PanelLog ("Pencere kapatma isteği ($($e.CloseReason)): " + $(if ($quit) { 'kapanıyor' } else { 'tepsiye gizlendi' }))
    if (-not $quit) {
        $e.Cancel = $true
        $form.Hide()
        if (-not $Settings.TrayHintShown) {
            Show-TrayTip 'Panel burada çalışmaya devam ediyor. Modu değiştirmek için simgeye tıklayın.'
            $Settings.TrayHintShown = $true
            try { Save-Settings } catch { }
        }
    }
})

$miStd.add_Click({   Set-ModeFromTray 'standart' })
$miList.add_Click({  Set-ModeFromTray 'liste' })
$miOff.add_Click({   Set-ModeFromTray 'kapali' })
$miPanel.add_Click({ Show-Panel })
$miAuto.add_Click({
    try {
        if (Test-AutoStart) { Disable-AutoStart } else { Enable-AutoStart }
    } catch { Show-Error $_.Exception.Message }
})
$miExit.add_Click({
    if ($script:IsBusy) { return }
    Write-PanelLog 'Menüden "Panelden Çık" seçildi.'
    $script:Quitting = $true
    $trayIcon.Visible = $false
    [Windows.Forms.Application]::ExitThread()
})
$trayMenu.add_Opening({
    if ($script:IsBusy) { return }
    try { Update-Status; $miAuto.Checked = Test-AutoStart } catch { }
})
# Sol tıklama da sağ tıklama gibi menüyü açsın. Show() kullanılırsa menü dışarı tıklayınca kapanmıyor;
# NotifyIcon'un kendi iç yöntemi bunu doğru yapar.
$showTrayMenu = [Windows.Forms.NotifyIcon].GetMethod('ShowContextMenu', [Reflection.BindingFlags]'Instance, NonPublic')
$trayIcon.add_MouseUp({
    param($sender, $e)
    if ($e.Button -eq 'Left') { [void]$showTrayMenu.Invoke($trayIcon, $null) }
})

# Kısayola yeniden tıklandığında (başka bir kopya olayı tetikler) pencereyi göster.
$showTimer = New-Object Windows.Forms.Timer
$showTimer.Interval = 300
$showTimer.add_Tick({ if ($ShowEvent.WaitOne(0)) { Show-Panel } })

# Servis panel dışından değişirse simge de güncellensin.
$statusTimer = New-Object Windows.Forms.Timer
$statusTimer.Interval = 15000
$statusTimer.add_Tick({
    if ($script:IsBusy) { return }
    try { Update-Status } catch { }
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
        if ($st0.DnsKey) { $Settings.Dns = $st0.DnsKey }
        Save-Settings
    }
}

Update-MethodUi
Update-Status
$trayIcon.Visible = $true
$showTimer.Start()
$statusTimer.Start()
Write-PanelLog ('Panel açıldı' + $(if ($Tray) { ' (tepside).' } else { '.' }))
try {
    if (-not $Tray) { $form.Show(); $form.Activate() }
    [Windows.Forms.Application]::Run()
} catch {
    Write-PanelLog "HATA: $($_.Exception)"
    throw
} finally {
    Write-PanelLog 'Panel kapandı.'
    $showTimer.Stop()
    $statusTimer.Stop()
    $trayIcon.Visible = $false
    $trayIcon.Dispose()
    $ShowEvent.Dispose()
}
