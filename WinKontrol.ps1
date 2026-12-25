#Requires -Version 5.1
<#
.SYNOPSIS
  Windows güvenlik ayarlarını okur, Türkçe bir rapor hazırlar. Hiçbir ayarı değiştirmez.
.DESCRIPTION
  Yönetici izni istemez, internete bağlanmaz. Yazdığı tek şey rapor dosyasıdır.
  Rapora bilgisayar adı, kullanıcı adı ve IP adresi yazılmaz.
.PARAMETER Rapor
  HTML raporunun yolu. Verilmezse betiğin yanındaki WinKontrol-rapor.html dosyasına yazılır.
.PARAMETER Json
  Verilirse sonuçlar ayrıca bu dosyaya JSON olarak yazılır.
.PARAMETER Ac
  Rapor bitince tarayıcıda açılır.
.EXAMPLE
  powershell -ExecutionPolicy Bypass -File .\WinKontrol.ps1 -Ac
#>
[CmdletBinding()]
param([string]$Rapor, [string]$Json, [switch]$Ac)

Set-StrictMode -Version 2
$ErrorActionPreference = 'Stop'

function Sonuc([ValidateSet('iyi', 'dikkat', 'risk', 'bilinmiyor')][string]$Durum, [string]$Aciklama) {
    [pscustomobject]@{ Durum = $Durum; Aciklama = $Aciklama }
}

function Deger([string]$Yol, [string]$Ad) {
    # Kayıt defterinden okur. Anahtar ya da değer yoksa $null döner.
    $anahtar = Get-Item -LiteralPath $Yol -ErrorAction SilentlyContinue
    if ($anahtar) { $anahtar.GetValue($Ad, $null) }
}

function Gizle([string]$Metin) {
    # Kullanıcı ve bilgisayar adını rapordan çıkarır.
    foreach ($cift in @($env:USERPROFILE, '%USERPROFILE%'), @($env:USERNAME, '%USERNAME%'), @($env:COMPUTERNAME, '%COMPUTERNAME%')) {
        if ($cift[0]) { $Metin = $Metin -replace [regex]::Escape($cift[0]), $cift[1] }
    }
    $Metin
}

function ProgramYolu([string]$Komut) {
    # Başlangıç komutundan çalıştırılan dosyayı ayıklar.
    $k = [Environment]::ExpandEnvironmentVariables($Komut).Trim()
    if ($k -match '^"([^"]+)"') { return $Matches[1] }
    if ($k -match '^(.+?\.(exe|com|bat|cmd|vbs|js|ps1|lnk))(\s|$)') { return $Matches[1] }
    ($k -split '\s+')[0]
}

