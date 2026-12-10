USE SuKanalizasyonDB;
GO

SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

-- ============================================================================
-- 1. SCALAR FUNCTION: Gunluk orana gore fatura gecikme zammi hesaplama
-- ============================================================================
CREATE OR ALTER FUNCTION dbo.fn_GecikmeZammiHesapla (
    @Anapara DECIMAL(10,2),
    @SonOdemeTarihi DATE,
    @ReferansTarih DATE,
    @GunlukOran DECIMAL(6,4) = 0.0010
)
RETURNS DECIMAL(10,2)
AS
BEGIN
    DECLARE @GecikmeGunu INT;
    DECLARE @GecikmeZammi DECIMAL(10,2) = 0.00;

    IF @Anapara IS NULL OR @Anapara <= 0 OR @SonOdemeTarihi IS NULL OR @ReferansTarih IS NULL
        RETURN 0.00;

    SET @GecikmeGunu = DATEDIFF(DAY, @SonOdemeTarihi, @ReferansTarih);

    IF @GecikmeGunu > 0
        SET @GecikmeZammi = ROUND(@Anapara * @GunlukOran * @GecikmeGunu, 2);

    RETURN @GecikmeZammi;
END;
GO

-- ============================================================================
-- 2. SCALAR FUNCTION: Bir abonenin toplam guncel borcu (anapara + gecikme zammi)
-- ============================================================================
CREATE OR ALTER FUNCTION dbo.fn_AboneToplamBorc (
    @AboneID INT
)
RETURNS DECIMAL(12,2)
AS
BEGIN
    DECLARE @ToplamBorc DECIMAL(12,2);
    DECLARE @Bugun DATE = CAST(GETDATE() AS DATE);

    SELECT @ToplamBorc = ISNULL(SUM(
        f.ToplamTutar + dbo.fn_GecikmeZammiHesapla(f.ToplamTutar, f.SonOdemeTarihi, @Bugun, 0.0010)
    ), 0.00)
    FROM Faturalar f
    INNER JOIN Sayaclar s ON f.SayacID = s.SayacID
    WHERE s.AboneID = @AboneID
      AND f.OdendiMi = 0;

    RETURN @ToplamBorc;
END;
GO

-- ============================================================================
-- 3. INLINE TABLE-VALUED FUNCTION: Abonenin tum donem fatura ve odeme gecmisi
-- ============================================================================
CREATE OR ALTER FUNCTION dbo.fn_AboneFaturaGecmisi (
    @AboneID INT
)
RETURNS TABLE
AS
RETURN
(
    SELECT
        f.FaturaID,
        f.Donem,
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
        CASE
            WHEN f.OdendiMi = 1 THEN ISNULL(o.GecikmeZammi, 0.00)
            ELSE dbo.fn_GecikmeZammiHesapla(f.ToplamTutar, f.SonOdemeTarihi, CAST(GETDATE() AS DATE), 0.0010)
        END AS GecikmeZammi,
        ISNULL(o.OdemeKanali, N'Ödenmedi') AS OdemeKanali,
        o.MakbuzNo,
        f.OdemeTarihi
    FROM Faturalar f
    INNER JOIN Sayaclar s ON f.SayacID = s.SayacID
    LEFT JOIN Odemeler o ON f.FaturaID = o.FaturaID
    WHERE s.AboneID = @AboneID
);
GO

-- ============================================================================
-- 4. INLINE TABLE-VALUED FUNCTION: Belirli bir donemin ilce bazli tahsilat ozeti
-- ============================================================================
CREATE OR ALTER FUNCTION dbo.fn_DonemTahsilatOzeti (
    @Donem CHAR(7)
)
RETURNS TABLE
AS
RETURN
(
    SELECT
        a.Ilce,
        COUNT(f.FaturaID) AS FaturaSayisi,
        SUM(f.TuketimM3) AS ToplamTuketimM3,
        SUM(f.ToplamTutar) AS ToplamTahakkuk,
        SUM(CASE WHEN f.OdendiMi = 1 THEN f.ToplamTutar ELSE 0.00 END) AS TahsilEdilen,
        SUM(CASE WHEN f.OdendiMi = 0 THEN f.ToplamTutar ELSE 0.00 END) AS BekleyenBakiye,
        CAST(
            CASE
                WHEN SUM(f.ToplamTutar) = 0 THEN 0.00
                ELSE (SUM(CASE WHEN f.OdendiMi = 1 THEN f.ToplamTutar ELSE 0.00 END) * 100.0) / SUM(f.ToplamTutar)
            END AS DECIMAL(5,2)
        ) AS TahsilatOraniYuzde
    FROM Faturalar f
    INNER JOIN Sayaclar s ON f.SayacID = s.SayacID
    INNER JOIN Aboneler a ON s.AboneID = a.AboneID
    WHERE f.Donem = @Donem
    GROUP BY a.Ilce
);
GO
