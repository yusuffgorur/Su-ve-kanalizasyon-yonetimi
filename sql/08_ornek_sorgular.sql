USE SuKanalizasyonDB;
GO

SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

-- ============================================================================
-- 1. VIEW UZERINDEN RAPORLAMA SORGULARI
-- ============================================================================

-- 1.1 Odenmemis ve gecikmis faturalar (gecikme zammi ve toplam borc dahil)
SELECT *
FROM vw_OdenmemisGecikmisFaturalar
ORDER BY GecikmeGunu DESC, OdenecekToplam DESC;
GO

-- 1.2 Ilce ve donem bazli su tuketimi ve tahsilat oranlari
SELECT *
FROM vw_IlceBazliTuketimVeTahsilat
ORDER BY Donem DESC, ToplamTuketimM3 DESC;
GO

-- 1.3 Aktif (acik / inceleniyor) arizalar ve SLA durumu
SELECT *
FROM vw_AktifArizalar
ORDER BY
    CASE Oncelik
        WHEN N'Acil' THEN 1
        WHEN N'Yüksek' THEN 2
        WHEN N'Normal' THEN 3
        ELSE 4
    END,
    BildirimTarihi ASC;
GO

-- 1.4 Ekip bazli ariza, maliyet ve bakim performansi
SELECT *
FROM vw_EkipPerformansOzeti
ORDER BY ToplamAtananAriza DESC;
GO

-- ============================================================================
-- 2. KULLANICI TANIMLI FONKSIYON (UDF) SORGULARI
-- ============================================================================

-- 2.1 Scalar Function: Guncel borcu bulunan aboneler (anapara + gecikme zammi)
SELECT
    a.AboneID,
    CASE
        WHEN a.AboneTipi = N'Kurumsal' THEN a.Unvan
        ELSE CONCAT(a.Ad, N' ', a.Soyad)
    END AS AboneAdi,
    a.Ilce,
    dbo.fn_AboneToplamBorc(a.AboneID) AS GuncelToplamBorc
FROM Aboneler a
WHERE dbo.fn_AboneToplamBorc(a.AboneID) > 0
ORDER BY GuncelToplamBorc DESC;
GO

-- 2.2 Inline Table-Valued Function: 13 numarali sanayi abonesinin tum donem fatura gecmisi
SELECT *
FROM dbo.fn_AboneFaturaGecmisi(13)
ORDER BY Donem DESC;
GO

-- 2.3 Inline Table-Valued Function: Kasim 2026 (2026-11) donemi ilce tahsilat ozeti
SELECT *
FROM dbo.fn_DonemTahsilatOzeti('2026-11')
ORDER BY ToplamTahakkuk DESC;
GO

-- ============================================================================
-- 3. ANALITIK VE DENETIM (AUDIT) SORGULARI
-- ============================================================================

-- 3.1 En cok su tuketen aboneler siralamasi (Window Function - DENSE_RANK)
SELECT
    DENSE_RANK() OVER (ORDER BY SUM(f.TuketimM3) DESC) AS Sira,
    a.AboneID,
    CASE
        WHEN a.AboneTipi = N'Kurumsal' THEN a.Unvan
        ELSE CONCAT(a.Ad, N' ', a.Soyad)
    END AS AboneAdi,
    at.TurAdi AS AboneTuru,
    a.Ilce,
    SUM(f.TuketimM3) AS ToplamTuketimM3,
    SUM(f.ToplamTutar) AS ToplamFaturaTutari
FROM Faturalar f
INNER JOIN Sayaclar s ON f.SayacID = s.SayacID
INNER JOIN Aboneler a ON s.AboneID = a.AboneID
INNER JOIN AboneTurleri at ON a.TurID = at.TurID
GROUP BY a.AboneID, a.AboneTipi, a.Unvan, a.Ad, a.Soyad, at.TurAdi, a.Ilce
ORDER BY Sira;
GO

-- 3.2 Abone turune gore ortalama tuketim ve toplam tahakkuk dagilimi
SELECT
    at.TurAdi AS AboneTuru,
    COUNT(f.FaturaID) AS FaturaAdedi,
    CAST(AVG(f.TuketimM3) AS DECIMAL(10,2)) AS OrtalamaTuketimM3,
    SUM(f.SuTutari) AS ToplamSuGeliri,
    SUM(f.AtikSuTutari) AS ToplamAtikSuGeliri,
    SUM(f.ToplamTutar) AS GenelToplam
FROM Faturalar f
INNER JOIN Sayaclar s ON f.SayacID = s.SayacID
INNER JOIN Aboneler a ON s.AboneID = a.AboneID
INNER JOIN AboneTurleri at ON a.TurID = at.TurID
GROUP BY at.TurAdi
ORDER BY GenelToplam DESC;
GO

