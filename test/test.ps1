#Requires -Version 5.1
# Kararları uydurma değerlerle, betiğin kendisini de bu bilgisayarda sınar.
Set-StrictMode -Version 2
$ErrorActionPreference = 'Stop'
$betik = Join-Path (Split-Path $PSScriptRoot) 'WinKontrol.ps1'
. $betik
$script:hata = 0; $script:sayi = 0

function Esit($Ad, $Beklenen, $Gelen) {
    $script:sayi++
    if ("$Beklenen" -cne "$Gelen") { $script:hata++; Write-Host "KALDI  $Ad`n       beklenen: $Beklenen`n       gelen:    $Gelen" }
}

function Karar($Kod, $Deger) {
    $k = @($Kontroller | Where-Object { $_.Kod -eq $Kod })[0]
    (& $k.Karar $Deger).Durum
}

$ornekler = @(
    @('virus', 'iyi', @{ Acik = $true; Diger = @() }), @('virus', 'dikkat', @{ Acik = $false; Diger = @('X') }), @('virus', 'risk', @{ Acik = $false; Diger = @() }),
    @('imza', 'iyi', @{ Acik = $true; Gun = 0 }), @('imza', 'dikkat', @{ Acik = $true; Gun = 5 }), @('imza', 'risk', @{ Acik = $true; Gun = 65535 }), @('imza', 'bilinmiyor', @{ Acik = $false; Gun = 0 }),
    @('kurcalama', 'iyi', @{ Defender = $true; Acik = $true }), @('kurcalama', 'risk', @{ Defender = $true; Acik = $false }), @('kurcalama', 'bilinmiyor', @{ Defender = $false; Acik = $false }),
    @('istenmeyen', 'iyi', @{ Mod = 1 }), @('istenmeyen', 'dikkat', @{ Mod = 2 }), @('istenmeyen', 'dikkat', @{ Mod = 0 }),
    @('uzakmasaustu', 'iyi', @{ Kapali = $true; Kimlik = $false }), @('uzakmasaustu', 'dikkat', @{ Kapali = $false; Kimlik = $true }), @('uzakmasaustu', 'risk', @{ Kapali = $false; Kimlik = $false }),
    @('smb1', 'risk', @{ Durum = 1 }), @('smb1', 'iyi', @{ Durum = 2 }), @('smb1', 'iyi', @{ Durum = 0 }),
    @('paylasim', 'iyi', @{ Sayi = 0 }), @('paylasim', 'dikkat', @{ Sayi = 2 }),
    @('servis', 'iyi', @(135, 445, 49664)), @('servis', 'dikkat', @(445, 6379)), @('servis', 'iyi', @()),
    @('vekil', 'iyi', @{ Acik = $false; Sunucu = 'eski:8080'; Betik = '' }), @('vekil', 'dikkat', @{ Acik = $true; Sunucu = 'a:1'; Betik = '' }), @('vekil', 'dikkat', @{ Acik = $false; Sunucu = ''; Betik = 'http://a' }),
    @('guncelleme', 'iyi', @{ Gun = 3; Bekleyen = $false }), @('guncelleme', 'dikkat', @{ Gun = 3; Bekleyen = $true }), @('guncelleme', 'dikkat', @{ Gun = 50; Bekleyen = $false }), @('guncelleme', 'risk', @{ Gun = 200; Bekleyen = $false }), @('guncelleme', 'bilinmiyor', @{ Gun = $null; Bekleyen = $false }),
    @('surum', 'iyi', @{ Derleme = 26300; Sunucu = $false }), @('surum', 'risk', @{ Derleme = 19045; Sunucu = $false }), @('surum', 'bilinmiyor', @{ Derleme = 20348; Sunucu = $true }),
    @('sifreleme', 'iyi', @{ Durum = 1 }), @('sifreleme', 'risk', @{ Durum = 2 }), @('sifreleme', 'dikkat', @{ Durum = 5 }), @('sifreleme', 'bilinmiyor', @{ Durum = 0 }),
    @('guvenlionyukleme', 'iyi', @{ Durum = 1 }), @('guvenlionyukleme', 'dikkat', @{ Durum = $null }),
    @('lsa', 'iyi', @{ Durum = 2 }), @('lsa', 'dikkat', @{ Durum = $null }),
    @('uac', 'iyi', @{ Acik = 1; Sorma = 5; Karartma = 1 }), @('uac', 'risk', @{ Acik = 0; Sorma = 5; Karartma = 1 }), @('uac', 'risk', @{ Acik = 1; Sorma = 0; Karartma = 1 }), @('uac', 'dikkat', @{ Acik = 1; Sorma = 5; Karartma = 0 }),
    @('hesap', 'iyi', @(@{ No = 1001; ParolaSart = $true })), @('hesap', 'dikkat', @(@{ No = 501; ParolaSart = $false })), @('hesap', 'dikkat', @(@{ No = 1002; ParolaSart = $false })),
    @('gunlukhesap', 'iyi', @{ Yonetici = $false }), @('gunlukhesap', 'dikkat', @{ Yonetici = $true }),
    @('baslangic', 'iyi', @(@{ Ad = 'A'; Yol = 'C:\a.exe'; Imza = 'Valid' })), @('baslangic', 'dikkat', @(@{ Ad = 'A'; Yol = 'C:\a.exe'; Imza = 'NotSigned' })),
    @('baslangic', 'risk', @(@{ Ad = 'A'; Yol = 'C:\Users\x\AppData\Local\Temp\a.exe'; Imza = 'Valid' })), @('baslangic', 'risk', @(@{ Ad = 'A'; Yol = 'C:\a.exe'; Imza = 'HashMismatch' })),
    @('smartscreen', 'iyi', @{ Ilke = $null; Ayar = '' }), @('smartscreen', 'risk', @{ Ilke = $null; Ayar = 'Off' }), @('smartscreen', 'risk', @{ Ilke = 0; Ayar = 'Warn' })
)
foreach ($o in $ornekler) { Esit "$($o[0]) -> $($o[1])" $o[1] (Karar $o[0] $o[2]) }

