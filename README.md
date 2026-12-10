# Su ve Kanalizasyon Yönetimi Sistemi (SQL Server / T-SQL)

Su tüketimi, bireysel/kurumsal abone yönetimi, atık su tarifeli faturalandırma, tahsilat takibi, şebeke/kanalizasyon arıza operasyonları ve periyodik altyapı bakım süreçlerini tek bir ilişkisel veritabanı yapısında yöneten **Microsoft SQL Server (T-SQL)** projesidir.

## Temel Özellikler

- **Bireysel & Kurumsal Abone Yönetimi:** TCKN ve Vergi Numarası ayrımı, filtrelenmiş tekil (`UNIQUE`) indeksler ve tarife bazlı su / atık su oranları.
- **Sayaç & Faturalandırma:** Dönem bazlı mükerrer fatura koruması, `PERSISTED` tüketim ve su tutarı hesaplanan sütunları, geçmişe dönük tarife koruması (`BirimFiyat` snapshot) ve gecikme zamlı tahsilat kaydı (`Odemeler`).
- **Arıza & SLA Takibi:** Normalize edilmiş arıza türleri (`İçme Suyu`, `Kanalizasyon`, `Sayaç`, `Yağmur Suyu`), hedef çözüm süreleri (SLA), otomatik ekip ataması ve malzeme/maliyet detaylı müdahale kayıtları (`ArizaMudahaleleri`).
- **Periyodik Altyapı Bakımı:** İçme suyu, kanalizasyon, yağmur suyu hatları ve terfi merkezleri için planlanan bakım takvimi (`BakimPlanlari`).
- **Otomasyon & Raporlama:** Hazır raporlama görünümleri (`VIEW`), transaction güvenli iş mantığı prosedürleri (`STORED PROCEDURE`) ve otomatik güncelleme tetikleyicileri (`TRIGGER`).

---

## Veritabanı Şeması (ER Diyagramı)

```mermaid
erDiagram
    AboneTurleri ||--o{ Aboneler : "tarife belirler"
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

## Proje Dosya Yapısı

| Sıra | Dosya | Açıklama |
| --- | --- | --- |
| 1 | `sql/01_tablolar.sql` | Veritabanı, 10 ilişkisel tablo, `CHECK` kısıtlamaları ve performans indeksleri |
| 2 | `sql/02_veriler.sql` | Kayseri ilçeleri baz alınarak hazırlanmış tutarlı örnek kayıtlar |
| 3 | `sql/03_views.sql` | Fatura, gecikmiş alacak, ilçe tüketim/tahsilat, SLA arıza ve ekip performans view'ları |
| 4 | `sql/04_stored_procedures.sql` | `sp_FaturaOlustur`, `sp_FaturaOdemeAl`, `sp_ArizaKaydiAc`, `sp_ArizaCoz` |
| 5 | `sql/05_triggers.sql` | Sayaç son okuma güncelleme, ödeme ile fatura kapatma ve iptal koruma trigger'ları |
| 6 | `sql/06_ornek_sorgular.sql` | Raporlama, pencere fonksiyonlu analiz sorguları ve prosedür kullanım örnekleri |

---

## Kurulum ve Çalıştırma

### Gereksinimler
- Microsoft SQL Server 2016 SP1 veya üzeri (`CREATE OR ALTER` desteği için)
- SQL Server Management Studio (SSMS), Azure Data Studio veya `sqlcmd`

### SSMS / Azure Data Studio ile
`sql/` klasöründeki dosyaları numarasına göre sırayla çalıştırın:
1. `sql/01_tablolar.sql`
2. `sql/02_veriler.sql`
3. `sql/03_views.sql`
4. `sql/04_stored_procedures.sql`
5. `sql/05_triggers.sql`
6. `sql/06_ornek_sorgular.sql` (raporları ve örnek analizleri incelemek için)

### `sqlcmd` ile (Komut Satırı)

*(Varsayılan örnek için `-S localhost`, SQL Server Express için `-S ".\SQLEXPRESS"` kullanın. `-f 65001` UTF-8 Türkçe karakterler, `-C` ise ODBC Driver 18 sertifika doğrulaması içindir.)*

```powershell
sqlcmd -S ".\SQLEXPRESS" -E -C -b -f 65001 -i sql/01_tablolar.sql
sqlcmd -S ".\SQLEXPRESS" -E -C -b -f 65001 -i sql/02_veriler.sql
sqlcmd -S ".\SQLEXPRESS" -E -C -b -f 65001 -i sql/03_views.sql
sqlcmd -S ".\SQLEXPRESS" -E -C -b -f 65001 -i sql/04_stored_procedures.sql
sqlcmd -S ".\SQLEXPRESS" -E -C -b -f 65001 -i sql/05_triggers.sql
sqlcmd -S ".\SQLEXPRESS" -E -C -b -f 65001 -i sql/06_ornek_sorgular.sql
```

---

## Veritabanı Nesneleri Özeti

### View'lar (`sql/03_views.sql`)
- `vw_AboneFaturaOzeti`: Bireysel/kurumsal abone adı, sayaç, tüketim, su ve atık su kalemleri
- `vw_OdenmemisGecikmisFaturalar`: Vadesi geçmiş faturalar ve gecikme gün sayıları
- `vw_IlceBazliTuketimVeTahsilat`: İlçe ve dönem bazlı tüketim, tahakkuk ve tahsilat yüzdesi
- `vw_AktifArizalar`: Açık/incelenen arızalar ve hedef çözüm süresine göre SLA durumu
- `vw_EkipPerformansOzeti`: Ekip bazlı arıza sayısı, ortalama çözüm süresi, maliyet ve bakım yükü

### Stored Procedure'ler (`sql/04_stored_procedures.sql`)
- `sp_FaturaOlustur`: Sayacın son endeksini okuyarak su + atık su tutarlı fatura keser
- `sp_FaturaOdemeAl`: Vade aşımı varsa gecikme zammı hesaplayıp tahsilatı kaydeder ve faturayı kapatır
- `sp_ArizaKaydiAc`: Arıza türüne göre öncelik belirler ve ilgili ilçedeki en müsait ekibi otomatik atar
- `sp_ArizaCoz`: Müdahale/malzeme/maliyet kaydı oluşturarak arızayı çözüm tarihiyle kapatır

### Trigger'lar (`sql/05_triggers.sql`)
- `trg_Faturalar_SayacGuncelle`: Yeni fatura eklendiğinde sayacın `SonOkumaTarihi` ve `SonEndeks` değerini günceller
- `trg_Odemeler_FaturaKapat`: Toplam tahsilat fatura tutarına ulaştığında faturayı otomatik `Ödendi` yapar
- `trg_Arizalar_IptalKoruma`: `İptal` durumundaki arıza kayıtlarının sonradan değiştirilmesini engeller
