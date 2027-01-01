# Gerçek hat testi: hangi DPI atlatma yönteminin bu internet bağlantısında çalıştığını ölçer.
#
# Kullanım: hat-testi.cmd dosyasına çift tıklayın (yönetici izni ister).
#   -Kuru : servise, sürücüye ve goodbyedpi'a dokunmadan yalnızca şu anki durumu ölçer (yönetici izni gerekmez).
#
# Çalışan GoodbyeDPI servisi test süresince durdurulur, sonunda yeniden başlatılır. Servisin ayarları değişmez.
# Gereken dosyalar: bin\goodbyedpi.exe, bin\WinDivert.dll, bin\WinDivert64.sys (depoya girmez, derlenerek konur).
param([switch]$Kuru)

$ErrorActionPreference = 'Stop'
try { [Console]::OutputEncoding = [Text.Encoding]::UTF8 } catch { }

$ServiceName = 'GoodbyeDPI'
$Exe         = Join-Path $PSScriptRoot 'bin\goodbyedpi.exe'
$ReportPath  = Join-Path $PSScriptRoot 'hat-testi-sonuc.txt'
$Curl        = Join-Path $env:SystemRoot 'System32\curl.exe'
$Rounds      = 2
$TimeoutSec  = 6

$Groups = [ordered]@{
    'Engelli'  = @('discord.com', 'updates.discord.com', 'gateway.discord.gg', 'cdn.discordapp.com', 'www.roblox.com')
    # Örtüşmeli bölmenin bozabileceği Windows sunucuları
    'Windows'  = @('www.iis.net', 'login.live.com', 'login.microsoftonline.com')
    'Normal'   = @('www.google.com', 'github.com', 'www.sgk.gov.tr', 'www.osym.gov.tr', 'www.ziraatbank.com.tr')
}

$Methods = @(
    @{ Name = 'Korumasız';                         Args = $null }
    @{ Name = '-9 (şu anki motor)';                Args = '-9' }
    @{ Name = '-5, TTL 5';                         Args = '-5 --set-ttl 5' }
    @{ Name = 'TTL 3';                             Args = '--set-ttl 3' }
    @{ Name = 'Ters sıra, örtüşmesiz';             Args = '-e 2 --reverse-frag --max-payload' }
    @{ Name = 'Örtüşme (sahte bayt)';              Args = '-e 2 --seqovl 1 --max-payload' }
    @{ Name = 'Örtüşme (gerçek bayt)';             Args = '-e 2 --seqovl 1 --seqovl-same --max-payload' }
    @{ Name = 'Ad ortası + örtüşme (sahte)';       Args = '-e 2 --seqovl 1 --frag-mid-sni --max-payload' }
    @{ Name = 'Ad ortası + örtüşme (gerçek)';      Args = '-e 2 --seqovl 1 --seqovl-same --frag-mid-sni --max-payload' }
    @{ Name = 'TTL 5, boş sahte paket';            Args = '--set-ttl 5 --fake-from-hex 00000000' }
)

$Report = New-Object Collections.Generic.List[string]
function Out-Line([string]$Text = '') { Write-Host $Text; $Report.Add($Text) }

function Test-Admin {
    $id = [Security.Principal.WindowsIdentity]::GetCurrent()
    return (New-Object Security.Principal.WindowsPrincipal($id)).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}

function Get-ServiceState([string]$Name) {
    $s = Get-CimInstance Win32_Service -Filter "Name='$Name'" -ErrorAction SilentlyContinue
    if ($s) { return $s.State }
    return $null
}

function Wait-ServiceState([string]$Name, [string]$State, [int]$Seconds = 15) {
    $sw = [Diagnostics.Stopwatch]::StartNew()
    while ($sw.Elapsed.TotalSeconds -lt $Seconds) {
        if ((Get-ServiceState $Name) -eq $State) { return $true }
        Start-Sleep -Milliseconds 300
    }
    return $false
}

