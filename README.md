# Su ve Kanalizasyon Yönetimi Sistemi (SQL Server / T-SQL)

Su tüketimi, bireysel/kurumsal abone yönetimi, atık su tarifeli faturalandırma, tahsilat takibi, şebeke/kanalizasyon arıza operasyonları, periyodik altyapı bakımı, tarife denetim kaydı (audit log) ve rol bazlı yetkilendirme süreçlerini tek bir ilişkisel veritabanı yapısında yöneten **Microsoft SQL Server (T-SQL)** projesidir.

## Temel Özellikler

- **Bireysel & Kurumsal Abone Yönetimi:** TCKN ve Vergi Numarası ayrımı, filtrelenmiş tekil (`UNIQUE`) indeksler ve tarife bazlı su / atık su oranları.
- **Sayaç & Çok Dönemli Faturalandırma:** Dönem bazlı mükerrer fatura koruması (`UQ_Faturalar_SayacDonem`), `PERSISTED` tüketim ve su tutarı hesaplanan sütunları, geçmişe dönük tarife koruması (`BirimFiyat` snapshot) ve gecikme zamlı tahsilat kaydı (`Odemeler`).
- **Tarife Audit Loglama:** `AboneTurleri` üzerinde yapılan her fiyat veya atık su oranı değişikliği `trg_AboneTurleri_TarifeLog` tarafından `TarifeGecmisi` tablosuna otomatik kaydedilir.
- **Arıza & SLA Takibi:** Normalize edilmiş arıza türleri (`İçme Suyu`, `Kanalizasyon`, `Sayaç`, `Yağmur Suyu`), hedef çözüm süreleri (SLA), bölge bazlı otomatik ekip ataması ve malzeme/maliyet detaylı müdahale kayıtları (`ArizaMudahaleleri`).
- **Periyodik Altyapı Bakımı:** İçme suyu, kanalizasyon, yağmur suyu hatları ve terfi merkezleri için planlanan bakım takvimi (`BakimPlanlari`).
- **Fonksiyon, View, Prosedür, Trigger ve Rol Güvenliği:** Scalar & Table-Valued fonksiyonlar, raporlama görünümleri, transaction güvenli prosedürler, set-based trigger'lar ve en az yetki prensibine (`GRANT`/`DENY`) göre tanımlanmış 4 veritabanı rolü.

---

## Veritabanı Şeması (ER Diyagramı)

```mermaid
erDiagram
    AboneTurleri ||--o{ Aboneler : "tarife belirler"
    AboneTurleri ||--o{ TarifeGecmisi : "degisiklik loglar"
    Aboneler ||--o{ Sayaclar : "sahiptir"
    Sayaclar ||--o{ Faturalar : "uretir"
    Faturalar ||--o{ Odemeler : "tahsil edilir"
    Aboneler ||--o{ Arizalar : "bildirebilir"
    ArizaTurleri ||--o{ Arizalar : "siniflandirir"
    Ekipler ||--o{ Arizalar : "atanir"
    Arizalar ||--o{ ArizaMudahaleleri : "mudahale gorur"
    Ekipler ||--o{ ArizaMudahaleleri : "uygular"
    Ekipler ||--o{ BakimPlanlari : "yurutur"
```

---

## Normalizasyon Tasarımı (1NF → 2NF → 3NF)