$acik = @{ Ad = 'Domain'; Acik = $true; Gelen = 'Block' }, @{ Ad = 'Private'; Acik = $true; Gelen = 'NotConfigured' }
Esit 'duvar açık' iyi (Karar duvar ($acik + @{ Ad = 'Public'; Acik = $true; Gelen = 'Block' }))
Esit 'duvar kapalı' risk (Karar duvar ($acik + @{ Ad = 'Public'; Acik = $false; Gelen = 'Block' }))
Esit 'duvar serbest' risk (Karar duvar ($acik + @{ Ad = 'Public'; Acik = $true; Gelen = 'Allow' }))

$denenen = @($ornekler | ForEach-Object { $_[0] }) + 'duvar' | Sort-Object -Unique
Esit 'her kontrolün örneği var' ((@($Kontroller | ForEach-Object { $_.Kod }) | Sort-Object) -join ' ') ($denenen -join ' ')
foreach ($k in $Kontroller) { foreach ($alan in 'Grup', 'Ad', 'Neden', 'Duzelt', 'Oku', 'Karar') { Esit "$($k.Kod) $alan dolu" $true ([bool]$k[$alan]) } }

Esit 'tırnaklı yol' 'C:\Program Files\A\a.exe' (ProgramYolu '"C:\Program Files\A\a.exe" /x')
Esit 'tırnaksız yol' 'C:\Program Files\A\a.exe' (ProgramYolu 'C:\Program Files\A\a.exe --y')
Esit 'ortam değişkeni' "$env:windir\system32\a.exe" (ProgramYolu '%windir%\system32\a.exe')
Esit 'kullanıcı klasörü gizleniyor' '%USERPROFILE%\a.exe' (Gizle "$env:USERPROFILE\a.exe")

