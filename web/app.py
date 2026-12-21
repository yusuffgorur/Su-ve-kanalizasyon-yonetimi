from pathlib import Path
from typing import Optional

import pyodbc
import uvicorn
from fastapi import FastAPI, HTTPException, Query
from fastapi.responses import FileResponse
from pydantic import BaseModel, Field

from db import (
    SQL_DATABASE,
    SQL_SERVER,
    execute_proc,
    extract_sql_error,
    fetch_all,
    fetch_one,
    get_connection,
)

BASE_DIR = Path(__file__).resolve().parent
DOCS_DIR = BASE_DIR.parent / "docs"

app = FastAPI(
    title="Su ve Kanalizasyon Yönetimi API",
    description="SQL Server (SuKanalizasyonDB) üzerinde çalışan belediye su, faturalandırma, arıza/SLA ve kanalizasyon bakım yönetim sistemi.",
    version="1.0.0",
)


# ============================================================================
# PYDANTIC REQUEST MODELS
# ============================================================================
class AboneOlusturReq(BaseModel):
    AboneTipi: str = Field(..., pattern="^(Bireysel|Kurumsal)$")
    Ad: Optional[str] = None
    Soyad: Optional[str] = None
    Unvan: Optional[str] = None
    TCKN: Optional[str] = None
    VergiNo: Optional[str] = None
    Telefon: Optional[str] = None
    Eposta: Optional[str] = None
    Adres: str
    Ilce: str
    Mahalle: str
    TurID: int
    SayacSeriNo: Optional[str] = None
    BaslangicEndeks: float = 0.0


class FaturaOlusturReq(BaseModel):
    SayacID: int
    Donem: str = Field(..., pattern=r"^\d{4}-(0[1-9]|1[0-2])$")
    SonEndeks: float
    VadeGun: int = 20


class OdemeAlReq(BaseModel):
    OdemeKanali: str
    MakbuzNo: Optional[str] = None


class ArizaAcReq(BaseModel):
    AboneID: Optional[int] = None
    ArizaTurID: int
    Ilce: str
    Adres: str
    Aciklama: Optional[str] = None
    OtomatikEkipAta: bool = True


class ArizaCozReq(BaseModel):
    EkipID: int
    YapilanIslem: str
    KullanilanMalzeme: Optional[str] = None
    Maliyet: float = 0.0


class BakimOlusturReq(BaseModel):
    Baslik: str
    HatTuru: str
    Ilce: str
    Mahalle: Optional[str] = None
    EkipID: int
    PlanlananTarih: str
    Notlar: Optional[str] = None


class BakimDurumReq(BaseModel):
    Durum: str


class TarifeGuncelleReq(BaseModel):
    BirimFiyat: float = Field(..., gt=0)
    AtikSuOrani: float = Field(..., ge=0, le=1)


# ============================================================================
# ROOT & HEALTH
# ============================================================================
@app.get("/", include_in_schema=False)
def serve_index():
    return FileResponse(str(DOCS_DIR / "index.html"))


@app.get("/styles.css", include_in_schema=False)
def serve_css():
    return FileResponse(str(DOCS_DIR / "styles.css"))


@app.get("/app.js", include_in_schema=False)
def serve_js():
    return FileResponse(str(DOCS_DIR / "app.js"))


@app.get("/demo-data.js", include_in_schema=False)
def serve_demo_data():
    return FileResponse(str(DOCS_DIR / "demo-data.js"))


@app.get("/api/health")
def health_check():
    try:
        info = fetch_one(
            """
            SELECT
                @@SERVERNAME AS ServerName,
                DB_NAME() AS DatabaseName,
                SERVERPROPERTY('ProductVersion') AS ProductVersion
            """
        )
        return {
            "status": "ok",
            "server": SQL_SERVER,
            "database": SQL_DATABASE,
            "info": info,
        }
    except Exception as exc:
        raise HTTPException(status_code=503, detail=extract_sql_error(exc))