-- 3.3 Ariza kategorilerine gore maliyet ve ortalama cozum suresi
SELECT
    t.Kategori,
    COUNT(DISTINCT ar.ArizaID) AS ArizaSayisi,
    SUM(CASE WHEN ar.Durum = N'Çözüldü' THEN 1 ELSE 0 END) AS CozulenSayisi,
    CAST(AVG(CASE WHEN ar.Durum = N'Çözüldü' THEN CAST(DATEDIFF(MINUTE, ar.BildirimTarihi, ar.CozumTarihi) AS DECIMAL(10,2)) END) AS DECIMAL(10,2)) AS OrtCozumDakika,
    ISNULL(SUM(m.Maliyet), 0.00) AS ToplamMudahaleMaliyeti
FROM ArizaTurleri t
LEFT JOIN Arizalar ar ON t.ArizaTurID = ar.ArizaTurID
LEFT JOIN ArizaMudahaleleri m ON ar.ArizaID = m.ArizaID
GROUP BY t.Kategori
ORDER BY ToplamMudahaleMaliyeti DESC;
GO

-- 3.4 Odeme kanallarina gore tahsilat dagilimi
SELECT
    OdemeKanali,
    COUNT(*) AS IslemSayisi,
    SUM(OdemeTutari) AS AnaparaTahsilat,
    SUM(GecikmeZammi) AS GecikmeZammiTahsilat,
    SUM(OdemeTutari + GecikmeZammi) AS ToplamTahsilat
FROM Odemeler
GROUP BY OdemeKanali
ORDER BY ToplamTahsilat DESC;
GO

-- 3.5 Tarife degisiklik gecmisi (Audit Log)
SELECT
    tg.LogID,
    at.TurAdi AS AboneTuru,
    tg.EskiBirimFiyat,
    tg.YeniBirimFiyat,
    CAST(((tg.YeniBirimFiyat - tg.EskiBirimFiyat) * 100.0) / tg.EskiBirimFiyat AS DECIMAL(5,2)) AS ArtisYuzde,
    tg.DegistirenKullanici,
    tg.DegisiklikTarihi,
    tg.Aciklama
FROM TarifeGecmisi tg
INNER JOIN AboneTurleri at ON tg.TurID = at.TurID
ORDER BY tg.DegisiklikTarihi DESC;
GO

-- 3.6 Planlanan ve devam eden kanalizasyon / altyapi bakim calismalari
SELECT
    b.BakimID,
    b.Baslik,
    b.HatTuru,
    b.Ilce,
    b.Mahalle,
    e.EkipAdi,
    b.PlanlananTarih,
    b.Durum,
    b.Notlar
FROM BakimPlanlari b
INNER JOIN Ekipler e ON b.EkipID = e.EkipID
WHERE b.Durum IN (N'Planlandı', N'Devam Ediyor')
ORDER BY b.PlanlananTarih ASC;
GO

-- ============================================================================
-- 4. STORED PROCEDURE KULLANIM ORNEKLERI (Test icin yorumlari kaldirin)
-- ============================================================================

/*
-- Ornek 1: 2 numarali sayac icin Ocak 2027 donemi faturasi olustur
EXEC sp_FaturaOlustur
    @SayacID = 2,
    @Donem = '2027-01',
    @SonEndeks = 255.00,
    @VadeGun = 20;

-- Ornek 2: Odenmemis bir faturanin tahsilatini al (7 numarali fatura: 2026-11 donemi)
EXEC sp_FaturaOdemeAl
    @FaturaID = 7,
    @OdemeKanali = N'Mobil Uygulama',
    @MakbuzNo = 'MKB-20261215-0099';

-- Ornek 3: Otomatik ekip atamasi ile yeni kanalizasyon arizasi olustur
EXEC sp_ArizaKaydiAc
    @AboneID = 3,
    @ArizaTurID = 5,
    @Ilce = N'Kocasinan',
    @Adres = N'Fevziçakmak Mah. Sivas Bulvarı No:114',
    @Aciklama = N'Bahçe giderinde tıkanıklık ve su birikmesi var.',
    @OtomatikEkipAta = 1;

-- Ornek 4: Acik bir arizayi cozup mudahale kaydini isle
EXEC sp_ArizaCoz
    @ArizaID = 11,
    @EkipID = 1,
    @YapilanIslem = N'Patlayan DN150 içme suyu borusu paslanmaz kelepçe ile onarıldı, hat devreye alındı.',
    @KullanilanMalzeme = N'DN150 Tamir Kelepçesi, EPDM Conta',
    @Maliyet = 5400.00;
*/
GO