# Adresler bir kez, şifreli DNS ile çözülür. Böylece DNS engeli DPI sonucunu etkilemez.
function Resolve-Secure([string]$HostName) {
    foreach ($url in "https://1.1.1.1/dns-query?name=$HostName&type=A", "https://8.8.8.8/resolve?name=$HostName&type=A") {
        $json = (& $Curl -s -m 6 -H 'accept: application/dns-json' $url) -join ''
        if ($LASTEXITCODE -ne 0 -or -not $json) { continue }
        try { $a = @(($json | ConvertFrom-Json).Answer | Where-Object { $_.type -eq 1 }) } catch { continue }
        if ($a.Count) { return [string]$a[0].data }
    }
    return $null
}

# Tüm adresleri aynı anda dener. Sertifika doğrulanarak TLS bağlantısı kurulabildiyse adres "açık" sayılır.
function Test-Hosts([hashtable]$Ips) {
    $jobs = foreach ($h in $Ips.Keys) {
        $psi = New-Object Diagnostics.ProcessStartInfo
        $psi.FileName = $Curl
        $psi.Arguments = "-s -o NUL -I --http1.1 -m $TimeoutSec --resolve ${h}:443:$($Ips[$h]) -w `"%{http_code} %{time_appconnect}`" https://$h/"
        $psi.UseShellExecute = $false
        $psi.CreateNoWindow = $true
        $psi.RedirectStandardOutput = $true
        @{ Host = $h; Proc = [Diagnostics.Process]::Start($psi) }
    }
    $res = @{}
    foreach ($j in $jobs) {
        $out = $j.Proc.StandardOutput.ReadToEnd()
        $j.Proc.WaitForExit()
        $res[$j.Host] = ($j.Proc.ExitCode -eq 0 -and $out -match '^[1-5]\d\d ')
    }
    return $res
}

function Invoke-Measure([hashtable]$Ips) {
    $score = @{}
    foreach ($h in $Ips.Keys) { $score[$h] = 0 }
    for ($r = 0; $r -lt $Rounds; $r++) {
        $t = Test-Hosts $Ips
        foreach ($h in $t.Keys) { if ($t[$h]) { $score[$h]++ } }
    }
    return $score
}

if (-not $Kuru -and -not (Test-Admin)) {
    Start-Process powershell.exe -Verb RunAs -ArgumentList "-NoProfile -ExecutionPolicy Bypass -File `"$PSCommandPath`""
    return
}

$wasRunning = $false
$proc = $null
$touched = $false
try {
    Write-Host ''
    Write-Host '=== DPI yöntemleri hat testi ===' -ForegroundColor Cyan
    if (-not $Kuru) {
        foreach ($f in 'goodbyedpi.exe', 'WinDivert.dll', 'WinDivert64.sys') {
            if (-not (Test-Path -LiteralPath (Join-Path $PSScriptRoot "bin\$f"))) { throw "Eksik dosya: bin\$f" }
        }
        if (Get-Process -Name RemotePlay -ErrorAction SilentlyContinue) {
            throw 'PS Remote Play açık; test onu çökertir. Kapatıp yeniden deneyin.'
        }
        Write-Host 'GoodbyeDPI servisi kısa süre durdurulacak ve test sonunda yeniden başlatılacak.'
        Write-Host 'Test yaklaşık 2-3 dakika sürer. Bitene kadar bu pencereyi kapatmayın.'
        Write-Host 'Pencere yanlışlıkla kapanırsa panelden modu yeniden seçmeniz yeterlidir.'
        [void](Read-Host 'Başlamak için Enter tuşuna basın (vazgeçmek için pencereyi kapatın)')
    }

    Write-Host 'Adresler çözülüyor...'
    $ips = @{}
    foreach ($h in ($Groups.Values | ForEach-Object { $_ })) {
        $ip = Resolve-Secure $h
        if ($ip) { $ips[$h] = $ip } else { Write-Host "  çözülemedi, atlanıyor: $h" -ForegroundColor Yellow }
    }
    if (-not $ips.Count) { throw 'Hiçbir adres çözülemedi. İnternet bağlantısını kontrol edin.' }

    if (-not $Kuru) {
        $wasRunning = (Get-ServiceState $ServiceName) -eq 'Running'
        $touched = $true
        if ($wasRunning) {
            & sc.exe stop $ServiceName | Out-Null
            if (-not (Wait-ServiceState $ServiceName 'Stopped')) { throw 'GoodbyeDPI servisi durdurulamadı.' }
        }
        Start-Sleep -Milliseconds 800
        if (Get-Process -Name goodbyedpi, winws, winws2 -ErrorAction SilentlyContinue) {
            throw 'Başka bir DPI programı açık (goodbyedpi/winws). Kapatıp yeniden deneyin.'
        }
    }

    Out-Line "Tarih: $(Get-Date -Format 'yyyy-MM-dd HH:mm')   Her adres $Rounds kez denendi."
    Out-Line ''
    $list = if ($Kuru) { @(@{ Name = 'Şu anki durum'; Args = $null }) } else { $Methods }
    $base = $null
    foreach ($m in $list) {
        if ($m.Args) {
            $proc = Start-Process -FilePath $Exe -ArgumentList $m.Args -WorkingDirectory (Split-Path $Exe) -WindowStyle Hidden -PassThru
            Start-Sleep -Milliseconds 2500
            if ($proc.HasExited) {
                Out-Line ('{0,-32} BAŞLATILAMADI (kod {1})' -f $m.Name, $proc.ExitCode)
                $proc = $null
                continue
            }
        }
        $score = Invoke-Measure $ips
        if ($m.Args) {
            if ($proc.HasExited) { Out-Line "  UYARI: program test sırasında kapandı, aşağıdaki satır geçersiz." }
            else { Stop-Process -Id $proc.Id -Force; [void]$proc.WaitForExit(3000) }
            $proc = $null
            Start-Sleep -Milliseconds 500
        }
        if (-not $base) { $base = $score }

        $cells = foreach ($g in $Groups.Keys) {
            $hosts = @($Groups[$g] | Where-Object { $ips.ContainsKey($_) })
            $sum = 0
            foreach ($h in $hosts) { $sum += $score[$h] }
            '{0} {1,2}/{2,-2}' -f $g, $sum, ($hosts.Count * $Rounds)
        }
        Out-Line ('{0,-32} {1}' -f $m.Name, ($cells -join '   '))
        $bad = @($ips.Keys | Where-Object { $score[$_] -lt $Rounds } | Sort-Object)
        if ($bad.Count) { Out-Line ('    sorunlu: ' + (($bad | ForEach-Object { "$_ ($($score[$_])/$Rounds)" }) -join ', ')) }
    }

    if (-not $Kuru -and $base) {
        $open = @($Groups['Engelli'] | Where-Object { $base.ContainsKey($_) -and $base[$_] -eq $Rounds })
        if ($open.Count) {
            Out-Line ''
            Out-Line ('Not: korumasız da açılan adresler yöntemleri ayırt etmez: ' + ($open -join ', '))
        }
    }
} catch {
    Out-Line ''
    Out-Line ('HATA: ' + $_.Exception.Message)
} finally {
    if ($proc -and -not $proc.HasExited) { Stop-Process -Id $proc.Id -Force -ErrorAction SilentlyContinue }
    if ($touched) {
        if ($wasRunning) {
            # Durdurma yarıda kaldıysa önce tamamlanmasını bekle
            if ((Get-ServiceState $ServiceName) -eq 'Stop Pending') { [void](Wait-ServiceState $ServiceName 'Stopped') }
            if ((Get-ServiceState $ServiceName) -ne 'Running') { & sc.exe start $ServiceName | Out-Null }
            if (Wait-ServiceState $ServiceName 'Running') {
                Write-Host 'GoodbyeDPI servisi yeniden çalışıyor.' -ForegroundColor Green
            } else {
                Write-Host 'UYARI: servis yeniden başlatılamadı. Panelden modu yeniden seçin.' -ForegroundColor Red
            }
        } else {
            # Testten önce kapalıydı: testin yüklediği sürücüyü geride bırakma
            & sc.exe stop WinDivert | Out-Null
        }
    }
    if ($Report.Count) {
        [IO.File]::WriteAllLines($ReportPath, $Report, (New-Object Text.UTF8Encoding($true)))
        Write-Host "Sonuç kaydedildi: $ReportPath"
    }
    if (-not $Kuru) { [void](Read-Host 'Kapatmak için Enter tuşuna basın') }
}