- **1NF (Birinci Normal Form):** Tüm sütunlar atomik değerler taşır (ad, soyad, ilçe, mahalle, adres ayrı tutulur; tekrar eden grup yoktur). Her tablonun tekil bir `IDENTITY` birincil anahtarı (`PRIMARY KEY`) vardır.
- **2NF (İkinci Normal Form):** Tek sütunlu surrogate primary key kullanımı sayesinde kısmi bağımlılık (partial dependency) oluşmaz; bir aboneye bağlı birden fazla sayaç, bir sayaca bağlı çoklu dönem faturaları ve bir arızaya bağlı birden fazla müdahale kaydı ayrı tablolara ayrılmıştır.
- **3NF (Üçüncü Normal Form):** Geçişli bağımlılıklar (transitive dependency) kaldırılmıştır:
  - Abone tarife fiyatları `Aboneler` tablosunda tekrar edilmek yerine `AboneTurleri` tablosuna taşınmıştır.
  - Arıza kategori ve SLA hedef süreleri `Arizalar` tablosunda tekrar edilmek yerine `ArizaTurleri` tablosuna ayrılmıştır.
  - Tahsilat kanalı, makbuz numarası ve gecikme zammı `Faturalar`'dan ayrılıp `Odemeler` tablosunda modellenmiştir.
  - *Bilinçli tarihsel snapshot:* `Faturalar.BirimFiyat` sütunu, tarife zammı yapıldığında geçmiş dönem faturalarının tutarlılığını korumak amacıyla fatura kesim anındaki tarifenin anlık kopyasını saklar.

---

## Proje Dosya Yapısı

| Sıra | Dosya | Açıklama |
| --- | --- | --- |
| 1 | `sql/01_tablolar.sql` | Veritabanı, 11 ilişkisel tablo, `CHECK` kısıtlamaları ve 18 performans indeksi |
| 2 | `sql/02_veriler.sql` | Kayseri'nin 6 ilçesini kapsayan 4 dönemlik gerçekçi veri seti (16 abone, 17 sayaç, 61 fatura, 44 tahsilat, 12 arıza, 8 bakım planı) |
| 3 | `sql/03_functions.sql` | 2 Scalar Function + 2 Inline Table-Valued Function |
| 4 | `sql/04_views.sql` | Fatura, gecikmiş alacak, ilçe tüketim/tahsilat, SLA arıza ve ekip performans view'ları |
| 5 | `sql/05_stored_procedures.sql` | `sp_FaturaOlustur`, `sp_FaturaOdemeAl`, `sp_ArizaKaydiAc`, `sp_ArizaCoz` |
| 6 | `sql/06_triggers.sql` | Sayaç güncelleme, fatura kapatma, iptal koruma ve `TarifeGecmisi` audit trigger'ları |
| 7 | `sql/07_yetkilendirme.sql` | 4 veritabanı rolü (`GRANT`/`DENY`) ve `BACKUP DATABASE` şablonu |
| 8 | `sql/08_ornek_sorgular.sql` | View, Function, Window Function, Audit Log ve prosedür kullanım örnekleri |

---

## Kurulum ve Çalıştırma

### Gereksinimler
- Microsoft SQL Server 2016 SP1 veya üzeri (`CREATE OR ALTER` desteği için)
- SQL Server Management Studio (SSMS), Azure Data Studio veya `sqlcmd`

### SSMS / Azure Data Studio ile
`sql/` klasöründeki dosyaları numarasına göre sırayla çalıştırın (`01_tablolar.sql` → `08_ornek_sorgular.sql`).

### `sqlcmd` ile (Komut Satırı)

*(Varsayılan örnek için `-S localhost`, SQL Server Express için `-S ".\SQLEXPRESS"` kullanın. `-f 65001` UTF-8 Türkçe karakterler, `-C` ise ODBC Driver 18 sertifika doğrulaması içindir.)*

```powershell
sqlcmd -S ".\SQLEXPRESS" -E -C -b -f 65001 -i sql/01_tablolar.sql
sqlcmd -S ".\SQLEXPRESS" -E -C -b -f 65001 -i sql/02_veriler.sql
sqlcmd -S ".\SQLEXPRESS" -E -C -b -f 65001 -i sql/03_functions.sql
sqlcmd -S ".\SQLEXPRESS" -E -C -b -f 65001 -i sql/04_views.sql
sqlcmd -S ".\SQLEXPRESS" -E -C -b -f 65001 -i sql/05_stored_procedures.sql
sqlcmd -S ".\SQLEXPRESS" -E -C -b -f 65001 -i sql/06_triggers.sql
sqlcmd -S ".\SQLEXPRESS" -E -C -b -f 65001 -i sql/07_yetkilendirme.sql
sqlcmd -S ".\SQLEXPRESS" -E -C -b -f 65001 -i sql/08_ornek_sorgular.sql
```

