USE SuKanalizasyonDB;
GO

SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

-- ============================================================================
-- 1. VERITABANI ROLLERININ OLUSTURULMASI (En Az Yetki Prensibi - Least Privilege)
-- ============================================================================
IF DATABASE_PRINCIPAL_ID(N'rl_VeznePersoneli') IS NULL
    CREATE ROLE rl_VeznePersoneli;

IF DATABASE_PRINCIPAL_ID(N'rl_SahaEkibi') IS NULL
    CREATE ROLE rl_SahaEkibi;

IF DATABASE_PRINCIPAL_ID(N'rl_RaporlamaUzmani') IS NULL
    CREATE ROLE rl_RaporlamaUzmani;

IF DATABASE_PRINCIPAL_ID(N'rl_SistemYoneticisi') IS NULL
    CREATE ROLE rl_SistemYoneticisi;
GO

-- ============================================================================
-- 2. VEZNE PERSONELI YETKILERI
-- Fatura goruntuleyebilir ve tahsilat alabilir; fatura/odeme silemez, tarife degistiremez
-- ============================================================================
GRANT SELECT ON dbo.Aboneler TO rl_VeznePersoneli;
GRANT SELECT ON dbo.AboneTurleri TO rl_VeznePersoneli;
GRANT SELECT ON dbo.Sayaclar TO rl_VeznePersoneli;
GRANT SELECT ON dbo.Faturalar TO rl_VeznePersoneli;
GRANT SELECT ON dbo.Odemeler TO rl_VeznePersoneli;
GRANT SELECT ON dbo.vw_AboneFaturaOzeti TO rl_VeznePersoneli;
GRANT SELECT ON dbo.vw_OdenmemisGecikmisFaturalar TO rl_VeznePersoneli;
GRANT SELECT ON dbo.fn_AboneFaturaGecmisi TO rl_VeznePersoneli;
GRANT EXECUTE ON dbo.fn_GecikmeZammiHesapla TO rl_VeznePersoneli;
GRANT EXECUTE ON dbo.fn_AboneToplamBorc TO rl_VeznePersoneli;
GRANT EXECUTE ON dbo.sp_FaturaOdemeAl TO rl_VeznePersoneli;

DENY DELETE ON dbo.Faturalar TO rl_VeznePersoneli;
DENY DELETE ON dbo.Odemeler TO rl_VeznePersoneli;
DENY INSERT, UPDATE, DELETE ON dbo.AboneTurleri TO rl_VeznePersoneli;
GO

-- ============================================================================
-- 3. SAHA EKIBI YETKILERI
-- Ariza ve bakim kayitlarini gorebilir/cozebilir; fatura ve odeme kayitlarina erisemez
-- ============================================================================
GRANT SELECT ON dbo.Arizalar TO rl_SahaEkibi;
GRANT SELECT ON dbo.ArizaTurleri TO rl_SahaEkibi;
GRANT SELECT, INSERT, UPDATE ON dbo.ArizaMudahaleleri TO rl_SahaEkibi;
GRANT SELECT, UPDATE ON dbo.BakimPlanlari TO rl_SahaEkibi;
GRANT SELECT ON dbo.Ekipler TO rl_SahaEkibi;
GRANT SELECT ON dbo.vw_AktifArizalar TO rl_SahaEkibi;
GRANT EXECUTE ON dbo.sp_ArizaCoz TO rl_SahaEkibi;

DENY SELECT, INSERT, UPDATE, DELETE ON dbo.Faturalar TO rl_SahaEkibi;
DENY SELECT, INSERT, UPDATE, DELETE ON dbo.Odemeler TO rl_SahaEkibi;
DENY DELETE ON dbo.Arizalar TO rl_SahaEkibi;
GO

-- ============================================================================
-- 4. RAPORLAMA UZMANI YETKILERI (Salt Okunur / Read-Only)
-- ============================================================================
GRANT SELECT ON dbo.vw_AboneFaturaOzeti TO rl_RaporlamaUzmani;
GRANT SELECT ON dbo.vw_OdenmemisGecikmisFaturalar TO rl_RaporlamaUzmani;
GRANT SELECT ON dbo.vw_IlceBazliTuketimVeTahsilat TO rl_RaporlamaUzmani;
GRANT SELECT ON dbo.vw_AktifArizalar TO rl_RaporlamaUzmani;
GRANT SELECT ON dbo.vw_EkipPerformansOzeti TO rl_RaporlamaUzmani;
GRANT SELECT ON dbo.TarifeGecmisi TO rl_RaporlamaUzmani;
GRANT SELECT ON dbo.fn_AboneFaturaGecmisi TO rl_RaporlamaUzmani;
GRANT SELECT ON dbo.fn_DonemTahsilatOzeti TO rl_RaporlamaUzmani;
GRANT EXECUTE ON dbo.fn_AboneToplamBorc TO rl_RaporlamaUzmani;

DENY INSERT, UPDATE, DELETE ON SCHEMA::dbo TO rl_RaporlamaUzmani;
GO

-- ============================================================================
-- 5. SISTEM YONETICISI YETKILERI
-- ============================================================================
GRANT SELECT, INSERT, UPDATE ON SCHEMA::dbo TO rl_SistemYoneticisi;
GRANT EXECUTE ON SCHEMA::dbo TO rl_SistemYoneticisi;
-- Denetim kayitlarinin silinmesini/degistirilmesini yoneticide bile engelle
DENY UPDATE, DELETE ON dbo.TarifeGecmisi TO rl_SistemYoneticisi;
GO

-- ============================================================================
-- 6. YEDEKLEME (BACKUP) ORNEGI (Ortam dizinine gore yorumu kaldirip calistirin)
-- ============================================================================
/*
BACKUP DATABASE SuKanalizasyonDB
TO DISK = N'C:\SQLBackups\SuKanalizasyonDB_Full.bak'
WITH
    FORMAT,
    INIT,
    CHECKSUM,
    STATS = 10,
    NAME = N'SuKanalizasyonDB Tam Yedek';
*/
GO