# Her kontrol iki parçadır: Oku sistemi okur, Karar okunan değeri yorumlar.
# Karar sisteme dokunmaz, bu yüzden test\test.ps1 onu uydurma değerlerle sınayabilir.
$Kontroller = @(
    @{
        Kod = 'virus'; Grup = 'Koruma'; Ad = 'Gerçek zamanlı virüs koruması'
        Neden = 'İndirilen ve açılan dosyalar çalışmadan önce taranır.'
        Duzelt = 'Windows Güvenliği > Virüs ve tehdit koruması > Ayarları yönet > Gerçek zamanlı koruma.'
        Oku = {
            $m = Get-MpComputerStatus -ErrorAction SilentlyContinue
            $diger = @(Get-CimInstance -Namespace root/SecurityCenter2 -ClassName AntiVirusProduct |
                    Where-Object { $_.displayName -notmatch 'Defender' } | ForEach-Object { $_.displayName })
            @{ Acik = [bool]($m -and $m.RealTimeProtectionEnabled); Diger = $diger }
        }
        Karar = {
            param($v)
            if ($v.Acik) { Sonuc iyi 'Microsoft Defender çalışıyor.' }
            elseif ($v.Diger.Count) { Sonuc dikkat "Defender kapalı, kayıtlı program: $($v.Diger -join ', '). Bu programın açık ve lisansının geçerli olduğuna bak." }
            else { Sonuc risk 'Defender kapalı ve başka bir virüs programı görünmüyor.' }
        }
    }
    @{
        Kod = 'imza'; Grup = 'Koruma'; Ad = 'Virüs tanımlarının güncelliği'
        Neden = 'Eski tanımlar yeni zararlıları tanımaz.'
        Duzelt = 'Windows Güvenliği > Virüs ve tehdit koruması > Koruma güncelleştirmeleri.'
        Oku = { $m = Get-MpComputerStatus; @{ Acik = $m.AntivirusEnabled; Gun = [long]$m.AntivirusSignatureAge } }
        Karar = {
            param($v)
            if (-not $v.Acik) { Sonuc bilinmiyor 'Defender etkin değil, tanımları kullandığın programdan kontrol et.' }
            elseif ($v.Gun -le 3) { Sonuc iyi $(if ($v.Gun) { "Tanımlar $($v.Gun) günlük." } else { 'Tanımlar bugün yenilenmiş.' }) }
            elseif ($v.Gun -le 14) { Sonuc dikkat "Tanımlar $($v.Gun) gündür yenilenmemiş." }
            else { Sonuc risk 'Tanımlar iki haftadan eski.' }
        }
    }
    @{
        Kod = 'kurcalama'; Grup = 'Koruma'; Ad = 'Kurcalamaya karşı koruma'
        Neden = 'Zararlı yazılımların ilk işi çoğu zaman virüs korumasını kapatmaktır. Bu ayar buna izin vermez.'
        Duzelt = 'Windows Güvenliği > Virüs ve tehdit koruması > Ayarları yönet > Kurcalama Koruması.'
        Oku = { $m = Get-MpComputerStatus; @{ Defender = $m.AntivirusEnabled; Acik = $m.IsTamperProtected } }
        Karar = {
            param($v)
            if (-not $v.Defender) { Sonuc bilinmiyor 'Defender etkin değil.' }
            elseif ($v.Acik) { Sonuc iyi 'Açık.' } else { Sonuc risk 'Kapalı.' }
        }
    }
    @{
        Kod = 'istenmeyen'; Grup = 'Koruma'; Ad = 'İstenmeyen uygulama engeli'
        Neden = 'Reklam yazılımı ve paketle gelen programlar virüs sayılmadığı için ayrı bir ayarla engellenir.'
        Duzelt = 'Windows Güvenliği > Uygulama ve tarayıcı denetimi > İtibar tabanlı koruma ayarları.'
        Oku = { @{ Mod = [int](Get-MpPreference).PUAProtection } }
        Karar = {
            param($v)
            switch ($v.Mod) {
                1 { Sonuc iyi 'Açık.' }
                2 { Sonuc dikkat 'Yalnız kayıt tutuyor, engellemiyor.' }
                default { Sonuc dikkat 'Kapalı.' }
            }
        }
    }
    @{
        Kod = 'duvar'; Grup = 'Ağ'; Ad = 'Güvenlik duvarı'
        Neden = 'Aynı ağdaki başka cihazların bilgisayarına bağlanmasını engeller.'
        Duzelt = 'Windows Güvenliği > Güvenlik duvarı ve ağ koruması. Üç ağ türü de açık olmalı.'
        Oku = { @(Get-NetFirewallProfile -PolicyStore ActiveStore | ForEach-Object { @{ Ad = "$($_.Name)"; Acik = "$($_.Enabled)" -eq 'True'; Gelen = "$($_.DefaultInboundAction)" } }) }
        Karar = {
            param($v)
            $adlar = @{ Domain = 'etki alanı'; Private = 'özel'; Public = 'ortak' }
            $kapali = @($v | Where-Object { -not $_.Acik } | ForEach-Object { $adlar[$_.Ad] })
            $serbest = @($v | Where-Object { $_.Acik -and $_.Gelen -eq 'Allow' } | ForEach-Object { $adlar[$_.Ad] })
            if ($kapali.Count) { Sonuc risk "Kapalı olan ağ türü: $($kapali -join ', ')." }
            elseif ($serbest.Count) { Sonuc risk "Açık ama gelen bağlantılara izin veriyor: $($serbest -join ', ')." }
            else { Sonuc iyi 'Üç ağ türünde de açık.' }
        }
    }
    @{
        Kod = 'uzakmasaustu'; Grup = 'Ağ'; Ad = 'Uzak Masaüstü'
        Neden = 'İnternete açık Uzak Masaüstü, fidye yazılımlarının en sık kullandığı giriş yollarından biridir.'
        Duzelt = 'Ayarlar > Sistem > Uzak Masaüstü. Kullanmıyorsan kapat, kullanıyorsan yalnız VPN üzerinden eriş.'
        Oku = {
            $k = 'HKLM:\SYSTEM\CurrentControlSet\Control\Terminal Server'
            @{ Kapali = (Deger $k 'fDenyTSConnections') -ne 0; Kimlik = (Deger "$k\WinStations\RDP-Tcp" 'UserAuthentication') -eq 1 }
        }
        Karar = {
            param($v)
            if ($v.Kapali) { Sonuc iyi 'Kapalı.' }
            elseif ($v.Kimlik) { Sonuc dikkat 'Açık. Kullanmıyorsan kapat.' }
            else { Sonuc risk 'Açık ve ağ düzeyinde kimlik doğrulama istemiyor.' }
        }
    }
    @{
        Kod = 'smb1'; Grup = 'Ağ'; Ad = 'Eski dosya paylaşımı (SMBv1)'
        Neden = 'WannaCry bu eski protokoldeki açıkla yayıldı.'
        Duzelt = 'Başlat''ta "Windows özelliklerini aç veya kapat" yazıp SMB 1.0/CIFS seçeneğini kaldır.'
        Oku = { @{ Durum = [int](Get-CimInstance Win32_OptionalFeature -Filter "Name='SMB1Protocol'" | Select-Object -First 1 -ExpandProperty InstallState) } }
        Karar = { param($v) if ($v.Durum -eq 1) { Sonuc risk 'Açık.' } else { Sonuc iyi 'Kapalı.' } }
    }
    @{
        Kod = 'paylasim'; Grup = 'Ağ'; Ad = 'Paylaşılan klasörler'
        Neden = 'Unutulmuş bir paylaşım, ağdaki herkese dosyalarını açabilir.'
        Duzelt = 'PowerShell''de Get-SmbShare yazıp listeye bak, gerekmeyeni klasörün Paylaşım sekmesinden kapat.'
        Oku = { @{ Sayi = @(Get-SmbShare | Where-Object { -not $_.Special -and $_.Name -ne 'print$' }).Count } }
        Karar = { param($v) if ($v.Sayi) { Sonuc dikkat "$($v.Sayi) paylaşım var. Hâlâ gerekli mi, kime açık, bak." } else { Sonuc iyi 'Paylaşılan klasör yok.' } }
    }
    @{
        Kod = 'servis'; Grup = 'Ağ'; Ad = 'Ağa açık veritabanı ve uzaktan yönetim'
        Neden = 'Geliştirme için kurulan veritabanları çoğu zaman parolasızdır ve bütün ağı dinler.'
        Duzelt = 'Programın ayarında dinleme adresini 127.0.0.1 yap ya da kullanmadığında kapat.'
        Oku = { @(Get-NetTCPConnection -State Listen | Where-Object { $_.LocalAddress -in '0.0.0.0', '::' } | ForEach-Object { [int]$_.LocalPort } | Sort-Object -Unique) }
        Karar = {
            param($v)
            $bilinen = [ordered]@{ 21 = 'FTP'; 23 = 'Telnet'; 1433 = 'SQL Server'; 2375 = 'Docker'; 3306 = 'MySQL'; 5432 = 'PostgreSQL'; 5900 = 'VNC'; 6379 = 'Redis'; 9200 = 'Elasticsearch'; 11211 = 'Memcached'; 27017 = 'MongoDB' }
            $acik = @($bilinen.Keys | Where-Object { $v -contains $_ } | ForEach-Object { "$($bilinen[[object]$_]) ($_)" })
            if ($acik.Count) { Sonuc dikkat "Bütün ağ kartlarını dinliyor: $($acik -join ', '). Güvenlik duvarı engelliyor olabilir, yine de kontrol et." }
            else { Sonuc iyi 'Bilinen veritabanı ve uzaktan yönetim kapıları ağa açık değil.' }
        }
    }
    @{
        Kod = 'vekil'; Grup = 'Ağ'; Ad = 'Ara sunucu ayarı'
        Neden = 'Bazı zararlılar internet trafiğini kendi sunucusundan geçirmek için bu ayarı değiştirir.'
        Duzelt = 'Ayarlar > Ağ ve İnternet > Ara sunucu. Tanımadığın bir adres varsa kapat ve virüs taraması yap.'
        Oku = {
            $k = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Internet Settings'
            @{ Acik = (Deger $k 'ProxyEnable') -eq 1; Sunucu = [string](Deger $k 'ProxyServer'); Betik = [string](Deger $k 'AutoConfigURL') }
        }
        Karar = {
            param($v)
            if ($v.Acik -and $v.Sunucu) { Sonuc dikkat 'Trafik bir ara sunucudan geçiyor. Bunu sen ya da iş yerin ayarlamadıysa incele.' }
            elseif ($v.Betik) { Sonuc dikkat 'Otomatik ara sunucu betiği tanımlı. Bunu sen ya da iş yerin ayarlamadıysa incele.' }
            else { Sonuc iyi 'Ara sunucu yok.' }
        }
    }
    @{
        Kod = 'guncelleme'; Grup = 'Sistem'; Ad = 'Windows güncellemeleri'
        Neden = 'Yayımlanan her güncelleme, kapattığı açığı saldırganlara da duyurur.'
        Duzelt = 'Ayarlar > Windows Update > Güncelleştirmeleri denetle.'
        Oku = {
            $son = (New-Object -ComObject Microsoft.Update.AutoUpdate).Results.LastInstallationSuccessDate
            $k = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion'
            @{
                Gun      = if ($son) { [int]([DateTime]::UtcNow - $son).TotalDays } else { $null }
                Bekleyen = (Test-Path "$k\WindowsUpdate\Auto Update\RebootRequired") -or (Test-Path "$k\Component Based Servicing\RebootPending")
            }
        }
        Karar = {
            param($v)
            if ($v.Bekleyen) { Sonuc dikkat 'Yeniden başlatma bekleyen güncelleme var. Başlatana kadar koruma tamamlanmaz.' }
            elseif ($null -eq $v.Gun) { Sonuc bilinmiyor 'Son güncelleme tarihi okunamadı.' }
            elseif ($v.Gun -le 35) { Sonuc iyi $(if ($v.Gun -gt 0) { "Son güncelleme $($v.Gun) gün önce kuruldu." } else { 'Son güncelleme bugün kuruldu.' }) }
            elseif ($v.Gun -le 70) { Sonuc dikkat "Son güncelleme $($v.Gun) gün önce kuruldu." }
            else { Sonuc risk "Son güncelleme $($v.Gun) gün önce kuruldu." }
        }
    }
    @{
        Kod = 'surum'; Grup = 'Sistem'; Ad = 'Windows sürümü'
        Neden = 'Desteği biten sürümler güvenlik güncellemesi almaz.'
        Duzelt = 'Ayarlar > Windows Update bölümünden Windows 11''e geç. Donanım uymuyorsa genişletilmiş güvenlik güncellemelerine (ESU) bak.'
        Oku = { @{ Derleme = [Environment]::OSVersion.Version.Build; Sunucu = (Get-CimInstance Win32_OperatingSystem).ProductType -ne 1 } }
        Karar = {
            param($v)
            if ($v.Sunucu) { Sonuc bilinmiyor 'Sunucu sürümü. Destek bitiş tarihini Microsoft''un sayfasından kontrol et.' }
            elseif ($v.Derleme -ge 22000) { Sonuc iyi "Windows 11, derleme $($v.Derleme)." }
            else { Sonuc risk 'Windows 10 ya da daha eski. Windows 10''un ücretsiz desteği 14 Ekim 2025''te bitti.' }
        }
    }
    @{
        Kod = 'sifreleme'; Grup = 'Sistem'; Ad = 'Disk şifreleme'
        Neden = 'Şifresiz diskteki dosyalar, bilgisayar çalınırsa parola bilinmeden okunur.'
        Duzelt = 'Ayarlar > Gizlilik ve güvenlik > Cihaz şifrelemesi ya da BitLocker. Kurtarma anahtarını bilgisayarın dışında sakla.'
        Oku = { @{ Durum = [int](New-Object -ComObject Shell.Application).NameSpace($env:SystemDrive).Self.ExtendedProperty('System.Volume.BitLockerProtection') } }
        Karar = {
            param($v)
            switch ($v.Durum) {
                1 { Sonuc iyi 'Sistem diski şifreli.' }
                2 { Sonuc risk 'Sistem diski şifreli değil.' }
                3 { Sonuc dikkat 'Şifreleme sürüyor.' }
                4 { Sonuc risk 'Şifre çözülüyor.' }
                5 { Sonuc dikkat 'Şifreleme askıya alınmış.' }
                default { Sonuc bilinmiyor 'Şifreleme durumu okunamadı.' }
            }
        }
    }
    @{
        Kod = 'guvenlionyukleme'; Grup = 'Sistem'; Ad = 'Güvenli Önyükleme'
        Neden = 'Windows''tan önce çalışan zararlı yazılımları engeller.'
        Duzelt = 'Bilgisayarın UEFI (BIOS) ayarlarından açılır. Önce BitLocker kurtarma anahtarının elinde olduğundan emin ol.'
        Oku = { @{ Durum = Deger 'HKLM:\SYSTEM\CurrentControlSet\Control\SecureBoot\State' 'UEFISecureBootEnabled' } }
        Karar = { param($v) if ($v.Durum -eq 1) { Sonuc iyi 'Açık.' } else { Sonuc dikkat 'Kapalı ya da desteklenmiyor.' } }
    }
    @{
        Kod = 'lsa'; Grup = 'Sistem'; Ad = 'Parola belleği koruması (LSA)'
        Neden = 'Bellekteki parola bilgilerini çalan araçları engeller.'
        Duzelt = 'Windows Güvenliği > Cihaz güvenliği > Çekirdek yalıtımı ayrıntıları > Yerel Güvenlik Yetkilisi koruması.'
        Oku = { @{ Durum = Deger 'HKLM:\SYSTEM\CurrentControlSet\Control\Lsa' 'RunAsPPL' } }
        Karar = { param($v) if ($v.Durum -in 1, 2) { Sonuc iyi 'Açık.' } else { Sonuc dikkat 'Kapalı.' } }
    }
    @{
        Kod = 'uac'; Grup = 'Hesaplar'; Ad = 'Kullanıcı Hesabı Denetimi'
        Neden = 'Bir program yönetici izni istediğinde sana sorar.'
        Duzelt = 'Başlat''ta "Kullanıcı Hesabı Denetimi ayarlarını değiştir" yaz, kaydırıcıyı en az ikinci kademeye al.'
        Oku = {
            $k = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System'
            @{ Acik = Deger $k 'EnableLUA'; Sorma = Deger $k 'ConsentPromptBehaviorAdmin'; Karartma = Deger $k 'PromptOnSecureDesktop' }
        }
        Karar = {
            param($v)
            if ($v.Acik -eq 0) { Sonuc risk 'Tamamen kapalı.' }
            elseif ($v.Sorma -eq 0) { Sonuc risk 'Yöneticiye sormadan izin veriyor.' }
            elseif ($v.Karartma -eq 0) { Sonuc dikkat 'Soruyor ama ekranı karartmıyor. Başka bir program soruyu senin yerine onaylayabilir.' }
            else { Sonuc iyi 'Açık.' }
        }
    }
    @{
        Kod = 'hesap'; Grup = 'Hesaplar'; Ad = 'Yerel hesaplar'
        Neden = 'Konuk hesabı, hazır yönetici hesabı ve parolasız hesaplar ilk denenen girişlerdir.'
        Duzelt = 'PowerShell''de Get-LocalUser yazıp listeye bak. Kullanılmayan hesabı devre dışı bırak, parolasız olana parola koy.'
        Oku = { @(Get-LocalUser | Where-Object { $_.Enabled } | ForEach-Object { @{ No = [int]$_.SID.Value.Split('-')[-1]; ParolaSart = $_.PasswordRequired } }) }
        Karar = {
            param($v)
            $sorun = @()
            if (@($v | Where-Object { $_.No -eq 501 }).Count) { $sorun += 'konuk hesabı açık' }
            if (@($v | Where-Object { $_.No -eq 500 }).Count) { $sorun += 'hazır yönetici hesabı açık' }
            $bos = @($v | Where-Object { $_.No -ne 501 -and -not $_.ParolaSart }).Count
            if ($bos) { $sorun += "$bos hesapta parola zorunlu değil" }
            if ($sorun.Count) { Sonuc dikkat (($sorun -join ', ') + '.') } else { Sonuc iyi 'Sorunlu hesap yok.' }
        }
    }
    @{
        Kod = 'gunlukhesap'; Grup = 'Hesaplar'; Ad = 'Günlük kullanılan hesap'
        Neden = 'Yönetici olmayan bir hesapla çalışırsan, yanlışlıkla açılan bir zararlı bütün bilgisayarı ele geçiremez.'
        Duzelt = 'Ayarlar > Hesaplar > Diğer kullanıcılar. Yeni bir yönetici hesabı aç, kendi hesabını standart kullanıcı yap.'
        Oku = { @{ Yonetici = @([Security.Principal.WindowsIdentity]::GetCurrent().UserClaims | Where-Object { $_.Value -eq 'S-1-5-32-544' }).Count -gt 0 } }
        Karar = { param($v) if ($v.Yonetici) { Sonuc dikkat 'Günlük hesabın yönetici.' } else { Sonuc iyi 'Standart kullanıcı.' } }
    }
    @{
        Kod = 'baslangic'; Grup = 'Programlar'; Ad = 'Başlangıçta çalışan programlar'
        Neden = 'Zararlı yazılımlar her açılışta çalışmak için kendini buraya ekler.'
        Duzelt = 'Görev Yöneticisi > Başlangıç uygulamaları. Tanımadığını devre dışı bırak. İmzasız olmak tek başına zararlı demek değildir.'
        Oku = {
            @(Get-CimInstance Win32_StartupCommand | ForEach-Object {
                    $yol = ProgramYolu $_.Command
                    $imza = if (Test-Path -LiteralPath $yol -PathType Leaf) { "$((Get-AuthenticodeSignature -LiteralPath $yol).Status)" } else { 'DosyaYok' }
                    @{ Ad = $_.Name; Yol = $yol; Imza = $imza }
                })
        }
        Karar = {
            param($v)
            $gecici = @($v | Where-Object { $_.Yol -match '\\(Temp|Downloads|İndirilenler)\\' } | ForEach-Object { $_.Ad })
            $bozuk = @($v | Where-Object { $_.Imza -eq 'HashMismatch' } | ForEach-Object { $_.Ad })
            $imzasiz = @($v | Where-Object { $_.Imza -notin 'Valid', 'DosyaYok', 'HashMismatch' } | ForEach-Object { $_.Ad })
            if ($bozuk.Count) { Sonuc risk "İmzası dosyayla uyuşmuyor: $($bozuk -join ', ')." }
            elseif ($gecici.Count) { Sonuc risk "Geçici klasörden ya da İndirilenler'den çalışıyor: $($gecici -join ', ')." }
            elseif ($imzasiz.Count) { Sonuc dikkat "Geçerli imzası olmayan: $($imzasiz -join ', ')." }
            else {
                $yok = @($v | Where-Object { $_.Imza -eq 'DosyaYok' }).Count
                $ek = if ($yok) { " $yok kaydın dosyası bulunamadı, imzasına bakılamadı." }
                Sonuc iyi "$(@($v).Count) kayıt var, imzasız program görünmüyor.$ek"
            }
        }
    }
    @{
        Kod = 'smartscreen'; Grup = 'Programlar'; Ad = 'SmartScreen'
        Neden = 'İnternetten inen tanınmamış programları çalıştırmadan önce uyarır.'
        Duzelt = 'Windows Güvenliği > Uygulama ve tarayıcı denetimi > İtibar tabanlı koruma ayarları > Uygulama ve dosyaları denetle.'
        Oku = {
            @{
                Ilke = Deger 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\System' 'EnableSmartScreen'
                Ayar = [string](Deger 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer' 'SmartScreenEnabled')
            }
        }
        Karar = { param($v) if ($v.Ilke -eq 0 -or ($null -eq $v.Ilke -and $v.Ayar -eq 'Off')) { Sonuc risk 'Kapalı.' } else { Sonuc iyi 'Açık.' } }
    }
)

$Etiket = @{ iyi = 'İyi'; dikkat = 'Dikkat'; risk = 'Risk'; bilinmiyor = 'Okunamadı' }
$Sira = @{ risk = 0; dikkat = 1; bilinmiyor = 2; iyi = 3 }

function Denetle {
    $no = 0
    foreach ($k in $Kontroller) {
        $no++
        try { $s = & $k.Karar (& $k.Oku) }
        catch { $s = Sonuc bilinmiyor 'Bu bilgi okunamadı. Windows sürümün desteklemiyor ya da izin gerekiyor olabilir.' }
        [pscustomobject]@{
            No = $no; Kod = $k.Kod; Grup = $k.Grup; Ad = $k.Ad; Durum = $s.Durum
            Aciklama = Gizle $s.Aciklama; Neden = $k.Neden; Duzelt = $k.Duzelt
        }
    }
}

function RaporYap($Sonuclar) {
    # Program adları gibi değerler sistemden gelir, güvenilmez sayılır. Hepsi kaçışlanır.
    function K($m) { [Net.WebUtility]::HtmlEncode([string]$m) }
    $satirlar = foreach ($s in ($Sonuclar | Sort-Object { $Sira[$_.Durum] }, No)) {
        $duzelt = if ($s.Durum -in 'risk', 'dikkat') { "<p><b>Nasıl düzeltilir:</b> $(K $s.Duzelt)</p>" }
        "<section class=`"$($s.Durum)`"><h2>$(K $s.Ad) <span>$($Etiket[$s.Durum])</span></h2><p>$(K $s.Aciklama)</p><p class=`"n`">$(K $s.Neden)</p>$duzelt</section>"
    }
    $say = { param($d) @($Sonuclar | Where-Object { $_.Durum -eq $d }).Count }
    @"
<!doctype html>
<html lang="tr"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width">
<meta http-equiv="Content-Security-Policy" content="default-src 'none'; style-src 'unsafe-inline'">
<title>Windows güvenlik raporu</title>
<style>
:root{color-scheme:light dark;--z:#fff;--m:#1c2126;--s:#5b6670;--c:#d9dee3;--iyi:#1c7c4a;--dikkat:#8f5d00;--risk:#b3261e}
@media(prefers-color-scheme:dark){:root{--z:#16191c;--m:#e8ebee;--s:#a3adb6;--c:#343a40;--iyi:#6cc796;--dikkat:#e0ae4c;--risk:#f28b82}}
body{background:var(--z);color:var(--m);font:16px/1.55 "Segoe UI",system-ui,sans-serif;max-width:46rem;margin:2.5rem auto;padding:0 1.25rem}
h1{font-size:1.6rem;margin:0}h2{font-size:1.05rem;margin:0;display:flex;justify-content:space-between;gap:1rem}
section{border-top:1px solid var(--c);padding:1rem 0}p{margin:.35rem 0}.n,.u{color:var(--s)}span{white-space:nowrap}
.iyi span{color:var(--iyi)}.dikkat span{color:var(--dikkat)}.risk span{color:var(--risk)}.bilinmiyor span{color:var(--s)}
</style></head><body>
<h1>Windows güvenlik raporu</h1>
<p>$(& $say 'risk') risk, $(& $say 'dikkat') dikkat, $(& $say 'iyi') iyi, $(& $say 'bilinmiyor') okunamadı</p>
<p class="u">$(Get-Date -Format 'dd.MM.yyyy HH:mm'). Bu rapor bilgisayarının zayıf yerlerini gösterir, herkese açık bir yerde paylaşma.</p>
$($satirlar -join "`n")
</body></html>
"@
}

function Yaz([string]$Yol, [string]$Metin) {
    $tam = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($Yol)
    [IO.File]::WriteAllText($tam, $Metin, (New-Object Text.UTF8Encoding $true))
    $tam
}

if ($MyInvocation.InvocationName -eq '.') { return }  # test dosyası yalnız işlevleri alır

Write-Host 'Ayarlar okunuyor, hiçbir şey değiştirilmiyor...'
$sonuclar = @(Denetle)
$renk = @{ iyi = 'Green'; dikkat = 'Yellow'; risk = 'Red'; bilinmiyor = 'Gray' }
foreach ($s in ($sonuclar | Sort-Object { $Sira[$_.Durum] }, No)) {
    Write-Host ('  {0,-10}' -f $Etiket[$s.Durum]) -ForegroundColor $renk[$s.Durum] -NoNewline
    Write-Host "$($s.Ad): $($s.Aciklama)"
}
if (-not $Rapor) { $Rapor = Join-Path $PSScriptRoot 'WinKontrol-rapor.html' }
$yazilan = Yaz $Rapor (RaporYap $sonuclar)
Write-Host "`nAyrıntılı rapor: $yazilan"
if ($Json) { $null = Yaz $Json ($sonuclar | Select-Object Kod, Grup, Ad, Durum, Aciklama | ConvertTo-Json) }
if ($Ac) { Invoke-Item -LiteralPath $yazilan }