---

## Veritabanı Nesneleri Özeti

### Fonksiyonlar (`sql/03_functions.sql`)
- `dbo.fn_GecikmeZammiHesapla` *(Scalar)*: Son ödeme tarihi geçen faturalar için günlük orandan gecikme zammı hesaplar
- `dbo.fn_AboneToplamBorc` *(Scalar)*: Abonenin ödenmemiş fatura anaparası + işlemiş gecikme zammı toplamını döner
- `dbo.fn_AboneFaturaGecmisi` *(Inline TVF)*: Belirtilen abonenin tüm dönem fatura ve tahsilat hareketlerini döner
- `dbo.fn_DonemTahsilatOzeti` *(Inline TVF)*: Belirtilen dönemin ilçe bazlı tüketim, tahakkuk ve tahsilat oranını döner

### View'lar (`sql/04_views.sql`)
- `vw_AboneFaturaOzeti`: Bireysel/kurumsal abone adı, sayaç, tüketim, su ve atık su kalemleri
- `vw_OdenmemisGecikmisFaturalar`: Vadesi geçmiş/bekleyen faturalar, gecikme günü, gecikme zammı ve toplam ödenecek tutar
- `vw_IlceBazliTuketimVeTahsilat`: İlçe ve dönem bazlı tüketim, tahakkuk ve tahsilat yüzdesi
- `vw_AktifArizalar`: Açık/incelenen arızalar ve hedef çözüm süresine göre SLA durumu
- `vw_EkipPerformansOzeti`: Ekip bazlı arıza sayısı, ortalama çözüm süresi, maliyet ve bakım yükü

### Stored Procedure'ler (`sql/05_stored_procedures.sql`)
- `sp_FaturaOlustur`: Sayacın son endeksini okuyarak su + atık su tutarlı fatura keser
- `sp_FaturaOdemeAl`: `fn_GecikmeZammiHesapla` ile gecikme zammını hesaplayıp tahsilatı kaydeder ve faturayı kapatır
- `sp_ArizaKaydiAc`: Arıza türüne göre öncelik belirler ve ilgili ilçedeki en müsait ekibi otomatik atar
- `sp_ArizaCoz`: Müdahale/malzeme/maliyet kaydı oluşturarak arızayı çözüm tarihiyle kapatır

### Trigger'lar (`sql/06_triggers.sql`)
- `trg_Faturalar_SayacGuncelle`: Yeni fatura eklendiğinde sayacın `SonOkumaTarihi` ve `SonEndeks` değerini günceller
- `trg_Odemeler_FaturaKapat`: Toplam tahsilat fatura tutarına ulaştığında faturayı otomatik `Ödendi` yapar
- `trg_Arizalar_IptalKoruma`: `İptal` durumundaki arıza kayıtlarının sonradan değiştirilmesini engeller
- `trg_AboneTurleri_TarifeLog`: Tarife birim fiyatı veya atık su oranı değiştiğinde `TarifeGecmisi` tablosuna otomatik log kaydı atar

### Veritabanı Rolleri (`sql/07_yetkilendirme.sql`)
- `rl_VeznePersoneli`: Fatura/bakiye sorgulama ve `sp_FaturaOdemeAl` yetkisi; silme ve tarife değişikliği yasaklı (`DENY`)
- `rl_SahaEkibi`: Arıza, müdahale ve bakım planı yetkisi; fatura ve ödeme tablolarına erişim yasaklı (`DENY`)
- `rl_RaporlamaUzmani`: Tüm view, rapor fonksiyonları ve `TarifeGecmisi` üzerinde salt okunur (`SELECT`) yetkisi
- `rl_SistemYoneticisi`: Genel yönetim yetkisi (`TarifeGecmisi` audit kayıtlarının değiştirilmesi/silinmesi hariç)
