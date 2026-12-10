USE SuKanalizasyonDB;
GO

SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

-- 1. Sayac endeksinden otomatik fatura olusturma proseduru
CREATE OR ALTER PROCEDURE sp_FaturaOlustur
    @SayacID INT,
    @Donem CHAR(7),
    @SonEndeks DECIMAL(10,2),
    @VadeGun INT = 20
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE
        @IlkEndeks DECIMAL(10,2),
        @BirimFiyat DECIMAL(10,2),
        @AtikSuOrani DECIMAL(5,2),
        @SuTutari DECIMAL(10,2),
        @AtikSuTutari DECIMAL(10,2),
        @ToplamTutar DECIMAL(10,2),
        @FaturaTarihi DATE = CAST(GETDATE() AS DATE),
        @SonOdemeTarihi DATE,
        @YeniFaturaID INT;

    IF @VadeGun < 0
        THROW 50001, N'Vade gün sayısı negatif olamaz.', 1;

    SELECT
        @IlkEndeks = s.SonEndeks,
        @BirimFiyat = at.BirimFiyat,
        @AtikSuOrani = at.AtikSuOrani
    FROM Sayaclar s
    INNER JOIN Aboneler a ON s.AboneID = a.AboneID
    INNER JOIN AboneTurleri at ON a.TurID = at.TurID
    WHERE s.SayacID = @SayacID
      AND s.AktifMi = 1
      AND a.Durum = 1;

    IF @IlkEndeks IS NULL
        THROW 50002, N'Aktif sayaç veya aktif abone bulunamadı.', 1;

    IF @SonEndeks < @IlkEndeks
        THROW 50003, N'Son endeks, sayacın mevcut son endeksinden küçük olamaz.', 1;

    IF EXISTS (SELECT 1 FROM Faturalar WHERE SayacID = @SayacID AND Donem = @Donem)
        THROW 50004, N'Bu sayaç ve dönem için zaten fatura oluşturulmuş.', 1;

    SET @SuTutari = ROUND((@SonEndeks - @IlkEndeks) * @BirimFiyat, 2);
    SET @AtikSuTutari = ROUND(@SuTutari * @AtikSuOrani, 2);
    SET @ToplamTutar = @SuTutari + @AtikSuTutari;
    SET @SonOdemeTarihi = DATEADD(DAY, @VadeGun, @FaturaTarihi);

    BEGIN TRY
        BEGIN TRAN;

        INSERT INTO Faturalar (
            SayacID, Donem, IlkEndeks, SonEndeks,
            BirimFiyat, AtikSuTutari, ToplamTutar,
            FaturaTarihi, SonOdemeTarihi, OdendiMi, OdemeTarihi
        )
        VALUES (
            @SayacID, @Donem, @IlkEndeks, @SonEndeks,
            @BirimFiyat, @AtikSuTutari, @ToplamTutar,
            @FaturaTarihi, @SonOdemeTarihi, 0, NULL
        );

        SET @YeniFaturaID = SCOPE_IDENTITY();

        -- Trigger kurulu degilse bile sayacin son okuma bilgilerini guncel tut
        UPDATE Sayaclar
        SET
            SonOkumaTarihi = CASE
                WHEN SonOkumaTarihi IS NULL OR @FaturaTarihi > SonOkumaTarihi THEN @FaturaTarihi
                ELSE SonOkumaTarihi
            END,
            SonEndeks = CASE
                WHEN @SonEndeks > SonEndeks THEN @SonEndeks
                ELSE SonEndeks
            END
        WHERE SayacID = @SayacID;

        COMMIT TRAN;

        SELECT
            FaturaID, SayacID, Donem, IlkEndeks, SonEndeks,
            TuketimM3, BirimFiyat, SuTutari, AtikSuTutari,
            ToplamTutar, FaturaTarihi, SonOdemeTarihi
        FROM Faturalar
        WHERE FaturaID = @YeniFaturaID;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRAN;
        THROW;
    END CATCH
END;
GO

