SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

IF DB_ID(N'SuKanalizasyonDB') IS NULL
BEGIN
    CREATE DATABASE SuKanalizasyonDB;
END
GO

USE SuKanalizasyonDB;
GO

SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

-- Abone turleri ve su/atik su tarife tanim tablosu
CREATE TABLE AboneTurleri (
    TurID INT IDENTITY(1,1) PRIMARY KEY,
    TurAdi NVARCHAR(50) NOT NULL UNIQUE,
    BirimFiyat DECIMAL(10,2) NOT NULL,
    AtikSuOrani DECIMAL(5,2) NOT NULL DEFAULT 0.50,
    CONSTRAINT CHK_AboneTurleri_BirimFiyat CHECK (BirimFiyat > 0),
    CONSTRAINT CHK_AboneTurleri_AtikSuOrani CHECK (AtikSuOrani >= 0 AND AtikSuOrani <= 1.00)
);
GO

-- Tarife degisiklik gecmisi (Audit / Log tablosu)
CREATE TABLE TarifeGecmisi (
    LogID INT IDENTITY(1,1) PRIMARY KEY,
    TurID INT NOT NULL,
    EskiBirimFiyat DECIMAL(10,2) NOT NULL,
    YeniBirimFiyat DECIMAL(10,2) NOT NULL,
    EskiAtikSuOrani DECIMAL(5,2) NOT NULL,
    YeniAtikSuOrani DECIMAL(5,2) NOT NULL,
    DegistirenKullanici NVARCHAR(128) NOT NULL DEFAULT SYSTEM_USER,
    DegisiklikTarihi DATETIME NOT NULL DEFAULT GETDATE(),
    Aciklama NVARCHAR(250) NULL,
    CONSTRAINT FK_TarifeGecmisi_AboneTurleri FOREIGN KEY (TurID) REFERENCES AboneTurleri(TurID),
    CONSTRAINT CHK_TarifeGecmisi_Fiyat CHECK (EskiBirimFiyat > 0 AND YeniBirimFiyat > 0)
);
GO

-- Abone temel bilgileri (Bireysel ve Kurumsal destekli)
CREATE TABLE Aboneler (
    AboneID INT IDENTITY(1,1) PRIMARY KEY,
    AboneTipi NVARCHAR(20) NOT NULL DEFAULT N'Bireysel',
    Ad NVARCHAR(50) NULL,
    Soyad NVARCHAR(50) NULL,
    Unvan NVARCHAR(150) NULL,
    TCKN CHAR(11) NULL,
    VergiNo CHAR(10) NULL,
    Telefon VARCHAR(15) NULL,
    Eposta NVARCHAR(100) NULL,
    Adres NVARCHAR(250) NOT NULL,
    Ilce NVARCHAR(50) NOT NULL,
    Mahalle NVARCHAR(50) NOT NULL,
    TurID INT NOT NULL,
    KayitTarihi DATETIME NOT NULL DEFAULT GETDATE(),
    Durum BIT NOT NULL DEFAULT 1,
    CONSTRAINT FK_Aboneler_AboneTurleri FOREIGN KEY (TurID) REFERENCES AboneTurleri(TurID),
    CONSTRAINT CHK_Aboneler_Tip CHECK (AboneTipi IN (N'Bireysel', N'Kurumsal')),
    CONSTRAINT CHK_Aboneler_TCKN CHECK (TCKN IS NULL OR (LEN(TCKN) = 11 AND TCKN NOT LIKE '%[^0-9]%')),
    CONSTRAINT CHK_Aboneler_VergiNo CHECK (VergiNo IS NULL OR (LEN(VergiNo) = 10 AND VergiNo NOT LIKE '%[^0-9]%')),
    CONSTRAINT CHK_Aboneler_Kimlik CHECK (
        (AboneTipi = N'Bireysel' AND Ad IS NOT NULL AND Soyad IS NOT NULL AND TCKN IS NOT NULL) OR
        (AboneTipi = N'Kurumsal' AND Unvan IS NOT NULL AND VergiNo IS NOT NULL)
    )
);
GO