# Sistemden gelen bir ad raporda kod olarak çalışmamalı.
$html = RaporYap @([pscustomobject]@{ No = 1; Kod = 'x'; Grup = 'g'; Ad = '<script>1</script>'; Durum = 'risk'; Aciklama = '<img src=x onerror=1>'; Neden = '"&'; Duzelt = '<b>' })
Esit 'raporda etiket yok' $false ($html -match '<script|<img|<b>&lt;b&gt;.*<b>')
Esit 'ad kaçışlandı' $true ($html.Contains('&lt;script&gt;'))

# Salt okunur sözü: betikte yalnız bu komutlar kullanılabilir. Yeni bir komut bu listeye bilerek eklenir.
$izinli = 'Get-*', 'Set-StrictMode', 'New-Object', 'Where-Object', 'ForEach-Object', 'Select-Object', 'Sort-Object', 'ConvertTo-Json',
'Test-Path', 'Join-Path', 'Write-Host', 'Invoke-Item', 'Sonuc', 'Deger', 'Gizle', 'ProgramYolu', 'Denetle', 'RaporYap', 'Yaz', 'K'
$agac = [Management.Automation.Language.Parser]::ParseFile($betik, [ref]$null, [ref]$null)
$komutlar = $agac.FindAll({ $args[0] -is [Management.Automation.Language.CommandAst] }, $true) | ForEach-Object { $_.GetCommandName() } | Where-Object { $_ } | Sort-Object -Unique
$yabanci = @($komutlar | Where-Object { $ad = $_; -not @($izinli | Where-Object { $ad -like $_ }).Count })
Esit 'yalnız izinli komutlar' '' ($yabanci -join ' ')
# Adı çalışırken belli olan çağrılar yalnız kontrollerin kendi blokları olabilir.
$dolayli = @($agac.FindAll({ $args[0] -is [Management.Automation.Language.CommandAst] -and -not $args[0].GetCommandName() }, $true) |
        ForEach-Object { $_.CommandElements[0].Extent.Text } | Sort-Object -Unique)
Esit 'dolaylı çağrılar' '$k.Karar $k.Oku $say' ($dolayli -join ' ')
$metin = [IO.File]::ReadAllText($betik)
Esit 'tek dosya yazma yeri' 1 ([regex]::Matches($metin, '\[IO\.File\]::').Count)
Esit 'ağ sınıfı yok' $false ($metin -match 'WebClient|HttpClient|WebRequest|Sockets|Invoke-RestMethod')
Esit 'kayıt defterine yazma yok' $false ($metin -match 'SetValue|CreateSubKey|DeleteValue|DeleteSubKey')

# Gerçek çalıştırma
$klasor = Join-Path ([IO.Path]::GetTempPath()) ([Guid]::NewGuid())
$null = New-Item -ItemType Directory $klasor
try {
    & powershell.exe -NoProfile -ExecutionPolicy Bypass -File $betik -Rapor "$klasor\r.html" -Json "$klasor\r.json" | Out-Null
    Esit 'çıkış kodu' 0 $LASTEXITCODE
    $json = [IO.File]::ReadAllText("$klasor\r.json")
    $r = $json | ConvertFrom-Json
    Esit 'her kontrol raporda' $Kontroller.Count @($r).Count
    $rapor = [IO.File]::ReadAllText("$klasor\r.html")
    foreach ($gizli in $env:USERNAME, $env:COMPUTERNAME) { Esit 'raporda kişisel ad yok' $false (($rapor + $json) -match "\b$([regex]::Escape($gizli))\b") }
    $okunamayan = @($r | Where-Object { $_.Durum -eq 'bilinmiyor' } | ForEach-Object { $_.Kod })
    if ($okunamayan.Count) { Write-Host "Bilgi: bu bilgisayarda okunamayanlar: $($okunamayan -join ', ')" }
}
finally { Remove-Item -Recurse -Force -LiteralPath $klasor }

Write-Host "$sayi denetim, $hata hata"
exit [int]($hata -gt 0)
