USE SuKanalizasyonDB;
GO

SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

-- 1. Abone bazli fatura ve tuketim ozeti
CREATE OR ALTER VIEW vw_AboneFaturaOzeti
AS
SELECT
    f.FaturaID,
    f.Donem,
    a.AboneID,
    a.AboneTipi,
    CASE
        WHEN a.AboneTipi = N'Kurumsal' THEN a.Unvan
        ELSE CONCAT(a.Ad, N' ', a.Soyad)
    END AS AboneAdi,
    at.TurAdi AS AboneTuru,
    a.Ilce,
    a.Mahalle,
    s.SeriNo AS SayacSeriNo,
    f.IlkEndeks,
    f.SonEndeks,
    f.TuketimM3,
    f.BirimFiyat,
    f.SuTutari,
    f.AtikSuTutari,
    f.ToplamTutar,
    f.FaturaTarihi,
    f.SonOdemeTarihi,
    f.OdendiMi,
    f.OdemeTarihi
FROM Faturalar f
INNER JOIN Sayaclar s ON f.SayacID = s.SayacID
INNER JOIN Aboneler a ON s.AboneID = a.AboneID
INNER JOIN AboneTurleri at ON a.TurID = at.TurID;
GO

-- 2. Odenmemis ve gecikmis faturalar (guncel gecikme zammi dahil)
CREATE OR ALTER VIEW vw_OdenmemisGecikmisFaturalar
AS
SELECT
    f.FaturaID,
    f.Donem,
    a.AboneID,
    CASE
        WHEN a.AboneTipi = N'Kurumsal' THEN a.Unvan
        ELSE CONCAT(a.Ad, N' ', a.Soyad)
    END AS AboneAdi,
    a.Telefon,
    a.Eposta,
    a.Ilce,
    s.SeriNo AS SayacSeriNo,
    f.TuketimM3,
    f.ToplamTutar AS AnaparaTutar,
    CASE
        WHEN CAST(GETDATE() AS DATE) > f.SonOdemeTarihi
            THEN DATEDIFF(DAY, f.SonOdemeTarihi, CAST(GETDATE() AS DATE))
        ELSE 0
    END AS GecikmeGunu,
    dbo.fn_GecikmeZammiHesapla(f.ToplamTutar, f.SonOdemeTarihi, CAST(GETDATE() AS DATE), 0.0010) AS GecikmeZammi,
    f.ToplamTutar + dbo.fn_GecikmeZammiHesapla(f.ToplamTutar, f.SonOdemeTarihi, CAST(GETDATE() AS DATE), 0.0010) AS OdenecekToplam,
    f.SonOdemeTarihi,
    CASE
        WHEN CAST(GETDATE() AS DATE) > f.SonOdemeTarihi THEN N'Gecikmiş'
        ELSE N'Vadesi Gelmedi'
    END AS OdemeDurumu
FROM Faturalar f
INNER JOIN Sayaclar s ON f.SayacID = s.SayacID
INNER JOIN Aboneler a ON s.AboneID = a.AboneID
WHERE f.OdendiMi = 0;
GO

-- 3. Ilce ve donem bazli su tuketimi ve tahsilat ozeti
CREATE OR ALTER VIEW vw_IlceBazliTuketimVeTahsilat
AS
SELECT
    a.Ilce,
    f.Donem,
    COUNT(DISTINCT a.AboneID) AS FaturalananAboneSayisi,
    COUNT(f.FaturaID) AS FaturaSayisi,
    SUM(f.TuketimM3) AS ToplamTuketimM3,
    SUM(f.SuTutari) AS ToplamSuTutari,
    SUM(f.AtikSuTutari) AS ToplamAtikSuTutari,
    SUM(f.ToplamTutar) AS ToplamTahakkuk,
    SUM(CASE WHEN f.OdendiMi = 1 THEN f.ToplamTutar ELSE 0 END) AS TahsilEdilenTutar,
    SUM(CASE WHEN f.OdendiMi = 0 THEN f.ToplamTutar ELSE 0 END) AS BekleyenAlacak,
    CAST(
        CASE
            WHEN SUM(f.ToplamTutar) = 0 THEN 0
            ELSE (SUM(CASE WHEN f.OdendiMi = 1 THEN f.ToplamTutar ELSE 0 END) * 100.0) / SUM(f.ToplamTutar)
        END AS DECIMAL(5,2)
    ) AS TahsilatOraniYuzde