-- Sayac bilgileri
CREATE TABLE Sayaclar (
    SayacID INT IDENTITY(1,1) PRIMARY KEY,
    SeriNo VARCHAR(50) NOT NULL UNIQUE,
    AboneID INT NOT NULL,
    MontajTarihi DATE NOT NULL,
    SonOkumaTarihi DATE NULL,
    SonEndeks DECIMAL(10,2) NOT NULL DEFAULT 0,
    AktifMi BIT NOT NULL DEFAULT 1,
    CONSTRAINT FK_Sayaclar_Aboneler FOREIGN KEY (AboneID) REFERENCES Aboneler(AboneID),
    CONSTRAINT CHK_Sayaclar_Endeks CHECK (SonEndeks >= 0),
    CONSTRAINT CHK_Sayaclar_Tarih CHECK (SonOkumaTarihi IS NULL OR SonOkumaTarihi >= MontajTarihi)
);
GO

-- Endeks, tuketim ve faturalandirma
CREATE TABLE Faturalar (
    FaturaID INT IDENTITY(1,1) PRIMARY KEY,
    SayacID INT NOT NULL,
    Donem CHAR(7) NOT NULL,
    IlkEndeks DECIMAL(10,2) NOT NULL,
    SonEndeks DECIMAL(10,2) NOT NULL,
    TuketimM3 AS (SonEndeks - IlkEndeks) PERSISTED,
    BirimFiyat DECIMAL(10,2) NOT NULL,
    SuTutari AS (CAST((SonEndeks - IlkEndeks) * BirimFiyat AS DECIMAL(10,2))) PERSISTED,
    AtikSuTutari DECIMAL(10,2) NOT NULL DEFAULT 0,
    ToplamTutar DECIMAL(10,2) NOT NULL,
    FaturaTarihi DATE NOT NULL DEFAULT CAST(GETDATE() AS DATE),
    SonOdemeTarihi DATE NOT NULL,
    OdendiMi BIT NOT NULL DEFAULT 0,
    OdemeTarihi DATETIME NULL,
    CONSTRAINT FK_Faturalar_Sayaclar FOREIGN KEY (SayacID) REFERENCES Sayaclar(SayacID),
    CONSTRAINT UQ_Faturalar_SayacDonem UNIQUE (SayacID, Donem),
    CONSTRAINT CHK_Faturalar_Donem CHECK (Donem LIKE '[0-9][0-9][0-9][0-9]-[0-1][0-9]'),
    CONSTRAINT CHK_Faturalar_Endeks CHECK (IlkEndeks >= 0 AND SonEndeks >= IlkEndeks),
    CONSTRAINT CHK_Faturalar_Tutar CHECK (BirimFiyat > 0 AND AtikSuTutari >= 0 AND ToplamTutar >= 0),
    CONSTRAINT CHK_Faturalar_SonOdeme CHECK (SonOdemeTarihi >= FaturaTarihi),
    CONSTRAINT CHK_Faturalar_Odeme CHECK (
        (OdendiMi = 0 AND OdemeTarihi IS NULL) OR
        (OdendiMi = 1 AND OdemeTarihi IS NOT NULL)
    )
);
GO

-- Fatura tahsilat ve odeme hareketleri
CREATE TABLE Odemeler (
    OdemeID INT IDENTITY(1,1) PRIMARY KEY,
    FaturaID INT NOT NULL,
    OdemeTutari DECIMAL(10,2) NOT NULL,
    GecikmeZammi DECIMAL(10,2) NOT NULL DEFAULT 0,
    OdemeKanali NVARCHAR(30) NOT NULL,
    MakbuzNo VARCHAR(40) NOT NULL UNIQUE,
    OdemeTarihi DATETIME NOT NULL DEFAULT GETDATE(),
    CONSTRAINT FK_Odemeler_Faturalar FOREIGN KEY (FaturaID) REFERENCES Faturalar(FaturaID),
    CONSTRAINT CHK_Odemeler_Tutar CHECK (OdemeTutari > 0 AND GecikmeZammi >= 0),
    CONSTRAINT CHK_Odemeler_Kanal CHECK (OdemeKanali IN (N'Vezne', N'Mobil Uygulama', N'İnternet Bankacılığı', N'Otomatik Ödeme', N'e-Devlet'))
);
GO

-- Ariza ve saha ekipleri
CREATE TABLE Ekipler (
    EkipID INT IDENTITY(1,1) PRIMARY KEY,
    EkipAdi NVARCHAR(50) NOT NULL UNIQUE,
    SorumluKisi NVARCHAR(100) NOT NULL,
    IletisimTel VARCHAR(15) NOT NULL,
    Bolge NVARCHAR(50) NOT NULL,
    AktifMi BIT NOT NULL DEFAULT 1
);
GO