# ============================================================================
# DASHBOARD
# ============================================================================
@app.get("/api/dashboard")
def get_dashboard():
    try:
        kpi = fetch_one(
            """
            SELECT
                (SELECT COUNT(*) FROM Aboneler WHERE Durum = 1) AS AktifAbone,
                (SELECT COUNT(*) FROM Sayaclar WHERE AktifMi = 1) AS AktifSayac,
                (SELECT ISNULL(SUM(TuketimM3), 0) FROM Faturalar) AS ToplamTuketimM3,
                (SELECT ISNULL(SUM(ToplamTutar), 0) FROM Faturalar) AS ToplamTahakkuk,
                (SELECT ISNULL(SUM(ToplamTutar), 0) FROM Faturalar WHERE OdendiMi = 1) AS TahsilEdilen,
                (SELECT ISNULL(SUM(OdenecekToplam), 0) FROM vw_OdenmemisGecikmisFaturalar) AS BekleyenToplamBorc,
                (SELECT COUNT(*) FROM vw_OdenmemisGecikmisFaturalar WHERE OdemeDurumu = N'Gecikmiş') AS GecikmisFaturaSayisi,
                (SELECT COUNT(*) FROM vw_AktifArizalar) AS AktifArizaSayisi,
                (SELECT COUNT(*) FROM vw_AktifArizalar WHERE SLADurumu = N'SLA Aşıldı') AS SLAAshanArizaSayisi,
                (SELECT COUNT(*) FROM BakimPlanlari WHERE Durum IN (N'Planlandı', N'Devam Ediyor')) AS AktifBakimSayisi
            """
        )

        ilce_ozet = fetch_all(
            """
            SELECT
                Ilce,
                SUM(ToplamTuketimM3) AS ToplamTuketimM3,
                SUM(ToplamTahakkuk) AS ToplamTahakkuk,
                SUM(TahsilEdilenTutar) AS TahsilEdilenTutar,
                SUM(BekleyenAlacak) AS BekleyenAlacak
            FROM vw_IlceBazliTuketimVeTahsilat
            GROUP BY Ilce
            ORDER BY ToplamTuketimM3 DESC
            """
        )

        donem_trend = fetch_all(
            """
            SELECT
                Donem,
                SUM(TuketimM3) AS ToplamTuketimM3,
                SUM(ToplamTutar) AS ToplamTahakkuk,
                SUM(CASE WHEN OdendiMi = 1 THEN ToplamTutar ELSE 0 END) AS TahsilEdilen
            FROM Faturalar
            GROUP BY Donem
            ORDER BY Donem ASC
            """
        )

        odeme_kanallari = fetch_all(
            """
            SELECT
                OdemeKanali,
                COUNT(*) AS IslemSayisi,
                SUM(OdemeTutari + GecikmeZammi) AS ToplamTahsilat
            FROM Odemeler
            GROUP BY OdemeKanali
            ORDER BY ToplamTahsilat DESC
            """
        )

        ariza_kategorileri = fetch_all(
            """
            SELECT
                t.Kategori,
                COUNT(DISTINCT ar.ArizaID) AS ArizaSayisi,
                ISNULL(SUM(m.Maliyet), 0) AS ToplamMaliyet
            FROM ArizaTurleri t
            LEFT JOIN Arizalar ar ON t.ArizaTurID = ar.ArizaTurID
            LEFT JOIN ArizaMudahaleleri m ON ar.ArizaID = m.ArizaID
            GROUP BY t.Kategori
            ORDER BY ToplamMaliyet DESC
            """
        )

        aktif_arizalar = fetch_all(
            """
            SELECT TOP 6 *
            FROM vw_AktifArizalar
            ORDER BY
                CASE Oncelik
                    WHEN N'Acil' THEN 1
                    WHEN N'Yüksek' THEN 2
                    WHEN N'Normal' THEN 3
                    ELSE 4
                END,
                BildirimTarihi ASC
            """
        )

        gecikmis_faturalar = fetch_all(
            """
            SELECT TOP 6 *
            FROM vw_OdenmemisGecikmisFaturalar
            WHERE OdemeDurumu = N'Gecikmiş'
            ORDER BY GecikmeGunu DESC, OdenecekToplam DESC
            """
        )

        return {
            "kpi": kpi,
            "ilce_ozet": ilce_ozet,
            "donem_trend": donem_trend,
            "odeme_kanallari": odeme_kanallari,
            "ariza_kategorileri": ariza_kategorileri,
            "aktif_arizalar": aktif_arizalar,
            "gecikmis_faturalar": gecikmis_faturalar,
        }
    except Exception as exc:
        raise HTTPException(status_code=500, detail=extract_sql_error(exc))


