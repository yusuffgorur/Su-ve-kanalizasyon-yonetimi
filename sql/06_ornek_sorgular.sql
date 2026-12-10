USE SuKanalizasyonDB;
GO

SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

-- ============================================================================
-- 1. VIEW UZERINDEN HIZLI RAPORLAMA SORGULARI
-- ============================================================================

-- 1.1 Odenmemis ve gecikmis faturalar (en yuksek tutardan baslayarak)
SELECT *
FROM vw_OdenmemisGecikmisFaturalar
ORDER BY GecikmeGunu DESC, ToplamTutar DESC;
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
-- 2. ANALITIK SORGULAR
-- ============================================================================

-- 2.1 En cok su tuketen aboneler siralamasi (Window Function)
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

-- 2.2 Abone turune gore ortalama tuketim ve toplam tahakkuk dagilimi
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

-- 2.3 Ariza kategorilerine gore maliyet ve ortalama cozum suresi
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

-- 2.4 Odeme kanallarina gore tahsilat dagilimi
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

-- 2.5 Planlanan ve devam eden kanalizasyon / altyapi bakim calismalari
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
-- 3. STORED PROCEDURE KULLANIM ORNEKLERI (Test icin yorumlari kaldirin)
-- ============================================================================

/*
-- Ornek 1: 1 numarali sayac icin Nisan 2024 donemi faturasi olustur
EXEC sp_FaturaOlustur
    @SayacID = 1,
    @Donem = '2024-04',
    @SonEndeks = 149.00,
    @VadeGun = 20;

-- Ornek 2: 2 numarali odenmemis faturanin tahsilatini al
EXEC sp_FaturaOdemeAl
    @FaturaID = 2,
    @OdemeKanali = N'Mobil Uygulama',
    @MakbuzNo = 'MKB-20240401-0004';

-- Ornek 3: Otomatik ekip atamasi ile yeni kanalizasyon arizasi olustur
EXEC sp_ArizaKaydiAc
    @AboneID = 2,
    @ArizaTurID = 3,
    @Ilce = N'Kocasinan',
    @Adres = N'Sivas Cad. No:45 Kocasinan',
    @Aciklama = N'Bahçe giderinde tıkanıklık ve su birikmesi var.',
    @OtomatikEkipAta = 1;

-- Ornek 4: 2 numarali arizayi cozup mudahale kaydini isle
EXEC sp_ArizaCoz
    @ArizaID = 2,
    @EkipID = 2,
    @YapilanIslem = N'Patlayan 150mm duktil boru kelepçe ile onarıldı, basınç testi yapıldı.',
    @KullanilanMalzeme = N'150mm Tamir Kelepçesi, Conta',
    @Maliyet = 4500.00;
*/
GO