-- Normalize ariza turleri ve SLA hedef sureleri
CREATE TABLE ArizaTurleri (
    ArizaTurID INT IDENTITY(1,1) PRIMARY KEY,
    TurAdi NVARCHAR(100) NOT NULL UNIQUE,
    Kategori NVARCHAR(30) NOT NULL,
    VarsayilanOncelik NVARCHAR(20) NOT NULL DEFAULT N'Normal',
    HedefCozumSaat INT NOT NULL DEFAULT 24,
    CONSTRAINT CHK_ArizaTurleri_Kategori CHECK (Kategori IN (N'İçme Suyu', N'Kanalizasyon', N'Sayaç', N'Yağmur Suyu')),
    CONSTRAINT CHK_ArizaTurleri_Oncelik CHECK (VarsayilanOncelik IN (N'Düşük', N'Normal', N'Yüksek', N'Acil')),
    CONSTRAINT CHK_ArizaTurleri_HedefSaat CHECK (HedefCozumSaat > 0)
);
GO

-- Ariza kayitlari ve takibi
CREATE TABLE Arizalar (
    ArizaID INT IDENTITY(1,1) PRIMARY KEY,
    AboneID INT NULL,
    ArizaTurID INT NOT NULL,
    Oncelik NVARCHAR(20) NOT NULL DEFAULT N'Normal',
    Aciklama NVARCHAR(500) NULL,
    Ilce NVARCHAR(50) NOT NULL,
    Adres NVARCHAR(250) NOT NULL,
    BildirimTarihi DATETIME NOT NULL DEFAULT GETDATE(),
    Durum NVARCHAR(20) NOT NULL DEFAULT N'Açık',
    AtananEkipID INT NULL,
    CozumTarihi DATETIME NULL,
    CONSTRAINT FK_Arizalar_Aboneler FOREIGN KEY (AboneID) REFERENCES Aboneler(AboneID),
    CONSTRAINT FK_Arizalar_ArizaTurleri FOREIGN KEY (ArizaTurID) REFERENCES ArizaTurleri(ArizaTurID),
    CONSTRAINT FK_Arizalar_Ekipler FOREIGN KEY (AtananEkipID) REFERENCES Ekipler(EkipID),
    CONSTRAINT CHK_Arizalar_Oncelik CHECK (Oncelik IN (N'Düşük', N'Normal', N'Yüksek', N'Acil')),
    CONSTRAINT CHK_Arizalar_Durum CHECK (Durum IN (N'Açık', N'İnceleniyor', N'Çözüldü', N'İptal')),
    CONSTRAINT CHK_Arizalar_Cozum CHECK (
        (Durum = N'Çözüldü' AND CozumTarihi IS NOT NULL AND CozumTarihi >= BildirimTarihi) OR
        (Durum <> N'Çözüldü' AND CozumTarihi IS NULL)
    )
);
GO

-- Saha ariza mudahale ve malzeme kayitlari
CREATE TABLE ArizaMudahaleleri (
    MudahaleID INT IDENTITY(1,1) PRIMARY KEY,
    ArizaID INT NOT NULL,
    EkipID INT NOT NULL,
    BaslangicTarihi DATETIME NOT NULL DEFAULT GETDATE(),
    BitisTarihi DATETIME NULL,
    YapilanIslem NVARCHAR(500) NOT NULL,
    KullanilanMalzeme NVARCHAR(300) NULL,
    Maliyet DECIMAL(10,2) NOT NULL DEFAULT 0,
    CONSTRAINT FK_ArizaMudahaleleri_Arizalar FOREIGN KEY (ArizaID) REFERENCES Arizalar(ArizaID),
    CONSTRAINT FK_ArizaMudahaleleri_Ekipler FOREIGN KEY (EkipID) REFERENCES Ekipler(EkipID),
    CONSTRAINT CHK_ArizaMudahaleleri_Tarih CHECK (BitisTarihi IS NULL OR BitisTarihi >= BaslangicTarihi),
    CONSTRAINT CHK_ArizaMudahaleleri_Maliyet CHECK (Maliyet >= 0)
);
GO