# ============================================================================
# ABONELER & SAYACLAR
# ============================================================================
@app.get("/api/aboneler")
def list_aboneler(
    ilce: Optional[str] = Query(None),
    tip: Optional[str] = Query(None),
    q: Optional[str] = Query(None),
):
    clauses = ["1 = 1"]
    params = []
    if ilce:
        clauses.append("a.Ilce = ?")
        params.append(ilce)
    if tip:
        clauses.append("a.AboneTipi = ?")
        params.append(tip)
    if q:
        clauses.append(
            "(a.Ad LIKE ? OR a.Soyad LIKE ? OR a.Unvan LIKE ? OR a.TCKN LIKE ? OR a.VergiNo LIKE ? OR a.Mahalle LIKE ?)"
        )
        like_q = f"%{q}%"
        params.extend([like_q] * 6)

    sql = f"""
        SELECT
            a.AboneID,
            a.AboneTipi,
            CASE
                WHEN a.AboneTipi = N'Kurumsal' THEN a.Unvan
                ELSE CONCAT(a.Ad, N' ', a.Soyad)
            END AS AboneAdi,
            a.Ad,
            a.Soyad,
            a.Unvan,
            ISNULL(a.TCKN, a.VergiNo) AS KimlikNo,
            a.Telefon,
            a.Eposta,
            a.Ilce,
            a.Mahalle,
            a.Adres,
            at.TurAdi AS AboneTuru,
            at.BirimFiyat,
            a.KayitTarihi,
            a.Durum,
            (SELECT COUNT(*) FROM Sayaclar s WHERE s.AboneID = a.AboneID AND s.AktifMi = 1) AS AktifSayacSayisi,
            dbo.fn_AboneToplamBorc(a.AboneID) AS GuncelToplamBorc
        FROM Aboneler a
        INNER JOIN AboneTurleri at ON a.TurID = at.TurID
        WHERE {' AND '.join(clauses)}
        ORDER BY a.AboneID DESC
    """
    try:
        return fetch_all(sql, params)
    except Exception as exc:
        raise HTTPException(status_code=500, detail=extract_sql_error(exc))


@app.get("/api/aboneler/{abone_id}/gecmis")
def get_abone_gecmis(abone_id: int):
    try:
        abone = fetch_one(
            """
            SELECT
                a.AboneID,
                a.AboneTipi,
                CASE WHEN a.AboneTipi = N'Kurumsal' THEN a.Unvan ELSE CONCAT(a.Ad, N' ', a.Soyad) END AS AboneAdi,
                at.TurAdi AS AboneTuru,
                a.Ilce,
                a.Mahalle,
                a.Adres,
                a.Telefon,
                dbo.fn_AboneToplamBorc(a.AboneID) AS GuncelToplamBorc
            FROM Aboneler a
            INNER JOIN AboneTurleri at ON a.TurID = at.TurID
            WHERE a.AboneID = ?
            """,
            (abone_id,),
        )
        if not abone:
            raise HTTPException(status_code=404, detail="Abone bulunamadı.")

        faturalar = fetch_all(
            "SELECT * FROM dbo.fn_AboneFaturaGecmisi(?) ORDER BY Donem DESC, FaturaID DESC",
            (abone_id,),
        )
        sayaclar = fetch_all(
            "SELECT SayacID, SeriNo, MontajTarihi, SonOkumaTarihi, SonEndeks, AktifMi FROM Sayaclar WHERE AboneID = ? ORDER BY AktifMi DESC, SayacID DESC",
            (abone_id,),
        )
        return {"abone": abone, "sayaclar": sayaclar, "faturalar": faturalar}
    except HTTPException:
        raise
    except Exception as exc:
        raise HTTPException(status_code=500, detail=extract_sql_error(exc))