-- 2. Fatura tahsilat / odeme alma proseduru (otomatik gecikme zammi destekli)
CREATE OR ALTER PROCEDURE sp_FaturaOdemeAl
    @FaturaID INT,
    @OdemeKanali NVARCHAR(30),
    @MakbuzNo VARCHAR(40),
    @GunlukGecikmeOrani DECIMAL(6,4) = 0.0010
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE
        @ToplamTutar DECIMAL(10,2),
        @OdenenToplam DECIMAL(10,2),
        @KalanTutar DECIMAL(10,2),
        @SonOdemeTarihi DATE,
        @OdendiMi BIT,
        @GecikmeGunu INT = 0,
        @GecikmeZammi DECIMAL(10,2) = 0.00,
        @OdemeZamani DATETIME = GETDATE();

    SELECT
        @ToplamTutar = ToplamTutar,
        @SonOdemeTarihi = SonOdemeTarihi,
        @OdendiMi = OdendiMi
    FROM Faturalar
    WHERE FaturaID = @FaturaID;

    IF @ToplamTutar IS NULL
        THROW 50010, N'Belirtilen fatura bulunamadı.', 1;

    IF @OdendiMi = 1
        THROW 50011, N'Bu fatura zaten ödenmiş.', 1;

    SELECT @OdenenToplam = ISNULL(SUM(OdemeTutari), 0.00)
    FROM Odemeler
    WHERE FaturaID = @FaturaID;

    SET @KalanTutar = @ToplamTutar - @OdenenToplam;
    IF @KalanTutar <= 0
        THROW 50012, N'Faturanın ödenmemiş bakiyesi bulunmamaktadır.', 1;

    IF CAST(@OdemeZamani AS DATE) > @SonOdemeTarihi
    BEGIN
        SET @GecikmeGunu = DATEDIFF(DAY, @SonOdemeTarihi, CAST(@OdemeZamani AS DATE));
        SET @GecikmeZammi = ROUND(@KalanTutar * @GunlukGecikmeOrani * @GecikmeGunu, 2);
    END

    BEGIN TRY
        BEGIN TRAN;

        INSERT INTO Odemeler (FaturaID, OdemeTutari, GecikmeZammi, OdemeKanali, MakbuzNo, OdemeTarihi)
        VALUES (@FaturaID, @KalanTutar, @GecikmeZammi, @OdemeKanali, @MakbuzNo, @OdemeZamani);

        UPDATE Faturalar
        SET OdendiMi = 1, OdemeTarihi = @OdemeZamani
        WHERE FaturaID = @FaturaID AND OdendiMi = 0;

        COMMIT TRAN;

        SELECT
            @FaturaID AS FaturaID,
            @KalanTutar AS OdemeTutari,
            @GecikmeGunu AS GecikmeGunu,
            @GecikmeZammi AS GecikmeZammi,
            (@KalanTutar + @GecikmeZammi) AS ToplamTahsilat,
            @MakbuzNo AS MakbuzNo,
            @OdemeZamani AS OdemeTarihi;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRAN;
        THROW;
    END CATCH
END;
GO

