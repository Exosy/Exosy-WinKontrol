# WinKontrol

Windows'un güvenlik ayarlarını okuyup Türkçe bir rapor hazırlayan betik. Her maddede ne bulduğunu, neden önemli olduğunu ve nereden düzelteceğini yazar.

Hiçbir ayarı değiştirmez, yönetici izni istemez, internete bağlanmaz. Tek dosyadır; çalıştırmadan önce okuyabilirsin.

![Örnek rapor](belgeler/ornek-rapor.png)

## Kullan

Windows 10 ya da 11 yeterli, kurulum yok. [WinKontrol.ps1](WinKontrol.ps1) dosyasını indir, bulunduğu klasörde PowerShell aç:

```powershell
powershell -ExecutionPolicy Bypass -File .\WinKontrol.ps1 -Ac
```

`-ExecutionPolicy Bypass` yalnız bu çalıştırma için geçerlidir, bilgisayarın ayarını değiştirmez. `-Ac` raporu tarayıcıda açar.

| Seçenek | |
|---|---|
| `-Rapor yol.html` | raporun yazılacağı yer |
| `-Json yol.json` | sonuçları ayrıca JSON olarak yazar |

## Neye bakar

- **Koruma:** virüs koruması, tanımların güncelliği, kurcalama koruması, istenmeyen uygulama engeli
- **Ağ:** güvenlik duvarı, Uzak Masaüstü, SMBv1, paylaşılan klasörler, ağa açık veritabanları, ara sunucu ayarı
- **Sistem:** güncellemeler, Windows sürümü, disk şifreleme, Güvenli Önyükleme, LSA koruması
- **Hesaplar:** Kullanıcı Hesabı Denetimi, yerel hesaplar, günlük hesabın yönetici olup olmadığı
- **Programlar:** başlangıçta çalışanların dijital imzası, SmartScreen

## Bilmen gerekenler

- Bu bir virüs taraması değildir. Bütün maddelerin "İyi" çıkması bilgisayarın temiz olduğunu göstermez.
- "Dikkat" her zaman hata demek değildir. Örneğin paylaşılan klasörü bilerek açmış olabilirsin.
- Rapora bilgisayar adı, kullanıcı adı ve IP adresi yazılmaz. Yine de bilgisayarının zayıf yerlerini gösterir, herkese açık yerde paylaşma.
- İş bilgisayarında ayarları değiştirmeden önce bilgi işlem birimine sor.

## Hiçbir şeyi değiştirmediğini nasıl bileceksin

`test\test.ps1` betiğin kodunu ayrıştırır ve izin listesinde olmayan bir komut bulursa başarısız olur. Kayıt defterine yazan ya da ağa bağlanan sınıflar da aranır.

```powershell
powershell -ExecutionPolicy Bypass -File .\test\test.ps1
```

Lisans: MIT
