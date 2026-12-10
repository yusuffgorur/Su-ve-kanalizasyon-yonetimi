USE SuKanalizasyonDB;
GO

SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

-- 1. Yeni fatura eklendiginde sayacin son okuma tarihini ve son endeksini otomatik guncelle
CREATE OR ALTER TRIGGER trg_Faturalar_SayacGuncelle
ON Faturalar
AFTER INSERT
AS
BEGIN
    SET NOCOUNT ON;

    IF NOT EXISTS (SELECT 1 FROM inserted)
        RETURN;

    UPDATE s
    SET
        s.SonOkumaTarihi = CASE
            WHEN s.SonOkumaTarihi IS NULL OR grp.YeniOkumaTarihi > s.SonOkumaTarihi
                THEN grp.YeniOkumaTarihi
            ELSE s.SonOkumaTarihi
        END,
        s.SonEndeks = CASE
            WHEN grp.YeniSonEndeks > s.SonEndeks
                THEN grp.YeniSonEndeks
            ELSE s.SonEndeks
        END
    FROM Sayaclar s
    INNER JOIN (
        SELECT
            SayacID,
            MAX(FaturaTarihi) AS YeniOkumaTarihi,
            MAX(SonEndeks) AS YeniSonEndeks
        FROM inserted
        GROUP BY SayacID
    ) grp ON s.SayacID = grp.SayacID;
END;
GO

-- 2. Odemeler tablosuna kayit eklendiginde toplam odeme fatura tutarini karsiliyorsa faturayi otomatik kapat
CREATE OR ALTER TRIGGER trg_Odemeler_FaturaKapat
ON Odemeler
AFTER INSERT
AS
BEGIN
    SET NOCOUNT ON;

    IF NOT EXISTS (SELECT 1 FROM inserted)
        RETURN;

    UPDATE f
    SET
        f.OdendiMi = 1,
        f.OdemeTarihi = ozet.SonOdemeZamani
    FROM Faturalar f
    INNER JOIN (
        SELECT
            o.FaturaID,
            SUM(o.OdemeTutari) AS ToplamOdenen,
            MAX(o.OdemeTarihi) AS SonOdemeZamani
        FROM Odemeler o
        INNER JOIN (SELECT DISTINCT FaturaID FROM inserted) degisen
            ON o.FaturaID = degisen.FaturaID
        GROUP BY o.FaturaID
    ) ozet ON f.FaturaID = ozet.FaturaID
    WHERE f.OdendiMi = 0
      AND ozet.ToplamOdenen >= f.ToplamTutar;
END;
GO

-- 3. Iptal edilmis bir ariza kaydinin tekrar aktif edilmesini engelle
CREATE OR ALTER TRIGGER trg_Arizalar_IptalKoruma
ON Arizalar
AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON;

    IF EXISTS (
        SELECT 1
        FROM deleted d
        INNER JOIN inserted i ON d.ArizaID = i.ArizaID
        WHERE d.Durum = N'İptal'
          AND i.Durum <> N'İptal'
    )
    BEGIN
        ROLLBACK TRAN;
        THROW 50100, N'İptal edilmiş bir arıza kaydının durumu değiştirilemez. Yeni bir arıza kaydı oluşturunuz.', 1;
    END
END;
GO