-- 3. Ariza kaydi acma ve bolgedeki en musait ekibi otomatik atama proseduru
CREATE OR ALTER PROCEDURE sp_ArizaKaydiAc
    @AboneID INT = NULL,
    @ArizaTurID INT,
    @Ilce NVARCHAR(50),
    @Adres NVARCHAR(250),
    @Aciklama NVARCHAR(500) = NULL,
    @OtomatikEkipAta BIT = 1
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE
        @Oncelik NVARCHAR(20),
        @AtananEkipID INT = NULL,
        @YeniArizaID INT;

    SELECT @Oncelik = VarsayilanOncelik
    FROM ArizaTurleri
    WHERE ArizaTurID = @ArizaTurID;

    IF @Oncelik IS NULL
        THROW 50020, N'Geçersiz arıza türü.', 1;

    IF @AboneID IS NOT NULL AND NOT EXISTS (SELECT 1 FROM Aboneler WHERE AboneID = @AboneID)
        THROW 50021, N'Belirtilen abone bulunamadı.', 1;

    IF @OtomatikEkipAta = 1
    BEGIN
        SELECT TOP 1 @AtananEkipID = e.EkipID
        FROM Ekipler e
        LEFT JOIN Arizalar ar
            ON e.EkipID = ar.AtananEkipID
           AND ar.Durum IN (N'Açık', N'İnceleniyor')
        WHERE e.AktifMi = 1
          AND e.Bolge = @Ilce
        GROUP BY e.EkipID
        ORDER BY COUNT(ar.ArizaID) ASC, e.EkipID ASC;
    END

    BEGIN TRY
        BEGIN TRAN;

        INSERT INTO Arizalar (AboneID, ArizaTurID, Oncelik, Aciklama, Ilce, Adres, Durum, AtananEkipID)
        VALUES (@AboneID, @ArizaTurID, @Oncelik, @Aciklama, @Ilce, @Adres, N'Açık', @AtananEkipID);

        SET @YeniArizaID = SCOPE_IDENTITY();

        COMMIT TRAN;

        SELECT
            ar.ArizaID,
            t.TurAdi AS ArizaTuru,
            ar.Oncelik,
            ar.Durum,
            ar.Ilce,
            ar.AtananEkipID,
            ISNULL(e.EkipAdi, N'Ekip Atanmadı') AS AtananEkip,
            ar.BildirimTarihi
        FROM Arizalar ar
        INNER JOIN ArizaTurleri t ON ar.ArizaTurID = t.ArizaTurID
        LEFT JOIN Ekipler e ON ar.AtananEkipID = e.EkipID
        WHERE ar.ArizaID = @YeniArizaID;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRAN;
        THROW;
    END CATCH
END;
GO

-- 4. Ariza cozme ve mudahale kaydi ekleme proseduru
CREATE OR ALTER PROCEDURE sp_ArizaCoz
    @ArizaID INT,
    @EkipID INT,
    @YapilanIslem NVARCHAR(500),
    @KullanilanMalzeme NVARCHAR(300) = NULL,
    @Maliyet DECIMAL(10,2) = 0.00
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE
        @MevcutDurum NVARCHAR(20),
        @BildirimTarihi DATETIME,
        @CozumZamani DATETIME = GETDATE();

    SELECT
        @MevcutDurum = Durum,
        @BildirimTarihi = BildirimTarihi
    FROM Arizalar
    WHERE ArizaID = @ArizaID;

    IF @MevcutDurum IS NULL
        THROW 50030, N'Belirtilen arıza kaydı bulunamadı.', 1;

    IF @MevcutDurum IN (N'Çözüldü', N'İptal')
        THROW 50031, N'Çözülmüş veya iptal edilmiş bir arıza tekrar kapatılamaz.', 1;

    IF NOT EXISTS (SELECT 1 FROM Ekipler WHERE EkipID = @EkipID AND AktifMi = 1)
        THROW 50032, N'Belirtilen ekip aktif değil veya bulunamadı.', 1;

    IF @CozumZamani < @BildirimTarihi
        SET @CozumZamani = @BildirimTarihi;

    BEGIN TRY
        BEGIN TRAN;

        INSERT INTO ArizaMudahaleleri (ArizaID, EkipID, BaslangicTarihi, BitisTarihi, YapilanIslem, KullanilanMalzeme, Maliyet)
        VALUES (@ArizaID, @EkipID, @BildirimTarihi, @CozumZamani, @YapilanIslem, @KullanilanMalzeme, @Maliyet);

        UPDATE Arizalar
        SET
            Durum = N'Çözüldü',
            AtananEkipID = @EkipID,
            CozumTarihi = @CozumZamani
        WHERE ArizaID = @ArizaID;

        COMMIT TRAN;

        SELECT
            ArizaID, Durum, AtananEkipID, BildirimTarihi, CozumTarihi,
            DATEDIFF(MINUTE, BildirimTarihi, CozumTarihi) AS CozumSuresiDakika
        FROM Arizalar
        WHERE ArizaID = @ArizaID;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRAN;
        THROW;
    END CATCH
END;
GO