@app.post("/api/aboneler", status_code=201)
def create_abone(req: AboneOlusturReq):
    try:
        with get_connection() as conn:
            cursor = conn.cursor()
            cursor.execute("SET ANSI_NULLS ON; SET QUOTED_IDENTIFIER ON;")
            cursor.execute(
                """
                INSERT INTO Aboneler (
                    AboneTipi, Ad, Soyad, Unvan, TCKN, VergiNo,
                    Telefon, Eposta, Adres, Ilce, Mahalle, TurID
                )
                OUTPUT INSERTED.AboneID
                VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
                """,
                (
                    req.AboneTipi,
                    req.Ad or None,
                    req.Soyad or None,
                    req.Unvan or None,
                    req.TCKN or None,
                    req.VergiNo or None,
                    req.Telefon or None,
                    req.Eposta or None,
                    req.Adres,
                    req.Ilce,
                    req.Mahalle,
                    req.TurID,
                ),
            )
            abone_id = int(cursor.fetchone()[0])

            sayac_id = None
            if req.SayacSeriNo and req.SayacSeriNo.strip():
                cursor.execute(
                    """
                    INSERT INTO Sayaclar (SeriNo, AboneID, MontajTarihi, SonEndeks, AktifMi)
                    OUTPUT INSERTED.SayacID
                    VALUES (?, ?, CAST(GETDATE() AS DATE), ?, 1)
                    """,
                    (req.SayacSeriNo.strip(), abone_id, req.BaslangicEndeks),
                )
                sayac_id = int(cursor.fetchone()[0])

            conn.commit()
            return {
                "message": "Abone başarıyla kaydedildi.",
                "AboneID": abone_id,
                "SayacID": sayac_id,
            }
    except pyodbc.Error as exc:
        raise HTTPException(status_code=400, detail=extract_sql_error(exc))


@app.get("/api/sayaclar")
def list_sayaclar(aktif: Optional[bool] = Query(None)):
    where = "WHERE s.AktifMi = 1 AND a.Durum = 1" if aktif else ""
    sql = f"""
        SELECT
            s.SayacID,
            s.SeriNo,
            s.AboneID,
            CASE WHEN a.AboneTipi = N'Kurumsal' THEN a.Unvan ELSE CONCAT(a.Ad, N' ', a.Soyad) END AS AboneAdi,
            at.TurAdi AS AboneTuru,
            at.BirimFiyat,
            at.AtikSuOrani,
            a.Ilce,
            s.MontajTarihi,
            s.SonOkumaTarihi,
            s.SonEndeks,
            s.AktifMi
        FROM Sayaclar s
        INNER JOIN Aboneler a ON s.AboneID = a.AboneID
        INNER JOIN AboneTurleri at ON a.TurID = at.TurID
        {where}
        ORDER BY s.AktifMi DESC, s.SayacID DESC
    """
    try:
        return fetch_all(sql)
    except Exception as exc:
        raise HTTPException(status_code=500, detail=extract_sql_error(exc))


# ============================================================================
# FATURALAR & TAHSILAT (SP + UDF + TRIGGER)
# ============================================================================
@app.get("/api/faturalar")
def list_faturalar(
    donem: Optional[str] = Query(None),
    durum: Optional[str] = Query(None),
    ilce: Optional[str] = Query(None),
):
    clauses = ["1 = 1"]
    params = []
    if donem:
        clauses.append("v.Donem = ?")
        params.append(donem)
    if ilce:
        clauses.append("v.Ilce = ?")
        params.append(ilce)
    if durum == "odendi":
        clauses.append("v.OdendiMi = 1")
    elif durum == "odenmemis":
        clauses.append("v.OdendiMi = 0")
    elif durum == "gecikmis":
        clauses.append("v.OdendiMi = 0 AND CAST(GETDATE() AS DATE) > v.SonOdemeTarihi")

    sql = f"""
        SELECT
            v.*,
            CASE
                WHEN v.OdendiMi = 1 THEN 0
                WHEN CAST(GETDATE() AS DATE) > v.SonOdemeTarihi
                    THEN DATEDIFF(DAY, v.SonOdemeTarihi, CAST(GETDATE() AS DATE))
                ELSE 0
            END AS GecikmeGunu,
            CASE
                WHEN v.OdendiMi = 1 THEN ISNULL(o.GecikmeZammi, 0.00)
                ELSE dbo.fn_GecikmeZammiHesapla(v.ToplamTutar, v.SonOdemeTarihi, CAST(GETDATE() AS DATE), 0.0010)
            END AS GecikmeZammi,
            CASE
                WHEN v.OdendiMi = 1 THEN v.ToplamTutar + ISNULL(o.GecikmeZammi, 0.00)
                ELSE v.ToplamTutar + dbo.fn_GecikmeZammiHesapla(v.ToplamTutar, v.SonOdemeTarihi, CAST(GETDATE() AS DATE), 0.0010)
            END AS GenelToplam,
            o.OdemeKanali,
            o.MakbuzNo
        FROM vw_AboneFaturaOzeti v
        LEFT JOIN Odemeler o ON v.FaturaID = o.FaturaID
        WHERE {' AND '.join(clauses)}
        ORDER BY v.Donem DESC, v.FaturaID DESC
    """
    try:
        return fetch_all(sql, params)
    except Exception as exc:
        raise HTTPException(status_code=500, detail=extract_sql_error(exc))