FROM Faturalar f
INNER JOIN Sayaclar s ON f.SayacID = s.SayacID
INNER JOIN Aboneler a ON s.AboneID = a.AboneID
GROUP BY a.Ilce, f.Donem;
GO

-- 4. Aktif (acik / inceleniyor) arizalar ve SLA takibi
CREATE OR ALTER VIEW vw_AktifArizalar
AS
SELECT
    ar.ArizaID,
    t.Kategori,
    t.TurAdi AS ArizaTuru,
    ar.Oncelik,
    ar.Durum,
    ar.Ilce,
    ar.Adres,
    ar.Aciklama,
    CASE
        WHEN a.AboneID IS NULL THEN N'Genel Şebeke Bildirimi'
        WHEN a.AboneTipi = N'Kurumsal' THEN a.Unvan
        ELSE CONCAT(a.Ad, N' ', a.Soyad)
    END AS BildirenAbone,
    ISNULL(e.EkipAdi, N'Ekip Atanmadı') AS AtananEkip,
    ar.BildirimTarihi,
    t.HedefCozumSaat,
    DATEDIFF(HOUR, ar.BildirimTarihi, GETDATE()) AS GecenSaat,
    CASE
        WHEN DATEDIFF(HOUR, ar.BildirimTarihi, GETDATE()) > t.HedefCozumSaat THEN N'SLA Aşıldı'
        ELSE N'SLA İçinde'
    END AS SLADurumu
FROM Arizalar ar
INNER JOIN ArizaTurleri t ON ar.ArizaTurID = t.ArizaTurID
LEFT JOIN Aboneler a ON ar.AboneID = a.AboneID
LEFT JOIN Ekipler e ON ar.AtananEkipID = e.EkipID
WHERE ar.Durum IN (N'Açık', N'İnceleniyor');
GO

-- 5. Ekip bazli ariza, maliyet ve bakim performans ozeti
CREATE OR ALTER VIEW vw_EkipPerformansOzeti
AS
SELECT
    e.EkipID,
    e.EkipAdi,
    e.SorumluKisi,
    e.Bolge,
    ISNULL(arOzet.ToplamAriza, 0) AS ToplamAtananAriza,
    ISNULL(arOzet.CozulenAriza, 0) AS CozulenAriza,
    ISNULL(arOzet.AktifAriza, 0) AS AktifAriza,
    CAST(arOzet.OrtalamaCozumDakika AS DECIMAL(10,2)) AS OrtalamaCozumDakika,
    ISNULL(mOzet.MudahaleSayisi, 0) AS ToplamMudahale,
    ISNULL(mOzet.ToplamMaliyet, 0.00) AS ToplamMudahaleMaliyeti,
    ISNULL(bOzet.TamamlananBakim, 0) AS TamamlananBakimSayisi,
    ISNULL(bOzet.AcikBakim, 0) AS PlanlananVeyaDevamEdenBakim
FROM Ekipler e
LEFT JOIN (
    SELECT
        AtananEkipID,
        COUNT(*) AS ToplamAriza,
        SUM(CASE WHEN Durum = N'Çözüldü' THEN 1 ELSE 0 END) AS CozulenAriza,
        SUM(CASE WHEN Durum IN (N'Açık', N'İnceleniyor') THEN 1 ELSE 0 END) AS AktifAriza,
        AVG(CASE WHEN Durum = N'Çözüldü' THEN CAST(DATEDIFF(MINUTE, BildirimTarihi, CozumTarihi) AS DECIMAL(10,2)) END) AS OrtalamaCozumDakika
    FROM Arizalar
    WHERE AtananEkipID IS NOT NULL
    GROUP BY AtananEkipID
) arOzet ON e.EkipID = arOzet.AtananEkipID
LEFT JOIN (
    SELECT
        EkipID,
        COUNT(*) AS MudahaleSayisi,
        SUM(Maliyet) AS ToplamMaliyet
    FROM ArizaMudahaleleri
    GROUP BY EkipID
) mOzet ON e.EkipID = mOzet.EkipID
LEFT JOIN (
    SELECT
        EkipID,
        SUM(CASE WHEN Durum = N'Tamamlandı' THEN 1 ELSE 0 END) AS TamamlananBakim,
        SUM(CASE WHEN Durum IN (N'Planlandı', N'Devam Ediyor') THEN 1 ELSE 0 END) AS AcikBakim
    FROM BakimPlanlari
    GROUP BY EkipID
) bOzet ON e.EkipID = bOzet.EkipID;
GO