-- Periyodik altyapi ve kanalizasyon bakim planlari
CREATE TABLE BakimPlanlari (
    BakimID INT IDENTITY(1,1) PRIMARY KEY,
    Baslik NVARCHAR(120) NOT NULL,
    HatTuru NVARCHAR(30) NOT NULL,
    Ilce NVARCHAR(50) NOT NULL,
    Mahalle NVARCHAR(50) NULL,
    EkipID INT NOT NULL,
    PlanlananTarih DATE NOT NULL,
    TamamlanmaTarihi DATE NULL,
    Durum NVARCHAR(20) NOT NULL DEFAULT N'Planlandı',
    Notlar NVARCHAR(500) NULL,
    CONSTRAINT FK_BakimPlanlari_Ekipler FOREIGN KEY (EkipID) REFERENCES Ekipler(EkipID),
    CONSTRAINT CHK_BakimPlanlari_HatTuru CHECK (HatTuru IN (N'İçme Suyu Hattı', N'Kanalizasyon Hattı', N'Yağmur Suyu Hattı', N'Terfi Merkezi')),
    CONSTRAINT CHK_BakimPlanlari_Durum CHECK (Durum IN (N'Planlandı', N'Devam Ediyor', N'Tamamlandı', N'Ertelendi')),
    CONSTRAINT CHK_BakimPlanlari_Tamamlanma CHECK (
        (Durum = N'Tamamlandı' AND TamamlanmaTarihi IS NOT NULL) OR
        (Durum <> N'Tamamlandı' AND TamamlanmaTarihi IS NULL)
    )
);
GO

-- Benzersiz (Filtered) ve Performans Indeksleri
CREATE UNIQUE NONCLUSTERED INDEX UX_Aboneler_TCKN
    ON Aboneler(TCKN) WHERE TCKN IS NOT NULL;

CREATE UNIQUE NONCLUSTERED INDEX UX_Aboneler_VergiNo
    ON Aboneler(VergiNo) WHERE VergiNo IS NOT NULL;

CREATE NONCLUSTERED INDEX IX_Aboneler_TurID
    ON Aboneler(TurID);

CREATE NONCLUSTERED INDEX IX_Aboneler_Ilce_Mahalle
    ON Aboneler(Ilce, Mahalle);

CREATE NONCLUSTERED INDEX IX_Sayaclar_AboneID
    ON Sayaclar(AboneID);

CREATE NONCLUSTERED INDEX IX_Faturalar_SayacID_OdendiMi
    ON Faturalar(SayacID, OdendiMi);

CREATE NONCLUSTERED INDEX IX_Faturalar_Odenmemis_SonOdeme
    ON Faturalar(SonOdemeTarihi) WHERE OdendiMi = 0;

CREATE NONCLUSTERED INDEX IX_Odemeler_FaturaID
    ON Odemeler(FaturaID);

CREATE NONCLUSTERED INDEX IX_Odemeler_OdemeTarihi
    ON Odemeler(OdemeTarihi);

CREATE NONCLUSTERED INDEX IX_Arizalar_ArizaTurID
    ON Arizalar(ArizaTurID);

CREATE NONCLUSTERED INDEX IX_Arizalar_Durum_Oncelik
    ON Arizalar(Durum, Oncelik);

CREATE NONCLUSTERED INDEX IX_Arizalar_AtananEkipID
    ON Arizalar(AtananEkipID) WHERE AtananEkipID IS NOT NULL;

CREATE NONCLUSTERED INDEX IX_Arizalar_AboneID
    ON Arizalar(AboneID) WHERE AboneID IS NOT NULL;

CREATE NONCLUSTERED INDEX IX_ArizaMudahaleleri_ArizaID
    ON ArizaMudahaleleri(ArizaID);

CREATE NONCLUSTERED INDEX IX_ArizaMudahaleleri_EkipID
    ON ArizaMudahaleleri(EkipID);

CREATE NONCLUSTERED INDEX IX_BakimPlanlari_Durum_PlanlananTarih
    ON BakimPlanlari(Durum, PlanlananTarih);

CREATE NONCLUSTERED INDEX IX_BakimPlanlari_EkipID
    ON BakimPlanlari(EkipID);

CREATE NONCLUSTERED INDEX IX_TarifeGecmisi_TurID_Tarih
    ON TarifeGecmisi(TurID, DegisiklikTarihi DESC);
GO