@app.post("/api/faturalar", status_code=201)
def create_fatura(req: FaturaOlusturReq):
    try:
        rows, _ = execute_proc(
            "EXEC sp_FaturaOlustur @SayacID=?, @Donem=?, @SonEndeks=?, @VadeGun=?",
            (req.SayacID, req.Donem, req.SonEndeks, req.VadeGun),
        )
        return {
            "message": "Fatura başarıyla oluşturuldu ve sayaç son endeksi güncellendi.",
            "fatura": rows[0] if rows else None,
        }
    except pyodbc.Error as exc:
        raise HTTPException(status_code=400, detail=extract_sql_error(exc))


@app.post("/api/faturalar/{fatura_id}/odeme")
def pay_fatura(fatura_id: int, req: OdemeAlReq):
    from datetime import datetime

    makbuz = (
        req.MakbuzNo.strip()
        if req.MakbuzNo and req.MakbuzNo.strip()
        else f"MKB-{datetime.now().strftime('%Y%m%d%H%M%S')}-{fatura_id}"
    )
    try:
        rows, _ = execute_proc(
            "EXEC sp_FaturaOdemeAl @FaturaID=?, @OdemeKanali=?, @MakbuzNo=?",
            (fatura_id, req.OdemeKanali, makbuz),
        )
        return {
            "message": "Tahsilat başarıyla alındı ve fatura kapatıldı.",
            "odeme": rows[0] if rows else None,
        }
    except pyodbc.Error as exc:
        raise HTTPException(status_code=400, detail=extract_sql_error(exc))


@app.get("/api/odemeler")
def list_odemeler():
    try:
        return fetch_all(
            """
            SELECT
                o.OdemeID,
                o.MakbuzNo,
                o.FaturaID,
                f.Donem,
                CASE WHEN a.AboneTipi = N'Kurumsal' THEN a.Unvan ELSE CONCAT(a.Ad, N' ', a.Soyad) END AS AboneAdi,
                a.Ilce,
                o.OdemeTutari,
                o.GecikmeZammi,
                (o.OdemeTutari + o.GecikmeZammi) AS ToplamTahsilat,
                o.OdemeKanali,
                o.OdemeTarihi
            FROM Odemeler o
            INNER JOIN Faturalar f ON o.FaturaID = f.FaturaID
            INNER JOIN Sayaclar s ON f.SayacID = s.SayacID
            INNER JOIN Aboneler a ON s.AboneID = a.AboneID
            ORDER BY o.OdemeTarihi DESC, o.OdemeID DESC
            """
        )
    except Exception as exc:
        raise HTTPException(status_code=500, detail=extract_sql_error(exc))


# ============================================================================
# ARIZALAR, SLA & EKIPLER
# ============================================================================
@app.get("/api/ariza-turleri")
def list_ariza_turleri():
    try:
        return fetch_all("SELECT * FROM ArizaTurleri ORDER BY Kategori, TurAdi")
    except Exception as exc:
        raise HTTPException(status_code=500, detail=extract_sql_error(exc))


@app.get("/api/arizalar")
def list_arizalar(durum: Optional[str] = Query(None)):
    clauses = ["1 = 1"]
    params = []
    if durum:
        clauses.append("ar.Durum = ?")
        params.append(durum)

    sql = f"""
        SELECT
            ar.ArizaID,
            t.Kategori,
            t.TurAdi AS ArizaTuru,
            t.HedefCozumSaat,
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
            ar.AtananEkipID,
            ISNULL(e.EkipAdi, N'Ekip Atanmadı') AS AtananEkip,
            ar.BildirimTarihi,
            ar.CozumTarihi,
            CASE
                WHEN ar.Durum IN (N'Açık', N'İnceleniyor')
                    THEN DATEDIFF(HOUR, ar.BildirimTarihi, GETDATE())
                WHEN ar.Durum = N'Çözüldü'
                    THEN DATEDIFF(HOUR, ar.BildirimTarihi, ar.CozumTarihi)
                ELSE 0
            END AS GecenSaat,
            CASE
                WHEN ar.Durum = N'İptal' THEN N'İptal'
                WHEN ar.Durum = N'Çözüldü' AND DATEDIFF(HOUR, ar.BildirimTarihi, ar.CozumTarihi) <= t.HedefCozumSaat THEN N'SLA İçinde Çözüldü'
                WHEN ar.Durum = N'Çözüldü' THEN N'SLA Aşılarak Çözüldü'
                WHEN DATEDIFF(HOUR, ar.BildirimTarihi, GETDATE()) > t.HedefCozumSaat THEN N'SLA Aşıldı'
                ELSE N'SLA İçinde'
            END AS SLADurumu,
            ISNULL(m.ToplamMaliyet, 0.00) AS ToplamMaliyet,
            ISNULL(m.MudahaleSayisi, 0) AS MudahaleSayisi
        FROM Arizalar ar
        INNER JOIN ArizaTurleri t ON ar.ArizaTurID = t.ArizaTurID
        LEFT JOIN Aboneler a ON ar.AboneID = a.AboneID
        LEFT JOIN Ekipler e ON ar.AtananEkipID = e.EkipID
        LEFT JOIN (
            SELECT ArizaID, COUNT(*) AS MudahaleSayisi, SUM(Maliyet) AS ToplamMaliyet
            FROM ArizaMudahaleleri
            GROUP BY ArizaID
        ) m ON ar.ArizaID = m.ArizaID
        WHERE {' AND '.join(clauses)}
        ORDER BY
            CASE ar.Durum
                WHEN N'Açık' THEN 1
                WHEN N'İnceleniyor' THEN 2
                WHEN N'Çözüldü' THEN 3
                ELSE 4
            END,
            ar.BildirimTarihi DESC
    """
    try:
        return fetch_all(sql, params)
    except Exception as exc:
        raise HTTPException(status_code=500, detail=extract_sql_error(exc))


@app.post("/api/arizalar", status_code=201)
def create_ariza(req: ArizaAcReq):
    try:
        rows, _ = execute_proc(
            "EXEC sp_ArizaKaydiAc @AboneID=?, @ArizaTurID=?, @Ilce=?, @Adres=?, @Aciklama=?, @OtomatikEkipAta=?",
            (
                req.AboneID,
                req.ArizaTurID,
                req.Ilce,
                req.Adres,
                req.Aciklama,
                1 if req.OtomatikEkipAta else 0,
            ),
        )
        return {
            "message": "Arıza kaydı açıldı ve bölge ekibi atandı.",
            "ariza": rows[0] if rows else None,
        }
    except pyodbc.Error as exc:
        raise HTTPException(status_code=400, detail=extract_sql_error(exc))


@app.post("/api/arizalar/{ariza_id}/coz")
def resolve_ariza(ariza_id: int, req: ArizaCozReq):
    try:
        rows, _ = execute_proc(
            "EXEC sp_ArizaCoz @ArizaID=?, @EkipID=?, @YapilanIslem=?, @KullanilanMalzeme=?, @Maliyet=?",
            (
                ariza_id,
                req.EkipID,
                req.YapilanIslem,
                req.KullanilanMalzeme,
                req.Maliyet,
            ),
        )
        return {
            "message": "Müdahale kaydedildi ve arıza çözüldü olarak kapatıldı.",
            "sonuc": rows[0] if rows else None,
        }
    except pyodbc.Error as exc:
        raise HTTPException(status_code=400, detail=extract_sql_error(exc))


@app.get("/api/ekipler")
def list_ekipler():
    try:
        return fetch_all("SELECT * FROM vw_EkipPerformansOzeti ORDER BY EkipID ASC")
    except Exception as exc:
        raise HTTPException(status_code=500, detail=extract_sql_error(exc))


# ============================================================================
# BAKIM PLANLARI
# ============================================================================
@app.get("/api/bakim")
def list_bakim():
    try:
        return fetch_all(
            """
            SELECT
                b.BakimID,
                b.Baslik,
                b.HatTuru,
                b.Ilce,
                b.Mahalle,
                b.EkipID,
                e.EkipAdi,
                b.PlanlananTarih,
                b.TamamlanmaTarihi,
                b.Durum,
                b.Notlar
            FROM BakimPlanlari b
            INNER JOIN Ekipler e ON b.EkipID = e.EkipID
            ORDER BY
                CASE b.Durum
                    WHEN N'Devam Ediyor' THEN 1
                    WHEN N'Planlandı' THEN 2
                    WHEN N'Ertelendi' THEN 3
                    ELSE 4
                END,
                b.PlanlananTarih ASC
            """
        )
    except Exception as exc:
        raise HTTPException(status_code=500, detail=extract_sql_error(exc))


@app.post("/api/bakim", status_code=201)
def create_bakim(req: BakimOlusturReq):
    try:
        rows, _ = execute_proc(
            """
            INSERT INTO BakimPlanlari (Baslik, HatTuru, Ilce, Mahalle, EkipID, PlanlananTarih, Durum, Notlar)
            OUTPUT INSERTED.BakimID
            VALUES (?, ?, ?, ?, ?, ?, N'Planlandı', ?)
            """,
            (
                req.Baslik,
                req.HatTuru,
                req.Ilce,
                req.Mahalle,
                req.EkipID,
                req.PlanlananTarih,
                req.Notlar,
            ),
        )
        return {
            "message": "Bakım planı oluşturuldu.",
            "BakimID": rows[0]["BakimID"] if rows else None,
        }
    except pyodbc.Error as exc:
        raise HTTPException(status_code=400, detail=extract_sql_error(exc))


@app.patch("/api/bakim/{bakim_id}/durum")
def update_bakim_durum(bakim_id: int, req: BakimDurumReq):
    try:
        if req.Durum == "Tamamlandı":
            _, affected = execute_proc(
                "UPDATE BakimPlanlari SET Durum = N'Tamamlandı', TamamlanmaTarihi = CAST(GETDATE() AS DATE) WHERE BakimID = ?",
                (bakim_id,),
            )
        else:
            _, affected = execute_proc(
                "UPDATE BakimPlanlari SET Durum = ?, TamamlanmaTarihi = NULL WHERE BakimID = ?",
                (req.Durum, bakim_id),
            )
        if affected == 0:
            raise HTTPException(status_code=404, detail="Bakım planı bulunamadı.")
        return {"message": f"Bakım durumu '{req.Durum}' olarak güncellendi."}
    except HTTPException:
        raise
    except pyodbc.Error as exc:
        raise HTTPException(status_code=400, detail=extract_sql_error(exc))


# ============================================================================
# TARIFELER & AUDIT LOG (trg_AboneTurleri_TarifeLog)
# ============================================================================
@app.get("/api/tarifeler")
def list_tarifeler():
    try:
        return fetch_all("SELECT TurID, TurAdi, BirimFiyat, AtikSuOrani FROM AboneTurleri ORDER BY TurID ASC")
    except Exception as exc:
        raise HTTPException(status_code=500, detail=extract_sql_error(exc))


@app.put("/api/tarifeler/{tur_id}")
def update_tarife(tur_id: int, req: TarifeGuncelleReq):
    try:
        _, affected = execute_proc(
            "UPDATE AboneTurleri SET BirimFiyat = ?, AtikSuOrani = ? WHERE TurID = ?",
            (req.BirimFiyat, req.AtikSuOrani, tur_id),
        )
        if affected == 0:
            raise HTTPException(status_code=404, detail="Abone türü bulunamadı.")
        return {
            "message": "Tarife güncellendi ve TarifeGecmisi audit log kaydı trigger tarafından oluşturuldu."
        }
    except HTTPException:
        raise
    except pyodbc.Error as exc:
        raise HTTPException(status_code=400, detail=extract_sql_error(exc))


@app.get("/api/tarife-gecmisi")
def list_tarife_gecmisi():
    try:
        return fetch_all(
            """
            SELECT
                tg.LogID,
                at.TurAdi AS AboneTuru,
                tg.EskiBirimFiyat,
                tg.YeniBirimFiyat,
                tg.EskiAtikSuOrani,
                tg.YeniAtikSuOrani,
                CAST(((tg.YeniBirimFiyat - tg.EskiBirimFiyat) * 100.0) / tg.EskiBirimFiyat AS DECIMAL(6,2)) AS DegisimYuzde,
                tg.DegistirenKullanici,
                tg.DegisiklikTarihi,
                tg.Aciklama
            FROM TarifeGecmisi tg
            INNER JOIN AboneTurleri at ON tg.TurID = at.TurID
            ORDER BY tg.DegisiklikTarihi DESC, tg.LogID DESC
            """
        )
    except Exception as exc:
        raise HTTPException(status_code=500, detail=extract_sql_error(exc))


if __name__ == "__main__":
    uvicorn.run("app:app", host="127.0.0.1", port=8000, reload=False)
