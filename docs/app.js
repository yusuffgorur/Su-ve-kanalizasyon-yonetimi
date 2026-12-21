const state = {
  mode: "detecting", // "live" (FastAPI + SQL Server) | "demo" (GitHub Pages in-browser)
  activeTab: "dashboard",
  tarifeler: [],
  arizaTurleri: [],
  ekipler: [],
  sayaclar: [],
  aboneler: [],
};

const TAB_META = {
  dashboard: {
    title: "Genel Bakış",
    sub: "Kayseri su tüketimi, tahsilat performansı ve altyapı arıza özet göstergeleri",
    action: { label: "+ Fatura Kes", fn: () => openFaturaModal() },
  },
  aboneler: {
    title: "Aboneler & Sayaçlar",
    sub: "Bireysel ve kurumsal abone kayıtları, sayaç bilgileri ve anlık borç sorgulama",
    action: { label: "+ Yeni Abone", fn: () => openAboneModal() },
  },
  faturalar: {
    title: "Faturalar & Tahsilat",
    sub: "Çok dönemli su/atık su faturaları, gecikme zammı hesabı ve tahsilat işlemleri",
    action: { label: "+ Fatura Kes", fn: () => openFaturaModal() },
  },
  arizalar: {
    title: "Arıza & SLA Takibi",
    sub: "Şebeke ve kanalizasyon arıza bildirimleri, otomatik ekip atama ve çözüm kaydı",
    action: { label: "+ Arıza Bildir", fn: () => openArizaModal() },
  },
  bakim: {
    title: "Altyapı & Bakım Planları",
    sub: "Periyodik içme suyu, kanalizasyon, yağmur suyu ve terfi merkezi bakımları",
    action: { label: "+ Bakım Planı", fn: () => openBakimModal() },
  },
  ekipler: {
    title: "Ekipler & Performans",
    sub: "İlçe bazlı saha ekipleri, çözüm süreleri ve müdahale maliyetleri",
    action: { label: "+ Arıza Bildir", fn: () => openArizaModal() },
  },
  tarifeler: {
    title: "Tarifeler & Denetim (Audit Log)",
    sub: "Su/atık su birim fiyat yönetimi ve otomatik trigger denetim kayıtları",
    action: { label: "↻ Logları Yenile", fn: () => loadTarifeler() },
  },
};

const ILCELER = ["Melikgazi", "Kocasinan", "Talas", "İncesu", "Hacılar", "Develi"];
const DEMO_STORAGE_KEY = "sukanal_demo_db_v1";

// ============================================================================
// IN-BROWSER DEMO ENGINE (Mirrors SQL Server Views, UDFs, SPs & Triggers)
// ============================================================================
const DemoDB = {
  db: null,

  init() {
    const saved = localStorage.getItem(DEMO_STORAGE_KEY);
    if (saved) {
      try {
        this.db = JSON.parse(saved);
        return;
      } catch (_) {}
    }
    this.db = JSON.parse(JSON.stringify(window.SUKANAL_SEED_DATA));
    this.save();
  },

  reset() {
    this.db = JSON.parse(JSON.stringify(window.SUKANAL_SEED_DATA));
    this.save();
  },

  save() {
    try {
      localStorage.setItem(DEMO_STORAGE_KEY, JSON.stringify(this.db));
    } catch (_) {}
  },

  todayStr() {
    const d = new Date();
    return d.toISOString().slice(0, 10);
  },

  nowStr() {
    const d = new Date();
    const pad = (n) => String(n).padStart(2, "0");
    return `${d.getFullYear()}-${pad(d.getMonth() + 1)}-${pad(d.getDate())} ${pad(d.getHours())}:${pad(d.getMinutes())}`;
  },

  daysDiff(fromYmd, toYmd) {
    const a = new Date(fromYmd + "T00:00:00");
    const b = new Date(toYmd + "T00:00:00");
    return Math.floor((b - a) / 86400000);
  },

  hoursDiff(fromStr, toStr) {
    const a = new Date(fromStr.replace(" ", "T"));
    const b = new Date(toStr.replace(" ", "T"));
    return Math.max(0, Math.floor((b - a) / 3600000));
  },

  minutesDiff(fromStr, toStr) {
    const a = new Date(fromStr.replace(" ", "T"));
    const b = new Date(toStr.replace(" ", "T"));
    return Math.max(0, Math.floor((b - a) / 60000));
  },

  round2(n) {
    return Math.round((Number(n) + Number.EPSILON) * 100) / 100;
  },

  aboneAdi(a) {
    return a.AboneTipi === "Kurumsal" ? a.Unvan : `${a.Ad || ""} ${a.Soyad || ""}`.trim();
  },

  // Mirrors dbo.fn_GecikmeZammiHesapla
  fnGecikmeZammi(anapara, sonOdemeTarihi, refDate, gunlukOran = 0.001) {
    const gun = this.daysDiff(sonOdemeTarihi, refDate);
    return gun > 0 ? this.round2(anapara * gunlukOran * gun) : 0;
  },

  // Mirrors dbo.fn_AboneToplamBorc
  fnAboneToplamBorc(aboneId) {
    const today = this.todayStr();
    const sayacIds = new Set(this.db.sayaclar.filter((s) => s.AboneID === aboneId).map((s) => s.SayacID));
    let sum = 0;
    for (const f of this.db.faturalar) {
      if (!f.OdendiMi && sayacIds.has(f.SayacID)) {
        sum += f.ToplamTutar + this.fnGecikmeZammi(f.ToplamTutar, f.SonOdemeTarihi, today);
      }
    }
    return this.round2(sum);
  },

  nextId(list, key) {
    return list.reduce((m, r) => Math.max(m, Number(r[key] || 0)), 0) + 1;
  },

  handle(url, options = {}) {
    if (!this.db) this.init();
    const method = (options.method || "GET").toUpperCase();
    const u = new URL(url, "http://demo.local");
    const path = u.pathname;
    const qs = u.searchParams;
    const body = options.body ? JSON.parse(options.body) : null;
    const today = this.todayStr();
    const now = this.nowStr();

    const turMap = new Map(this.db.aboneTurleri.map((t) => [t.TurID, t]));
    const aboneMap = new Map(this.db.aboneler.map((a) => [a.AboneID, a]));
    const sayacMap = new Map(this.db.sayaclar.map((s) => [s.SayacID, s]));
    const ekipMap = new Map(this.db.ekipler.map((e) => [e.EkipID, e]));
    const arizaTurMap = new Map(this.db.arizaTurleri.map((t) => [t.ArizaTurID, t]));

    const buildFaturalar = () =>
      this.db.faturalar.map((f) => {
        const s = sayacMap.get(f.SayacID);
        const a = aboneMap.get(s.AboneID);
        const t = turMap.get(a.TurID);
        const odeme = this.db.odemeler.find((o) => o.FaturaID === f.FaturaID);
        const gecikmeGunu = !f.OdendiMi && today > f.SonOdemeTarihi ? this.daysDiff(f.SonOdemeTarihi, today) : 0;
        const gecikmeZammi = f.OdendiMi
          ? odeme ? odeme.GecikmeZammi : 0
          : this.fnGecikmeZammi(f.ToplamTutar, f.SonOdemeTarihi, today);
        return {
          ...f,
          AboneID: a.AboneID,
          AboneTipi: a.AboneTipi,
          AboneAdi: this.aboneAdi(a),
          AboneTuru: t.TurAdi,
          Ilce: a.Ilce,
          Mahalle: a.Mahalle,
          Telefon: a.Telefon,
          Eposta: a.Eposta,
          SayacSeriNo: s.SeriNo,
          AnaparaTutar: f.ToplamTutar,
          GecikmeGunu: gecikmeGunu,
          GecikmeZammi: gecikmeZammi,
          GenelToplam: this.round2(f.ToplamTutar + gecikmeZammi),
          OdenecekToplam: this.round2(f.ToplamTutar + gecikmeZammi),
          OdemeDurumu: !f.OdendiMi && gecikmeGunu > 0 ? "Gecikmiş" : "Vadesi Gelmedi",
          OdemeKanali: odeme ? odeme.OdemeKanali : null,
          MakbuzNo: odeme ? odeme.MakbuzNo : null,
        };
      });

    const buildArizalar = () =>
      this.db.arizalar.map((ar) => {
        const t = arizaTurMap.get(ar.ArizaTurID);
        const a = ar.AboneID ? aboneMap.get(ar.AboneID) : null;
        const e = ar.AtananEkipID ? ekipMap.get(ar.AtananEkipID) : null;
        const mud = this.db.arizaMudahaleleri.filter((m) => m.ArizaID === ar.ArizaID);
        const gecen =
          ar.Durum === "Açık" || ar.Durum === "İnceleniyor"
            ? this.hoursDiff(ar.BildirimTarihi, now)
            : ar.Durum === "Çözüldü" && ar.CozumTarihi
            ? this.hoursDiff(ar.BildirimTarihi, ar.CozumTarihi)
            : 0;
        let sla = "SLA İçinde";
        if (ar.Durum === "İptal") sla = "İptal";
        else if (ar.Durum === "Çözüldü") sla = gecen <= t.HedefCozumSaat ? "SLA İçinde Çözüldü" : "SLA Aşılarak Çözüldü";
        else if (gecen > t.HedefCozumSaat) sla = "SLA Aşıldı";
        return {
          ...ar,
          Kategori: t.Kategori,
          ArizaTuru: t.TurAdi,
          HedefCozumSaat: t.HedefCozumSaat,
          BildirenAbone: a ? this.aboneAdi(a) : "Genel Şebeke Bildirimi",
          AtananEkip: e ? e.EkipAdi : "Ekip Atanmadı",
          GecenSaat: gecen,
          SLADurumu: sla,
          MudahaleSayisi: mud.length,
          ToplamMaliyet: this.round2(mud.reduce((acc, m) => acc + m.Maliyet, 0)),
        };
      });

    // ROUTER
    if (path === "/api/dashboard" && method === "GET") {
      const fats = buildFaturalar();
      const odenmemis = fats.filter((f) => !f.OdendiMi);
      const gecikmis = odenmemis.filter((f) => f.OdemeDurumu === "Gecikmiş");
      const arizalar = buildArizalar();
      const aktifArizalar = arizalar.filter((a) => a.Durum === "Açık" || a.Durum === "İnceleniyor");

      const ilceMap = new Map();
      for (const f of fats) {
        const cur = ilceMap.get(f.Ilce) || { Ilce: f.Ilce, ToplamTuketimM3: 0, ToplamTahakkuk: 0, TahsilEdilenTutar: 0, BekleyenAlacak: 0 };
        cur.ToplamTuketimM3 = this.round2(cur.ToplamTuketimM3 + f.TuketimM3);
        cur.ToplamTahakkuk = this.round2(cur.ToplamTahakkuk + f.ToplamTutar);
        if (f.OdendiMi) cur.TahsilEdilenTutar = this.round2(cur.TahsilEdilenTutar + f.ToplamTutar);
        else cur.BekleyenAlacak = this.round2(cur.BekleyenAlacak + f.ToplamTutar);
        ilceMap.set(f.Ilce, cur);
      }

      const kanalMap = new Map();
      for (const o of this.db.odemeler) {
        const cur = kanalMap.get(o.OdemeKanali) || { OdemeKanali: o.OdemeKanali, IslemSayisi: 0, ToplamTahsilat: 0 };
        cur.IslemSayisi += 1;
        cur.ToplamTahsilat = this.round2(cur.ToplamTahsilat + o.OdemeTutari + o.GecikmeZammi);
        kanalMap.set(o.OdemeKanali, cur);
      }

      const prioOrder = { Acil: 1, Yüksek: 2, Normal: 3, Düşük: 4 };
      return {
        kpi: {
          AktifAbone: this.db.aboneler.filter((a) => a.Durum).length,
          AktifSayac: this.db.sayaclar.filter((s) => s.AktifMi).length,
          ToplamTuketimM3: this.round2(fats.reduce((s, f) => s + f.TuketimM3, 0)),
          ToplamTahakkuk: this.round2(fats.reduce((s, f) => s + f.ToplamTutar, 0)),
          TahsilEdilen: this.round2(fats.filter((f) => f.OdendiMi).reduce((s, f) => s + f.ToplamTutar, 0)),
          BekleyenToplamBorc: this.round2(odenmemis.reduce((s, f) => s + f.OdenecekToplam, 0)),
          GecikmisFaturaSayisi: gecikmis.length,
          AktifArizaSayisi: aktifArizalar.length,
          SLAAshanArizaSayisi: aktifArizalar.filter((a) => a.SLADurumu === "SLA Aşıldı").length,
          AktifBakimSayisi: this.db.bakimPlanlari.filter((b) => b.Durum === "Planlandı" || b.Durum === "Devam Ediyor").length,
        },
        ilce_ozet: [...ilceMap.values()].sort((a, b) => b.ToplamTuketimM3 - a.ToplamTuketimM3),
        odeme_kanallari: [...kanalMap.values()].sort((a, b) => b.ToplamTahsilat - a.ToplamTahsilat),
        aktif_arizalar: aktifArizalar
          .sort((a, b) => (prioOrder[a.Oncelik] || 9) - (prioOrder[b.Oncelik] || 9))
          .slice(0, 6),
        gecikmis_faturalar: gecikmis
          .sort((a, b) => b.GecikmeGunu - a.GecikmeGunu || b.OdenecekToplam - a.OdenecekToplam)
          .slice(0, 6),
      };
    }

    if (path === "/api/aboneler" && method === "GET") {
      const q = (qs.get("q") || "").toLocaleLowerCase("tr-TR");
      const ilce = qs.get("ilce");
      const tip = qs.get("tip");
      return this.db.aboneler
        .map((a) => {
          const t = turMap.get(a.TurID);
          return {
            ...a,
            AboneAdi: this.aboneAdi(a),
            KimlikNo: a.TCKN || a.VergiNo,
            AboneTuru: t.TurAdi,
            BirimFiyat: t.BirimFiyat,
            AktifSayacSayisi: this.db.sayaclar.filter((s) => s.AboneID === a.AboneID && s.AktifMi).length,
            GuncelToplamBorc: this.fnAboneToplamBorc(a.AboneID),
          };
        })
        .filter((a) => (!ilce || a.Ilce === ilce) && (!tip || a.AboneTipi === tip))
        .filter(
          (a) =>
            !q ||
            `${a.AboneAdi} ${a.KimlikNo} ${a.Mahalle} ${a.Ilce}`.toLocaleLowerCase("tr-TR").includes(q)
        )
        .sort((a, b) => b.AboneID - a.AboneID);
    }

    const gecmisMatch = path.match(/^\/api\/aboneler\/(\d+)\/gecmis$/);
    if (gecmisMatch && method === "GET") {
      const id = Number(gecmisMatch[1]);
      const a = aboneMap.get(id);
      if (!a) throw new Error("Abone bulunamadı.");
      const t = turMap.get(a.TurID);
      const fats = buildFaturalar()
        .filter((f) => f.AboneID === id)
        .sort((x, y) => y.Donem.localeCompare(x.Donem) || y.FaturaID - x.FaturaID);
      const sayaclar = this.db.sayaclar
        .filter((s) => s.AboneID === id)
        .sort((x, y) => Number(y.AktifMi) - Number(x.AktifMi) || y.SayacID - x.SayacID);
      return {
        abone: { ...a, AboneAdi: this.aboneAdi(a), AboneTuru: t.TurAdi, GuncelToplamBorc: this.fnAboneToplamBorc(id) },
        sayaclar,
        faturalar: fats,
      };
    }

    if (path === "/api/aboneler" && method === "POST") {
      if (body.TCKN && this.db.aboneler.some((a) => a.TCKN === body.TCKN)) {
        throw new Error("Bu TCKN ile kayıtlı bir abone zaten var (UX_Aboneler_TCKN).");
      }
      if (body.VergiNo && this.db.aboneler.some((a) => a.VergiNo === body.VergiNo)) {
        throw new Error("Bu Vergi No ile kayıtlı bir abone zaten var (UX_Aboneler_VergiNo).");
      }
      const newId = this.nextId(this.db.aboneler, "AboneID");
      this.db.aboneler.push({
        AboneID: newId,
        AboneTipi: body.AboneTipi,
        Ad: body.Ad || null,
        Soyad: body.Soyad || null,
        Unvan: body.Unvan || null,
        TCKN: body.TCKN || null,
        VergiNo: body.VergiNo || null,
        Telefon: body.Telefon || null,
        Eposta: body.Eposta || null,
        Adres: body.Adres,
        Ilce: body.Ilce,
        Mahalle: body.Mahalle,
        TurID: Number(body.TurID),
        KayitTarihi: now,
        Durum: true,
      });
      if (body.SayacSeriNo && body.SayacSeriNo.trim()) {
        if (this.db.sayaclar.some((s) => s.SeriNo === body.SayacSeriNo.trim())) {
          throw new Error("Bu seri numarasıyla kayıtlı sayaç zaten mevcut.");
        }
        this.db.sayaclar.push({
          SayacID: this.nextId(this.db.sayaclar, "SayacID"),
          SeriNo: body.SayacSeriNo.trim(),
          AboneID: newId,
          MontajTarihi: today,
          SonOkumaTarihi: null,
          SonEndeks: Number(body.BaslangicEndeks || 0),
          AktifMi: true,
        });
      }
      this.save();
      return { message: "Abone başarıyla kaydedildi (Demo).", AboneID: newId };
    }

    if (path === "/api/sayaclar" && method === "GET") {
      const onlyAktif = qs.get("aktif") === "true";
      return this.db.sayaclar
        .map((s) => {
          const a = aboneMap.get(s.AboneID);
          const t = turMap.get(a.TurID);
          return {
            ...s,
            AboneAdi: this.aboneAdi(a),
            AboneTuru: t.TurAdi,
            BirimFiyat: t.BirimFiyat,
            AtikSuOrani: t.AtikSuOrani,
            Ilce: a.Ilce,
            AboneAktif: a.Durum,
          };
        })
        .filter((s) => !onlyAktif || (s.AktifMi && s.AboneAktif))
        .sort((a, b) => Number(b.AktifMi) - Number(a.AktifMi) || b.SayacID - a.SayacID);
    }

    if (path === "/api/faturalar" && method === "GET") {
      const donem = qs.get("donem");
      const durum = qs.get("durum");
      const ilce = qs.get("ilce");
      return buildFaturalar()
        .filter((f) => (!donem || f.Donem === donem) && (!ilce || f.Ilce === ilce))
        .filter((f) => {
          if (durum === "odendi") return f.OdendiMi;
          if (durum === "odenmemis") return !f.OdendiMi;
          if (durum === "gecikmis") return !f.OdendiMi && f.GecikmeGunu > 0;
          return true;
        })
        .sort((a, b) => b.Donem.localeCompare(a.Donem) || b.FaturaID - a.FaturaID);
    }

    if (path === "/api/faturalar" && method === "POST") {
      const s = sayacMap.get(Number(body.SayacID));
      if (!s || !s.AktifMi) throw new Error("Aktif sayaç bulunamadı.");
      const a = aboneMap.get(s.AboneID);
      if (!a || !a.Durum) throw new Error("Aktif abone bulunamadı.");
      if (Number(body.SonEndeks) < s.SonEndeks) {
        throw new Error("Son endeks, sayacın mevcut son endeksinden küçük olamaz.");
      }
      if (this.db.faturalar.some((f) => f.SayacID === s.SayacID && f.Donem === body.Donem)) {
        throw new Error("Bu sayaç ve dönem için zaten fatura oluşturulmuş.");
      }
      const t = turMap.get(a.TurID);
      const tuketim = this.round2(Number(body.SonEndeks) - s.SonEndeks);
      const su = this.round2(tuketim * t.BirimFiyat);
      const atik = this.round2(su * t.AtikSuOrani);
      const toplam = this.round2(su + atik);
      const vade = new Date();
      vade.setDate(vade.getDate() + Number(body.VadeGun || 20));
      const newFat = {
        FaturaID: this.nextId(this.db.faturalar, "FaturaID"),
        SayacID: s.SayacID,
        Donem: body.Donem,
        IlkEndeks: s.SonEndeks,
        SonEndeks: Number(body.SonEndeks),
        TuketimM3: tuketim,
        BirimFiyat: t.BirimFiyat,
        SuTutari: su,
        AtikSuTutari: atik,
        ToplamTutar: toplam,
        FaturaTarihi: today,
        SonOdemeTarihi: vade.toISOString().slice(0, 10),
        OdendiMi: false,
        OdemeTarihi: null,
      };
      this.db.faturalar.push(newFat);
      // Mirrors trg_Faturalar_SayacGuncelle
      s.SonOkumaTarihi = today;
      s.SonEndeks = Number(body.SonEndeks);
      this.save();
      return { message: "Fatura oluşturuldu ve sayaç son endeksi güncellendi (Demo).", fatura: newFat };
    }

    const odemeMatch = path.match(/^\/api\/faturalar\/(\d+)\/odeme$/);
    if (odemeMatch && method === "POST") {
      const fid = Number(odemeMatch[1]);
      const f = this.db.faturalar.find((x) => x.FaturaID === fid);
      if (!f) throw new Error("Fatura bulunamadı.");
      if (f.OdendiMi) throw new Error("Bu fatura zaten ödenmiş.");
      const zam = this.fnGecikmeZammi(f.ToplamTutar, f.SonOdemeTarihi, today);
      const makbuz =
        body.MakbuzNo && body.MakbuzNo.trim()
          ? body.MakbuzNo.trim()
          : `MKB-${today.replaceAll("-", "")}-${String(this.nextId(this.db.odemeler, "OdemeID")).padStart(4, "0")}`;
      this.db.odemeler.push({
        OdemeID: this.nextId(this.db.odemeler, "OdemeID"),
        FaturaID: fid,
        OdemeTutari: f.ToplamTutar,
        GecikmeZammi: zam,
        OdemeKanali: body.OdemeKanali,
        MakbuzNo: makbuz,
        OdemeTarihi: now,
      });
      // Mirrors trg_Odemeler_FaturaKapat
      f.OdendiMi = true;
      f.OdemeTarihi = now;
      this.save();
      return { message: "Tahsilat alındı ve fatura kapatıldı (Demo)." };
    }

    if (path === "/api/odemeler" && method === "GET") {
      return this.db.odemeler
        .map((o) => {
          const f = this.db.faturalar.find((x) => x.FaturaID === o.FaturaID);
          const s = sayacMap.get(f.SayacID);
          const a = aboneMap.get(s.AboneID);
          return {
            ...o,
            Donem: f.Donem,
            AboneAdi: this.aboneAdi(a),
            Ilce: a.Ilce,
            ToplamTahsilat: this.round2(o.OdemeTutari + o.GecikmeZammi),
          };
        })
        .sort((a, b) => b.OdemeTarihi.localeCompare(a.OdemeTarihi) || b.OdemeID - a.OdemeID);
    }

    if (path === "/api/ariza-turleri" && method === "GET") {
      return [...this.db.arizaTurleri].sort((a, b) => a.Kategori.localeCompare(b.Kategori) || a.TurAdi.localeCompare(b.TurAdi));
    }

    if (path === "/api/arizalar" && method === "GET") {
      const durum = qs.get("durum");
      const order = { Açık: 1, İnceleniyor: 2, Çözüldü: 3, İptal: 4 };
      return buildArizalar()
        .filter((a) => !durum || a.Durum === durum)
        .sort((a, b) => (order[a.Durum] || 9) - (order[b.Durum] || 9) || b.BildirimTarihi.localeCompare(a.BildirimTarihi));
    }

    if (path === "/api/arizalar" && method === "POST") {
      const t = arizaTurMap.get(Number(body.ArizaTurID));
      if (!t) throw new Error("Geçersiz arıza türü.");
      let atananEkipId = null;
      if (body.OtomatikEkipAta) {
        const adaylar = this.db.ekipler
          .filter((e) => e.AktifMi && e.Bolge === body.Ilce)
          .map((e) => ({
            ekip: e,
            yuk: this.db.arizalar.filter((ar) => ar.AtananEkipID === e.EkipID && (ar.Durum === "Açık" || ar.Durum === "İnceleniyor")).length,
          }))
          .sort((a, b) => a.yuk - b.yuk || a.ekip.EkipID - b.ekip.EkipID);
        if (adaylar.length) atananEkipId = adaylar[0].ekip.EkipID;
      }
      const newAriza = {
        ArizaID: this.nextId(this.db.arizalar, "ArizaID"),
        AboneID: body.AboneID || null,
        ArizaTurID: t.ArizaTurID,
        Oncelik: t.VarsayilanOncelik,
        Aciklama: body.Aciklama || null,
        Ilce: body.Ilce,
        Adres: body.Adres,
        BildirimTarihi: now,
        Durum: "Açık",
        AtananEkipID: atananEkipId,
        CozumTarihi: null,
      };
      this.db.arizalar.push(newAriza);
      this.save();
      const ekip = atananEkipId ? ekipMap.get(atananEkipId) : null;
      return {
        message: "Arıza kaydı açıldı ve bölge ekibi atandı (Demo).",
        ariza: { ...newAriza, AtananEkip: ekip ? ekip.EkipAdi : "Ekip Atanmadı" },
      };
    }

    const cozMatch = path.match(/^\/api\/arizalar\/(\d+)\/coz$/);
    if (cozMatch && method === "POST") {
      const aid = Number(cozMatch[1]);
      const ar = this.db.arizalar.find((x) => x.ArizaID === aid);
      if (!ar) throw new Error("Arıza kaydı bulunamadı.");
      if (ar.Durum === "Çözüldü" || ar.Durum === "İptal") {
        throw new Error("Çözülmüş veya iptal edilmiş bir arıza tekrar kapatılamaz.");
      }
      this.db.arizaMudahaleleri.push({
        MudahaleID: this.nextId(this.db.arizaMudahaleleri, "MudahaleID"),
        ArizaID: aid,
        EkipID: Number(body.EkipID),
        BaslangicTarihi: ar.BildirimTarihi,
        BitisTarihi: now,
        YapilanIslem: body.YapilanIslem,
        KullanilanMalzeme: body.KullanilanMalzeme || null,
        Maliyet: Number(body.Maliyet || 0),
      });
      ar.Durum = "Çözüldü";
      ar.AtananEkipID = Number(body.EkipID);
      ar.CozumTarihi = now;
      this.save();
      return { message: "Müdahale kaydedildi ve arıza kapatıldı (Demo)." };
    }

    if (path === "/api/ekipler" && method === "GET") {
      return this.db.ekipler.map((e) => {
        const ars = this.db.arizalar.filter((a) => a.AtananEkipID === e.EkipID);
        const cozulen = ars.filter((a) => a.Durum === "Çözüldü");
        const aktif = ars.filter((a) => a.Durum === "Açık" || a.Durum === "İnceleniyor");
        const ortDk = cozulen.length
          ? this.round2(cozulen.reduce((s, a) => s + this.minutesDiff(a.BildirimTarihi, a.CozumTarihi), 0) / cozulen.length)
          : null;
        const mud = this.db.arizaMudahaleleri.filter((m) => m.EkipID === e.EkipID);
        const bak = this.db.bakimPlanlari.filter((b) => b.EkipID === e.EkipID);
        return {
          ...e,
          ToplamAtananAriza: ars.length,
          CozulenAriza: cozulen.length,
          AktifAriza: aktif.length,
          OrtalamaCozumDakika: ortDk,
          ToplamMudahale: mud.length,
          ToplamMudahaleMaliyeti: this.round2(mud.reduce((s, m) => s + m.Maliyet, 0)),
          TamamlananBakimSayisi: bak.filter((b) => b.Durum === "Tamamlandı").length,
          PlanlananVeyaDevamEdenBakim: bak.filter((b) => b.Durum === "Planlandı" || b.Durum === "Devam Ediyor").length,
        };
      });
    }

    if (path === "/api/bakim" && method === "GET") {
      const order = { "Devam Ediyor": 1, Planlandı: 2, Ertelendi: 3, Tamamlandı: 4 };
      return this.db.bakimPlanlari
        .map((b) => ({ ...b, EkipAdi: ekipMap.get(b.EkipID)?.EkipAdi || "-" }))
        .sort((a, b) => (order[a.Durum] || 9) - (order[b.Durum] || 9) || a.PlanlananTarih.localeCompare(b.PlanlananTarih));
    }

    if (path === "/api/bakim" && method === "POST") {
      const newBak = {
        BakimID: this.nextId(this.db.bakimPlanlari, "BakimID"),
        Baslik: body.Baslik,
        HatTuru: body.HatTuru,
        Ilce: body.Ilce,
        Mahalle: body.Mahalle || null,
        EkipID: Number(body.EkipID),
        PlanlananTarih: body.PlanlananTarih,
        TamamlanmaTarihi: null,
        Durum: "Planlandı",
        Notlar: body.Notlar || null,
      };
      this.db.bakimPlanlari.push(newBak);
      this.save();
      return { message: "Bakım planı oluşturuldu (Demo).", BakimID: newBak.BakimID };
    }

    const bakDurumMatch = path.match(/^\/api\/bakim\/(\d+)\/durum$/);
    if (bakDurumMatch && method === "PATCH") {
      const bid = Number(bakDurumMatch[1]);
      const b = this.db.bakimPlanlari.find((x) => x.BakimID === bid);
      if (!b) throw new Error("Bakım planı bulunamadı.");
      b.Durum = body.Durum;
      b.TamamlanmaTarihi = body.Durum === "Tamamlandı" ? today : null;
      this.save();
      return { message: `Bakım durumu '${body.Durum}' olarak güncellendi (Demo).` };
    }

    if (path === "/api/tarifeler" && method === "GET") {
      return [...this.db.aboneTurleri].sort((a, b) => a.TurID - b.TurID);
    }

    const tarifeMatch = path.match(/^\/api\/tarifeler\/(\d+)$/);
    if (tarifeMatch && method === "PUT") {
      const tid = Number(tarifeMatch[1]);
      const t = turMap.get(tid);
      if (!t) throw new Error("Abone türü bulunamadı.");
      const eskiFiyat = t.BirimFiyat;
      const eskiOran = t.AtikSuOrani;
      const yeniFiyat = Number(body.BirimFiyat);
      const yeniOran = Number(body.AtikSuOrani);
      t.BirimFiyat = yeniFiyat;
      t.AtikSuOrani = yeniOran;
      // Mirrors trg_AboneTurleri_TarifeLog
      if (eskiFiyat !== yeniFiyat || eskiOran !== yeniOran) {
        this.db.tarifeGecmisi.push({
          LogID: this.nextId(this.db.tarifeGecmisi, "LogID"),
          TurID: tid,
          EskiBirimFiyat: eskiFiyat,
          YeniBirimFiyat: yeniFiyat,
          EskiAtikSuOrani: eskiOran,
          YeniAtikSuOrani: yeniOran,
          DegistirenKullanici: "DEMO\\web_kullanici",
          DegisiklikTarihi: now,
          Aciklama: `${t.TurAdi} tarifesi güncellendi.`,
        });
      }
      this.save();
      return { message: "Tarife güncellendi ve TarifeGecmisi audit log kaydı oluşturuldu (trg_AboneTurleri_TarifeLog)." };
    }

    if (path === "/api/tarife-gecmisi" && method === "GET") {
      return this.db.tarifeGecmisi
        .map((l) => {
          const t = turMap.get(l.TurID);
          return {
            ...l,
            AboneTuru: t ? t.TurAdi : "-",
            DegisimYuzde: this.round2(((l.YeniBirimFiyat - l.EskiBirimFiyat) * 100) / l.EskiBirimFiyat),
          };
        })
        .sort((a, b) => b.DegisiklikTarihi.localeCompare(a.DegisiklikTarihi) || b.LogID - a.LogID);
    }

    throw new Error(`Desteklenmeyen işlem: ${method} ${path}`);
  },
};

// ============================================================================
// UTILITIES & DUAL-MODE API TRANSPORT
// ============================================================================
function fmtMoney(val) {
  return (
    new Intl.NumberFormat("tr-TR", {
      minimumFractionDigits: 2,
      maximumFractionDigits: 2,
    }).format(Number(val || 0)) + " ₺"
  );
}

function fmtNum(val, dec = 2) {
  return new Intl.NumberFormat("tr-TR", {
    minimumFractionDigits: dec,
    maximumFractionDigits: dec,
  }).format(Number(val || 0));
}

function esc(str) {
  if (str === null || str === undefined) return "";
  return String(str)
    .replaceAll("&", "&amp;")
    .replaceAll("<", "&lt;")
    .replaceAll(">", "&gt;")
    .replaceAll('"', "&quot;")
    .replaceAll("'", "&#39;");
}

async function api(url, options = {}) {
  if (state.mode === "demo") {
    return DemoDB.handle(url, options);
  }
  const res = await fetch(url, {
    headers: { "Content-Type": "application/json", ...(options.headers || {}) },
    ...options,
  });
  const data = await res.json().catch(() => ({}));
  if (!res.ok) {
    throw new Error(data.detail || "İşlem sırasında bir hata oluştu.");
  }
  return data;
}

function showToast(msg, type = "info") {
  const container = document.getElementById("toastContainer");
  const el = document.createElement("div");
  el.className = `toast ${type}`;
  el.textContent = msg;
  container.appendChild(el);
  setTimeout(() => el.remove(), 4200);
}

function openModal(title, html) {
  document.getElementById("modalTitle").textContent = title;
  document.getElementById("modalBody").innerHTML = html;
  document.getElementById("modalBackdrop").classList.remove("hidden");
}

function closeModal() {
  document.getElementById("modalBackdrop").classList.add("hidden");
}

function resetDemoData() {
  DemoDB.reset();
  showToast("Demo verileri sql/02_veriler.sql başlangıç durumuna sıfırlandı.", "success");
  loadLookups().then(() => loadActiveTab());
}

// ============================================================================
// MODE DETECTION & NAVIGATION
// ============================================================================
async function detectBackendMode() {
  const badge = document.getElementById("dbStatusBadge");
  const titleEl = document.getElementById("dbStatusTitle");
  const textEl = document.getElementById("dbStatusText");
  const docLink = document.getElementById("sidebarDocLink");
  const resetBtn = document.getElementById("resetDemoBtn");
  const demoBanner = document.getElementById("demoBanner");

  const isLocalHost =
    window.location.protocol.startsWith("http") &&
    (window.location.hostname === "127.0.0.1" || window.location.hostname === "localhost");

  if (isLocalHost) {
    try {
      const res = await fetch("/api/health", { cache: "no-store" });
      if (res.ok) {
        const h = await res.json();
        state.mode = "live";
        badge.className = "db-badge connected";
        titleEl.textContent = "SQL Server (Canlı)";
        textEl.textContent = `${h.server} • ${h.database}`;
        docLink.href = "/docs";
        docLink.textContent = "API Dokümantasyonu (/docs) ↗";
        return;
      }
    } catch (_) {}
  }

  // Fallback to Interactive GitHub Pages Demo Mode
  state.mode = "demo";
  DemoDB.init();
  badge.className = "db-badge demo";
  titleEl.textContent = "Canlı Demo Modu";
  textEl.textContent = "SuKanalizasyonDB (Tarayıcı)";
  docLink.href = "https://github.com/yusuffgorur/Su-ve-kanalizasyon-yonetimi";
  docLink.textContent = "GitHub Deposu & SQL Scriptleri ↗";
  resetBtn.classList.remove("hidden");
  demoBanner.classList.remove("hidden");
}

function switchTab(tab) {
  state.activeTab = tab;
  document.querySelectorAll(".nav-item").forEach((b) => {
    b.classList.toggle("active", b.dataset.tab === tab);
  });
  document.querySelectorAll(".tab-panel").forEach((p) => {
    p.classList.toggle("active", p.id === `tab-${tab}`);
  });
  const meta = TAB_META[tab];
  document.getElementById("pageTitle").textContent = meta.title;
  document.getElementById("pageSubtitle").textContent = meta.sub;
  const qBtn = document.getElementById("quickActionBtn");
  qBtn.textContent = meta.action.label;
  qBtn.onclick = meta.action.fn;

  loadActiveTab();
}

async function loadActiveTab() {
  try {
    if (state.activeTab === "dashboard") await loadDashboard();
    else if (state.activeTab === "aboneler") await loadAboneler();
    else if (state.activeTab === "faturalar") await loadFaturalar();
    else if (state.activeTab === "arizalar") await loadArizalar();
    else if (state.activeTab === "bakim") await loadBakim();
    else if (state.activeTab === "ekipler") await loadEkipler();
    else if (state.activeTab === "tarifeler") await loadTarifeler();
  } catch (err) {
    showToast(err.message, "error");
  }
}

async function loadLookups() {
  const [tarifeler, arizaTurleri, ekipler, sayaclar] = await Promise.all([
    api("/api/tarifeler"),
    api("/api/ariza-turleri"),
    api("/api/ekipler"),
    api("/api/sayaclar?aktif=true"),
  ]);
  state.tarifeler = tarifeler;
  state.arizaTurleri = arizaTurleri;
  state.ekipler = ekipler;
  state.sayaclar = sayaclar;
}

// ============================================================================
// 1. DASHBOARD
// ============================================================================
async function loadDashboard() {
  const data = await api("/api/dashboard");
  const k = data.kpi;
  const tahsilatOrani = k.ToplamTahakkuk > 0 ? (k.TahsilEdilen / k.ToplamTahakkuk) * 100 : 0;

  document.getElementById("kpiGrid").innerHTML = `
    <div class="kpi-card">
      <div class="kpi-label">Aktif Abone &amp; Sayaç</div>
      <div class="kpi-value">${k.AktifAbone} <span style="font-size:15px;color:#64748b;font-weight:600">/ ${k.AktifSayac} sayaç</span></div>
      <div class="kpi-sub">Toplam tüketim: <strong>${fmtNum(k.ToplamTuketimM3)} m³</strong></div>
    </div>
    <div class="kpi-card emerald">
      <div class="kpi-label">Tahsilat Performansı</div>
      <div class="kpi-value">%${fmtNum(tahsilatOrani, 1)}</div>
      <div class="kpi-sub">Tahsil edilen: <strong>${fmtMoney(k.TahsilEdilen)}</strong></div>
    </div>
    <div class="kpi-card amber">
      <div class="kpi-label">Bekleyen Toplam Alacak</div>
      <div class="kpi-value">${fmtMoney(k.BekleyenToplamBorc)}</div>
      <div class="kpi-sub">${k.GecikmisFaturaSayisi} adet gecikmiş fatura (zam dahil)</div>
    </div>
    <div class="kpi-card crimson">
      <div class="kpi-label">Aktif Arıza &amp; Bakım</div>
      <div class="kpi-value">${k.AktifArizaSayisi} <span style="font-size:15px;color:#dc2626;font-weight:600">(${k.SLAAshanArizaSayisi} SLA aşımı)</span></div>
      <div class="kpi-sub">${k.AktifBakimSayisi} adet planlı / devam eden bakım</div>
    </div>
  `;

  const maxTahakkuk = Math.max(...data.ilce_ozet.map((r) => r.ToplamTahakkuk), 1);
  document.getElementById("ilceChart").innerHTML =
    data.ilce_ozet
      .map((r) => {
        const paidPct = (r.TahsilEdilenTutar / maxTahakkuk) * 100;
        const unpaidPct = (r.BekleyenAlacak / maxTahakkuk) * 100;
        return `
          <div class="bar-row">
            <div class="bar-label">${esc(r.Ilce)}</div>
            <div class="bar-track" title="Tahsil: ${fmtMoney(r.TahsilEdilenTutar)} | Bekleyen: ${fmtMoney(r.BekleyenAlacak)}">
              <div class="bar-fill-paid" style="width:${paidPct}%"></div>
              <div class="bar-fill-unpaid" style="width:${unpaidPct}%"></div>
            </div>
            <div class="bar-meta">${fmtNum(r.ToplamTuketimM3, 0)} m³</div>
          </div>`;
      })
      .join("") +
    `<div class="chart-legend">
      <span><span class="legend-dot" style="background:#0284c7"></span>Tahsil Edilen</span>
      <span><span class="legend-dot" style="background:#f59e0b"></span>Bekleyen Alacak</span>
    </div>`;

  const totalPay = data.odeme_kanallari.reduce((acc, r) => acc + r.ToplamTahsilat, 0) || 1;
  const palette = ["#0284c7", "#059669", "#6366f1", "#d97706", "#0891b2"];
  document.getElementById("kanalChart").innerHTML = data.odeme_kanallari
    .map((r, i) => {
      const pct = (r.ToplamTahsilat / totalPay) * 100;
      return `
        <div class="channel-row">
          <div class="channel-head">
            <span><strong>${esc(r.OdemeKanali)}</strong> <span class="cell-sub">(${r.IslemSayisi} işlem)</span></span>
            <span class="mono">${fmtMoney(r.ToplamTahsilat)} (${fmtNum(pct, 1)}%)</span>
          </div>
          <div class="bar-track">
            <div style="width:${pct}%;background:${palette[i % palette.length]};height:100%"></div>
          </div>
        </div>`;
    })
    .join("");

  document.getElementById("dashArizalar").innerHTML = data.aktif_arizalar.length
    ? `<table>
        <thead><tr><th>Arıza</th><th>İlçe / Ekip</th><th>SLA</th><th></th></tr></thead>
        <tbody>
          ${data.aktif_arizalar
            .map(
              (a) => `<tr>
                <td>
                  <div class="cell-primary">${esc(a.ArizaTuru)}</div>
                  <div class="cell-sub">${esc(a.Oncelik)} • ${esc(a.Durum)}</div>
                </td>
                <td>
                  <div>${esc(a.Ilce)}</div>
                  <div class="cell-sub">${esc(a.AtananEkip)}</div>
                </td>
                <td><span class="badge ${a.SLADurumu === "SLA Aşıldı" ? "badge-red" : "badge-green"}">${esc(a.SLADurumu)} (${a.GecenSaat}s)</span></td>
                <td class="num"><button class="btn btn-sm btn-success" onclick="openArizaCozModal(${a.ArizaID}, '${esc(a.ArizaTuru)}')">Çöz</button></td>
              </tr>`
            )
            .join("")}
        </tbody>
      </table>`
    : `<div class="empty-state">Aktif arıza kaydı bulunmuyor.</div>`;

  document.getElementById("dashGecikmis").innerHTML = data.gecikmis_faturalar.length
    ? `<table>
        <thead><tr><th>Abone / Dönem</th><th class="num">Gecikme</th><th class="num">Toplam Borç</th><th></th></tr></thead>
        <tbody>
          ${data.gecikmis_faturalar
            .map(
              (f) => `<tr>
                <td>
                  <div class="cell-primary">${esc(f.AboneAdi)}</div>
                  <div class="cell-sub">${esc(f.Donem)} • ${esc(f.Ilce)}</div>
                </td>
                <td class="num"><span class="badge badge-red">${f.GecikmeGunu} gün</span></td>
                <td class="num mono"><strong>${fmtMoney(f.OdenecekToplam)}</strong></td>
                <td class="num"><button class="btn btn-sm btn-primary" onclick="openOdemeModal(${f.FaturaID}, '${esc(f.AboneAdi)}', ${f.AnaparaTutar}, ${f.GecikmeZammi}, ${f.GecikmeGunu})">Tahsil Et</button></td>
              </tr>`
            )
            .join("")}
        </tbody>
      </table>`
    : `<div class="empty-state">Gecikmiş fatura bulunmuyor.</div>`;
}

// ============================================================================
// 2. ABONELER
// ============================================================================
async function loadAboneler() {
  const q = document.getElementById("aboneSearch").value.trim();
  const ilce = document.getElementById("aboneIlceFilter").value;
  const tip = document.getElementById("aboneTipFilter").value;
  const qs = new URLSearchParams();
  if (q) qs.set("q", q);
  if (ilce) qs.set("ilce", ilce);
  if (tip) qs.set("tip", tip);

  const rows = await api(`/api/aboneler?${qs.toString()}`);
  state.aboneler = rows;

  document.getElementById("abonelerTable").innerHTML = rows.length
    ? `<table>
        <thead>
          <tr>
            <th>#</th>
            <th>Abone / Unvan</th>
            <th>Tip / Tarife</th>
            <th>Kimlik / VKN</th>
            <th>İlçe / Mahalle</th>
            <th class="num">Aktif Sayaç</th>
            <th class="num">Güncel Borç</th>
            <th>Durum</th>
            <th></th>
          </tr>
        </thead>
        <tbody>
          ${rows
            .map(
              (a) => `<tr>
                <td class="mono">${a.AboneID}</td>
                <td>
                  <div class="cell-primary">${esc(a.AboneAdi)}</div>
                  <div class="cell-sub">${esc(a.Telefon || "-")}</div>
                </td>
                <td>
                  <span class="badge ${a.AboneTipi === "Kurumsal" ? "badge-blue" : "badge-slate"}">${esc(a.AboneTipi)}</span>
                  <div class="cell-sub" style="margin-top:3px">${esc(a.AboneTuru)}</div>
                </td>
                <td class="mono">${esc(a.KimlikNo)}</td>
                <td>
                  <div>${esc(a.Ilce)}</div>
                  <div class="cell-sub">${esc(a.Mahalle)}</div>
                </td>
                <td class="num mono">${a.AktifSayacSayisi}</td>
                <td class="num mono ${a.GuncelToplamBorc > 0 ? "cell-primary" : ""}" style="${a.GuncelToplamBorc > 0 ? "color:#dc2626" : "color:#059669"}">${fmtMoney(a.GuncelToplamBorc)}</td>
                <td><span class="badge ${a.Durum ? "badge-green" : "badge-slate"}">${a.Durum ? "Aktif" : "Pasif"}</span></td>
                <td class="num"><button class="btn btn-sm btn-secondary" onclick="openAboneGecmisModal(${a.AboneID})">Geçmiş</button></td>
              </tr>`
            )
            .join("")}
        </tbody>
      </table>`
    : `<div class="empty-state">Filtreye uyan abone bulunamadı.</div>`;
}

async function openAboneGecmisModal(aboneId) {
  try {
    const data = await api(`/api/aboneler/${aboneId}/gecmis`);
    const a = data.abone;
    const html = `
      <div class="preview-box" style="margin-bottom:16px">
        <div><div class="cell-sub">Abone</div><strong>${esc(a.AboneAdi)}</strong></div>
        <div><div class="cell-sub">Tarife / İlçe</div><strong>${esc(a.AboneTuru)} • ${esc(a.Ilce)}</strong></div>
        <div><div class="cell-sub">Güncel Toplam Borç</div><strong style="color:${a.GuncelToplamBorc > 0 ? "#dc2626" : "#059669"}">${fmtMoney(a.GuncelToplamBorc)}</strong></div>
      </div>
      <h4 style="font-size:13.5px;margin-bottom:8px">Sayaçlar (${data.sayaclar.length})</h4>
      <div class="table-wrap" style="margin-bottom:16px">
        <table>
          <thead><tr><th>Seri No</th><th>Montaj</th><th>Son Okuma</th><th class="num">Son Endeks</th><th>Durum</th></tr></thead>
          <tbody>
            ${data.sayaclar
              .map(
                (s) => `<tr>
                  <td class="mono">${esc(s.SeriNo)}</td>
                  <td>${esc(s.MontajTarihi)}</td>
                  <td>${esc(s.SonOkumaTarihi || "-")}</td>
                  <td class="num mono">${fmtNum(s.SonEndeks)}</td>
                  <td><span class="badge ${s.AktifMi ? "badge-green" : "badge-slate"}">${s.AktifMi ? "Aktif" : "Pasif"}</span></td>
                </tr>`
              )
              .join("")}
          </tbody>
        </table>
      </div>
      <h4 style="font-size:13.5px;margin-bottom:8px">Fatura Geçmişi (<code>fn_AboneFaturaGecmisi</code>)</h4>
      <div class="table-wrap">
        <table>
          <thead><tr><th>Dönem</th><th class="num">Tüketim</th><th class="num">Birim</th><th class="num">Toplam</th><th class="num">Zam</th><th>Durum</th></tr></thead>
          <tbody>
            ${data.faturalar
              .map(
                (f) => `<tr>
                  <td class="mono">${esc(f.Donem)}</td>
                  <td class="num mono">${fmtNum(f.TuketimM3)} m³</td>
                  <td class="num mono">${fmtMoney(f.BirimFiyat)}</td>
                  <td class="num mono"><strong>${fmtMoney(f.ToplamTutar)}</strong></td>
                  <td class="num mono">${fmtMoney(f.GecikmeZammi)}</td>
                  <td><span class="badge ${f.OdendiMi ? "badge-green" : "badge-amber"}">${f.OdendiMi ? esc(f.OdemeKanali) : "Ödenmedi"}</span></td>
                </tr>`
              )
              .join("")}
          </tbody>
        </table>
      </div>
    `;
    openModal(`Abone Detayı — #${a.AboneID}`, html);
  } catch (err) {
    showToast(err.message, "error");
  }
}

function openAboneModal() {
  const html = `
    <form id="aboneForm" onsubmit="submitAbone(event)">
      <div class="form-grid">
        <div class="form-group">
          <label>Abone Tipi</label>
          <select class="select" name="AboneTipi" id="fAboneTipi" onchange="toggleAboneTipFields()">
            <option value="Bireysel">Bireysel</option>
            <option value="Kurumsal">Kurumsal</option>
          </select>
        </div>
        <div class="form-group">
          <label>Tarife Türü</label>
          <select class="select" name="TurID" required>
            ${state.tarifeler.map((t) => `<option value="${t.TurID}">${esc(t.TurAdi)} (${fmtMoney(t.BirimFiyat)}/m³)</option>`).join("")}
          </select>
        </div>
        <div class="form-group bireysel-field">
          <label>Ad *</label>
          <input class="input" name="Ad" id="fAd" required />
        </div>
        <div class="form-group bireysel-field">
          <label>Soyad *</label>
          <input class="input" name="Soyad" id="fSoyad" required />
        </div>
        <div class="form-group bireysel-field">
          <label>TCKN (11 hane) *</label>
          <input class="input mono" name="TCKN" id="fTCKN" maxlength="11" pattern="[0-9]{11}" required />
        </div>
        <div class="form-group kurumsal-field hidden full">
          <label>Kurum / Şirket Unvanı *</label>
          <input class="input" name="Unvan" id="fUnvan" />
        </div>
        <div class="form-group kurumsal-field hidden">
          <label>Vergi No (10 hane) *</label>
          <input class="input mono" name="VergiNo" id="fVergiNo" maxlength="10" pattern="[0-9]{10}" />
        </div>
        <div class="form-group">
          <label>Telefon</label>
          <input class="input mono" name="Telefon" placeholder="0532..." />
        </div>
        <div class="form-group">
          <label>E-posta</label>
          <input class="input" type="email" name="Eposta" placeholder="ornek@mail.com" />
        </div>
        <div class="form-group">
          <label>İlçe *</label>
          <select class="select" name="Ilce" required>
            ${ILCELER.map((i) => `<option value="${i}">${i}</option>`).join("")}
          </select>
        </div>
        <div class="form-group">
          <label>Mahalle *</label>
          <input class="input" name="Mahalle" required placeholder="Örn: Alpaslan" />
        </div>
        <div class="form-group full">
          <label>Açık Adres *</label>
          <input class="input" name="Adres" required placeholder="Cadde, sokak, bina ve daire no" />
        </div>
        <div class="form-group">
          <label>İlk Sayaç Seri No (Opsiyonel)</label>
          <input class="input mono" name="SayacSeriNo" placeholder="KASKI-2026-99001" />
        </div>
        <div class="form-group">
          <label>Başlangıç Endeksi (m³)</label>
          <input class="input mono" type="number" step="0.01" min="0" name="BaslangicEndeks" value="0" />
        </div>
      </div>
      <div class="form-actions">
        <button type="button" class="btn btn-secondary" onclick="closeModal()">Vazgeç</button>
        <button type="submit" class="btn btn-primary">Aboneyi Kaydet</button>
      </div>
    </form>
  `;
  openModal("Yeni Abone & Sayaç Kaydı", html);
}

function toggleAboneTipFields() {
  const isKurumsal = document.getElementById("fAboneTipi").value === "Kurumsal";
  document.querySelectorAll(".bireysel-field").forEach((el) => el.classList.toggle("hidden", isKurumsal));
  document.querySelectorAll(".kurumsal-field").forEach((el) => el.classList.toggle("hidden", !isKurumsal));
  document.getElementById("fAd").required = !isKurumsal;
  document.getElementById("fSoyad").required = !isKurumsal;
  document.getElementById("fTCKN").required = !isKurumsal;
  document.getElementById("fUnvan").required = isKurumsal;
  document.getElementById("fVergiNo").required = isKurumsal;
}

async function submitAbone(e) {
  e.preventDefault();
  const fd = new FormData(e.target);
  const payload = Object.fromEntries(fd.entries());
  payload.TurID = Number(payload.TurID);
  payload.BaslangicEndeks = Number(payload.BaslangicEndeks || 0);
  if (payload.AboneTipi === "Bireysel") {
    payload.Unvan = null;
    payload.VergiNo = null;
  } else {
    payload.Ad = null;
    payload.Soyad = null;
    payload.TCKN = null;
  }
  try {
    const res = await api("/api/aboneler", { method: "POST", body: JSON.stringify(payload) });
    closeModal();
    showToast(res.message, "success");
    await loadLookups();
    await loadActiveTab();
  } catch (err) {
    showToast(err.message, "error");
  }
}

// ============================================================================
// 3. FATURALAR & TAHSILAT
// ============================================================================
function switchFaturaSubtab(sub) {
  const isFat = sub === "faturalar";
  document.getElementById("subtab-faturalar-btn").classList.toggle("active", isFat);
  document.getElementById("subtab-odemeler-btn").classList.toggle("active", !isFat);
  document.getElementById("faturaListCard").classList.toggle("hidden", !isFat);
  document.getElementById("odemeListCard").classList.toggle("hidden", isFat);
  if (!isFat) loadOdemeler();
}

async function loadFaturalar() {
  const donem = document.getElementById("faturaDonemFilter").value;
  const durum = document.getElementById("faturaDurumFilter").value;
  const ilce = document.getElementById("faturaIlceFilter").value;
  const qs = new URLSearchParams();
  if (donem) qs.set("donem", donem);
  if (durum) qs.set("durum", durum);
  if (ilce) qs.set("ilce", ilce);

  const rows = await api(`/api/faturalar?${qs.toString()}`);
  document.getElementById("faturalarTable").innerHTML = rows.length
    ? `<table>
        <thead>
          <tr>
            <th>Dönem</th>
            <th>Abone / Sayaç</th>
            <th class="num">Tüketim</th>
            <th class="num">Su + Atık Su</th>
            <th class="num">Gecikme Zammı</th>
            <th class="num">Genel Toplam</th>
            <th>Son Ödeme</th>
            <th>Durum</th>
            <th></th>
          </tr>
        </thead>
        <tbody>
          ${rows
            .map((f) => {
              let badge = `<span class="badge badge-green">Ödendi</span>`;
              if (!f.OdendiMi) {
                badge =
                  f.GecikmeGunu > 0
                    ? `<span class="badge badge-red">Gecikmiş (${f.GecikmeGunu}g)</span>`
                    : `<span class="badge badge-amber">Bekliyor</span>`;
              }
              return `<tr>
                <td class="mono"><strong>${esc(f.Donem)}</strong><div class="cell-sub">#${f.FaturaID}</div></td>
                <td>
                  <div class="cell-primary">${esc(f.AboneAdi)}</div>
                  <div class="cell-sub">${esc(f.Ilce)} • <span class="mono">${esc(f.SayacSeriNo)}</span></div>
                </td>
                <td class="num mono">${fmtNum(f.TuketimM3)} m³<div class="cell-sub">${fmtMoney(f.BirimFiyat)}/m³</div></td>
                <td class="num mono">${fmtMoney(f.ToplamTutar)}<div class="cell-sub">${fmtMoney(f.SuTutari)} + ${fmtMoney(f.AtikSuTutari)}</div></td>
                <td class="num mono">${fmtMoney(f.GecikmeZammi)}</td>
                <td class="num mono"><strong>${fmtMoney(f.GenelToplam)}</strong></td>
                <td class="mono">${esc(f.SonOdemeTarihi)}</td>
                <td>${badge}</td>
                <td class="num">
                  ${
                    f.OdendiMi
                      ? `<span class="cell-sub mono">${esc(f.MakbuzNo || "")}</span>`
                      : `<button class="btn btn-sm btn-primary" onclick="openOdemeModal(${f.FaturaID}, '${esc(f.AboneAdi)}', ${f.ToplamTutar}, ${f.GecikmeZammi}, ${f.GecikmeGunu})">Tahsil Et</button>`
                  }
                </td>
              </tr>`;
            })
            .join("")}
        </tbody>
      </table>`
    : `<div class="empty-state">Seçili filtrelere ait fatura bulunamadı.</div>`;
}

async function loadOdemeler() {
  const rows = await api("/api/odemeler");
  document.getElementById("odemelerTable").innerHTML = `<table>
    <thead>
      <tr>
        <th>Makbuz No</th>
        <th>Dönem / Abone</th>
        <th>Kanal</th>
        <th class="num">Anapara</th>
        <th class="num">Gecikme Zammı</th>
        <th class="num">Toplam Tahsilat</th>
        <th>Ödeme Tarihi</th>
      </tr>
    </thead>
    <tbody>
      ${rows
        .map(
          (o) => `<tr>
            <td class="mono"><strong>${esc(o.MakbuzNo)}</strong></td>
            <td>
              <div class="cell-primary">${esc(o.AboneAdi)}</div>
              <div class="cell-sub">${esc(o.Donem)} • ${esc(o.Ilce)}</div>
            </td>
            <td><span class="badge badge-blue">${esc(o.OdemeKanali)}</span></td>
            <td class="num mono">${fmtMoney(o.OdemeTutari)}</td>
            <td class="num mono">${fmtMoney(o.GecikmeZammi)}</td>
            <td class="num mono"><strong>${fmtMoney(o.ToplamTahsilat)}</strong></td>
            <td class="mono">${esc(o.OdemeTarihi)}</td>
          </tr>`
        )
        .join("")}
    </tbody>
  </table>`;
}

function openFaturaModal() {
  const html = `
    <form onsubmit="submitFatura(event)">
      <div class="form-grid">
        <div class="form-group full">
          <label>Aktif Sayaç Seçin *</label>
          <select class="select" name="SayacID" id="fatSayacSelect" onchange="updateFaturaPreview()" required>
            ${state.sayaclar
              .map(
                (s) =>
                  `<option value="${s.SayacID}" data-endeks="${s.SonEndeks}" data-fiyat="${s.BirimFiyat}" data-oran="${s.AtikSuOrani}">${esc(s.SeriNo)} — ${esc(s.AboneAdi)} (${esc(s.AboneTuru)} | Son: ${fmtNum(s.SonEndeks)} m³)</option>`
              )
              .join("")}
          </select>
        </div>
        <div class="form-group">
          <label>Fatura Dönemi (YYYY-AA) *</label>
          <input class="input mono" name="Donem" value="2027-01" pattern="\\d{4}-(0[1-9]|1[0-2])" required />
        </div>
        <div class="form-group">
          <label>Yeni Son Endeks (m³) *</label>
          <input class="input mono" type="number" step="0.01" name="SonEndeks" id="fatSonEndeks" oninput="updateFaturaPreview()" required />
        </div>
        <div class="form-group">
          <label>Vade Gün Sayısı</label>
          <input class="input mono" type="number" min="1" max="60" name="VadeGun" value="20" required />
        </div>
        <div class="form-group full">
          <div class="preview-box" id="faturaPreview"></div>
        </div>
      </div>
      <div class="form-actions">
        <button type="button" class="btn btn-secondary" onclick="closeModal()">Vazgeç</button>
        <button type="submit" class="btn btn-primary">Fatura Oluştur (sp_FaturaOlustur)</button>
      </div>
    </form>
  `;
  openModal("Endeks Girişi ve Fatura Oluşturma", html);
  const sel = document.getElementById("fatSayacSelect");
  const cur = Number(sel.selectedOptions[0]?.dataset.endeks || 0);
  document.getElementById("fatSonEndeks").value = (cur + 12).toFixed(2);
  updateFaturaPreview();
}

function updateFaturaPreview() {
  const sel = document.getElementById("fatSayacSelect");
  const opt = sel.selectedOptions[0];
  if (!opt) return;
  const ilk = Number(opt.dataset.endeks);
  const fiyat = Number(opt.dataset.fiyat);
  const oran = Number(opt.dataset.oran);
  const son = Number(document.getElementById("fatSonEndeks").value || 0);
  const tuketim = Math.max(0, son - ilk);
  const su = tuketim * fiyat;
  const atik = su * oran;
  const toplam = su + atik;

  document.getElementById("faturaPreview").innerHTML = `
    <div><div class="cell-sub">Tüketim</div><strong class="mono">${fmtNum(tuketim)} m³</strong></div>
    <div><div class="cell-sub">Su + Atık Su</div><strong class="mono">${fmtMoney(su)} + ${fmtMoney(atik)}</strong></div>
    <div><div class="cell-sub">Tahmini Toplam</div><strong class="mono" style="color:#0284c7">${fmtMoney(toplam)}</strong></div>
  `;
}

async function submitFatura(e) {
  e.preventDefault();
  const fd = new FormData(e.target);
  const payload = {
    SayacID: Number(fd.get("SayacID")),
    Donem: fd.get("Donem"),
    SonEndeks: Number(fd.get("SonEndeks")),
    VadeGun: Number(fd.get("VadeGun")),
  };
  try {
    const res = await api("/api/faturalar", { method: "POST", body: JSON.stringify(payload) });
    closeModal();
    showToast(res.message, "success");
    await loadLookups();
    await loadActiveTab();
  } catch (err) {
    showToast(err.message, "error");
  }
}

function openOdemeModal(faturaId, aboneAdi, anapara, zam, gun) {
  const html = `
    <form onsubmit="submitOdeme(event, ${faturaId})">
      <div class="preview-box" style="margin-bottom:16px">
        <div><div class="cell-sub">Abone</div><strong>${esc(aboneAdi)}</strong></div>
        <div><div class="cell-sub">Anapara + Gecikme (${gun}g)</div><strong class="mono">${fmtMoney(anapara)} + ${fmtMoney(zam)}</strong></div>
        <div><div class="cell-sub">Tahsil Edilecek</div><strong class="mono" style="color:#059669">${fmtMoney(anapara + zam)}</strong></div>
      </div>
      <div class="form-grid">
        <div class="form-group">
          <label>Ödeme Kanalı *</label>
          <select class="select" name="OdemeKanali" required>
            <option value="Vezne">Vezne</option>
            <option value="Mobil Uygulama">Mobil Uygulama</option>
            <option value="İnternet Bankacılığı">İnternet Bankacılığı</option>
            <option value="Otomatik Ödeme">Otomatik Ödeme</option>
            <option value="e-Devlet">e-Devlet</option>
          </select>
        </div>
        <div class="form-group">
          <label>Makbuz No (Boş bırakılırsa otomatik üretilir)</label>
          <input class="input mono" name="MakbuzNo" placeholder="Otomatik" />
        </div>
      </div>
      <div class="form-actions">
        <button type="button" class="btn btn-secondary" onclick="closeModal()">Vazgeç</button>
        <button type="submit" class="btn btn-success">Tahsilatı Onayla (sp_FaturaOdemeAl)</button>
      </div>
    </form>
  `;
  openModal(`Fatura Tahsilatı — #${faturaId}`, html);
}

async function submitOdeme(e, faturaId) {
  e.preventDefault();
  const fd = new FormData(e.target);
  try {
    const res = await api(`/api/faturalar/${faturaId}/odeme`, {
      method: "POST",
      body: JSON.stringify({
        OdemeKanali: fd.get("OdemeKanali"),
        MakbuzNo: fd.get("MakbuzNo") || null,
      }),
    });
    closeModal();
    showToast(res.message, "success");
    await loadActiveTab();
  } catch (err) {
    showToast(err.message, "error");
  }
}

// ============================================================================
// 4. ARIZALAR & SLA
// ============================================================================
async function loadArizalar() {
  const durum = document.getElementById("arizaDurumFilter").value;
  const qs = durum ? `?durum=${encodeURIComponent(durum)}` : "";
  const rows = await api(`/api/arizalar${qs}`);

  document.getElementById("arizalarTable").innerHTML = rows.length
    ? `<table>
        <thead>
          <tr>
            <th>#</th>
            <th>Arıza Türü / Kategori</th>
            <th>Öncelik</th>
            <th>Konum / Bildiren</th>
            <th>Ekip</th>
            <th>Durum / SLA</th>
            <th class="num">Maliyet</th>
            <th></th>
          </tr>
        </thead>
        <tbody>
          ${rows
            .map((a) => {
              const prioClass =
                a.Oncelik === "Acil" ? "badge-red" : a.Oncelik === "Yüksek" ? "badge-amber" : "badge-blue";
              const slaClass = a.SLADurumu.includes("Aşıldı")
                ? "badge-red"
                : a.SLADurumu.includes("İçinde")
                ? "badge-green"
                : "badge-slate";
              const canResolve = a.Durum === "Açık" || a.Durum === "İnceleniyor";
              return `<tr>
                <td class="mono">${a.ArizaID}</td>
                <td>
                  <div class="cell-primary">${esc(a.ArizaTuru)}</div>
                  <div class="cell-sub">${esc(a.Kategori)} • Hedef ${a.HedefCozumSaat} saat</div>
                </td>
                <td><span class="badge ${prioClass}">${esc(a.Oncelik)}</span></td>
                <td>
                  <div>${esc(a.Ilce)} — ${esc(a.Adres)}</div>
                  <div class="cell-sub">${esc(a.BildirenAbone)}</div>
                </td>
                <td>${esc(a.AtananEkip)}</td>
                <td>
                  <div><strong>${esc(a.Durum)}</strong></div>
                  <span class="badge ${slaClass}" style="margin-top:3px">${esc(a.SLADurumu)} (${a.GecenSaat}s)</span>
                </td>
                <td class="num mono">${fmtMoney(a.ToplamMaliyet)}</td>
                <td class="num">
                  ${canResolve ? `<button class="btn btn-sm btn-success" onclick="openArizaCozModal(${a.ArizaID}, '${esc(a.ArizaTuru)}')">Çöz</button>` : ""}
                </td>
              </tr>`;
            })
            .join("")}
        </tbody>
      </table>`
    : `<div class="empty-state">Arıza kaydı bulunamadı.</div>`;
}

function openArizaModal() {
  const html = `
    <form onsubmit="submitAriza(event)">
      <div class="form-grid">
        <div class="form-group">
          <label>Arıza Türü *</label>
          <select class="select" name="ArizaTurID" required>
            ${state.arizaTurleri
              .map((t) => `<option value="${t.ArizaTurID}">[${esc(t.Kategori)}] ${esc(t.TurAdi)} (${esc(t.VarsayilanOncelik)} - ${t.HedefCozumSaat}s)</option>`)
              .join("")}
          </select>
        </div>
        <div class="form-group">
          <label>İlçe *</label>
          <select class="select" name="Ilce" required>
            ${ILCELER.map((i) => `<option value="${i}">${i}</option>`).join("")}
          </select>
        </div>
        <div class="form-group full">
          <label>Adres *</label>
          <input class="input" name="Adres" required placeholder="Mahalle, cadde, sokak ve konum tarifi" />
        </div>
        <div class="form-group full">
          <label>Açıklama</label>
          <textarea class="textarea" rows="3" name="Aciklama" placeholder="Arıza detaylarını yazın..."></textarea>
        </div>
        <div class="form-group full">
          <label style="display:flex;align-items:center;gap:8px;cursor:pointer">
            <input type="checkbox" name="OtomatikEkipAta" checked />
            Bölgedeki en müsait saha ekibini otomatik ata (<code>sp_ArizaKaydiAc</code>)
          </label>
        </div>
      </div>
      <div class="form-actions">
        <button type="button" class="btn btn-secondary" onclick="closeModal()">Vazgeç</button>
        <button type="submit" class="btn btn-primary">Arıza Kaydı Aç</button>
      </div>
    </form>
  `;
  openModal("Yeni Arıza Bildirimi", html);
}

async function submitAriza(e) {
  e.preventDefault();
  const fd = new FormData(e.target);
  try {
    const res = await api("/api/arizalar", {
      method: "POST",
      body: JSON.stringify({
        AboneID: null,
        ArizaTurID: Number(fd.get("ArizaTurID")),
        Ilce: fd.get("Ilce"),
        Adres: fd.get("Adres"),
        Aciklama: fd.get("Aciklama") || null,
        OtomatikEkipAta: fd.get("OtomatikEkipAta") === "on",
      }),
    });
    closeModal();
    showToast(`${res.message} (${res.ariza?.AtananEkip || ""})`, "success");
    await loadActiveTab();
  } catch (err) {
    showToast(err.message, "error");
  }
}

function openArizaCozModal(arizaId, tur) {
  const html = `
    <form onsubmit="submitArizaCoz(event, ${arizaId})">
      <div class="form-grid">
        <div class="form-group">
          <label>Müdahale Eden Ekip *</label>
          <select class="select" name="EkipID" required>
            ${state.ekipler.map((e) => `<option value="${e.EkipID}">${esc(e.EkipAdi)} (${esc(e.Bolge)})</option>`).join("")}
          </select>
        </div>
        <div class="form-group">
          <label>Toplam Müdahale Maliyeti (₺)</label>
          <input class="input mono" type="number" step="0.01" min="0" name="Maliyet" value="1500.00" required />
        </div>
        <div class="form-group full">
          <label>Yapılan İşlem *</label>
          <textarea class="textarea" rows="3" name="YapilanIslem" required placeholder="Örn: Patlayan boru kelepçe ile onarıldı, basınç testi tamamlandı."></textarea>
        </div>
        <div class="form-group full">
          <label>Kullanılan Malzeme</label>
          <input class="input" name="KullanilanMalzeme" placeholder="Örn: DN150 Tamir Kelepçesi, EPDM Conta" />
        </div>
      </div>
      <div class="form-actions">
        <button type="button" class="btn btn-secondary" onclick="closeModal()">Vazgeç</button>
        <button type="submit" class="btn btn-success">Arızayı Çözüldü Olarak Kapat (sp_ArizaCoz)</button>
      </div>
    </form>
  `;
  openModal(`Arıza Çözüm & Müdahale — #${arizaId} (${tur})`, html);
}

async function submitArizaCoz(e, arizaId) {
  e.preventDefault();
  const fd = new FormData(e.target);
  try {
    const res = await api(`/api/arizalar/${arizaId}/coz`, {
      method: "POST",
      body: JSON.stringify({
        EkipID: Number(fd.get("EkipID")),
        YapilanIslem: fd.get("YapilanIslem"),
        KullanilanMalzeme: fd.get("KullanilanMalzeme") || null,
        Maliyet: Number(fd.get("Maliyet") || 0),
      }),
    });
    closeModal();
    showToast(res.message, "success");
    await loadActiveTab();
  } catch (err) {
    showToast(err.message, "error");
  }
}

// ============================================================================
// 5. BAKIM PLANLARI
// ============================================================================
async function loadBakim() {
  const rows = await api("/api/bakim");
  document.getElementById("bakimTable").innerHTML = `<table>
    <thead>
      <tr>
        <th>Bakım Başlığı</th>
        <th>Hat Türü</th>
        <th>Konum</th>
        <th>Sorumlu Ekip</th>
        <th>Planlanan / Tamamlanma</th>
        <th>Durum</th>
        <th></th>
      </tr>
    </thead>
    <tbody>
      ${rows
        .map((b) => {
          const dClass =
            b.Durum === "Tamamlandı"
              ? "badge-green"
              : b.Durum === "Devam Ediyor"
              ? "badge-blue"
              : b.Durum === "Ertelendi"
              ? "badge-red"
              : "badge-amber";
          return `<tr>
            <td>
              <div class="cell-primary">${esc(b.Baslik)}</div>
              <div class="cell-sub">${esc(b.Notlar || "")}</div>
            </td>
            <td><span class="badge badge-slate">${esc(b.HatTuru)}</span></td>
            <td>${esc(b.Ilce)}<div class="cell-sub">${esc(b.Mahalle || "-")}</div></td>
            <td>${esc(b.EkipAdi)}</td>
            <td class="mono">${esc(b.PlanlananTarih)}<div class="cell-sub">${b.TamamlanmaTarihi ? "Bitiş: " + esc(b.TamamlanmaTarihi) : "-"}</div></td>
            <td><span class="badge ${dClass}">${esc(b.Durum)}</span></td>
            <td class="num">
              ${
                b.Durum !== "Tamamlandı"
                  ? `<button class="btn btn-sm btn-success" onclick="updateBakimDurum(${b.BakimID}, 'Tamamlandı')">Tamamla</button>`
                  : ""
              }
            </td>
          </tr>`;
        })
        .join("")}
    </tbody>
  </table>`;
}

function openBakimModal() {
  const html = `
    <form onsubmit="submitBakim(event)">
      <div class="form-grid">
        <div class="form-group full">
          <label>Bakım Başlığı *</label>
          <input class="input" name="Baslik" required placeholder="Örn: Kış Dönemi Ana Kolektör Temizliği" />
        </div>
        <div class="form-group">
          <label>Hat Türü *</label>
          <select class="select" name="HatTuru" required>
            <option value="Kanalizasyon Hattı">Kanalizasyon Hattı</option>
            <option value="İçme Suyu Hattı">İçme Suyu Hattı</option>
            <option value="Yağmur Suyu Hattı">Yağmur Suyu Hattı</option>
            <option value="Terfi Merkezi">Terfi Merkezi</option>
          </select>
        </div>
        <div class="form-group">
          <label>Sorumlu Ekip *</label>
          <select class="select" name="EkipID" required>
            ${state.ekipler.map((e) => `<option value="${e.EkipID}">${esc(e.EkipAdi)}</option>`).join("")}
          </select>
        </div>
        <div class="form-group">
          <label>İlçe *</label>
          <select class="select" name="Ilce" required>
            ${ILCELER.map((i) => `<option value="${i}">${i}</option>`).join("")}
          </select>
        </div>
        <div class="form-group">
          <label>Mahalle</label>
          <input class="input" name="Mahalle" />
        </div>
        <div class="form-group">
          <label>Planlanan Tarih *</label>
          <input class="input mono" type="date" name="PlanlananTarih" value="2026-12-28" required />
        </div>
        <div class="form-group full">
          <label>Notlar</label>
          <textarea class="textarea" rows="2" name="Notlar"></textarea>
        </div>
      </div>
      <div class="form-actions">
        <button type="button" class="btn btn-secondary" onclick="closeModal()">Vazgeç</button>
        <button type="submit" class="btn btn-primary">Planı Kaydet</button>
      </div>
    </form>
  `;
  openModal("Yeni Periyodik Bakım Planı", html);
}

async function submitBakim(e) {
  e.preventDefault();
  const fd = new FormData(e.target);
  try {
    const res = await api("/api/bakim", {
      method: "POST",
      body: JSON.stringify({
        Baslik: fd.get("Baslik"),
        HatTuru: fd.get("HatTuru"),
        Ilce: fd.get("Ilce"),
        Mahalle: fd.get("Mahalle") || null,
        EkipID: Number(fd.get("EkipID")),
        PlanlananTarih: fd.get("PlanlananTarih"),
        Notlar: fd.get("Notlar") || null,
      }),
    });
    closeModal();
    showToast(res.message, "success");
    await loadBakim();
  } catch (err) {
    showToast(err.message, "error");
  }
}

async function updateBakimDurum(bakimId, durum) {
  try {
    const res = await api(`/api/bakim/${bakimId}/durum`, {
      method: "PATCH",
      body: JSON.stringify({ Durum: durum }),
    });
    showToast(res.message, "success");
    await loadBakim();
  } catch (err) {
    showToast(err.message, "error");
  }
}

// ============================================================================
// 6. EKIPLER
// ============================================================================
async function loadEkipler() {
  const rows = await api("/api/ekipler");
  state.ekipler = rows;
  document.getElementById("ekiplerTable").innerHTML = `<table>
    <thead>
      <tr>
        <th>Ekip Adı / Sorumlu</th>
        <th>Bölge</th>
        <th class="num">Toplam Arıza</th>
        <th class="num">Çözülen / Aktif</th>
        <th class="num">Ort. Çözüm</th>
        <th class="num">Müdahale Maliyeti</th>
        <th class="num">Bakım (Biten / Açık)</th>
      </tr>
    </thead>
    <tbody>
      ${rows
        .map(
          (e) => `<tr>
            <td>
              <div class="cell-primary">${esc(e.EkipAdi)}</div>
              <div class="cell-sub">${esc(e.SorumluKisi)}</div>
            </td>
            <td><span class="badge badge-blue">${esc(e.Bolge)}</span></td>
            <td class="num mono">${e.ToplamAtananAriza}</td>
            <td class="num mono"><span style="color:#059669">${e.CozulenAriza}</span> / <span style="color:#d97706">${e.AktifAriza}</span></td>
            <td class="num mono">${e.OrtalamaCozumDakika !== null ? fmtNum(e.OrtalamaCozumDakika, 0) + " dk" : "-"}</td>
            <td class="num mono"><strong>${fmtMoney(e.ToplamMudahaleMaliyeti)}</strong></td>
            <td class="num mono">${e.TamamlananBakimSayisi} / ${e.PlanlananVeyaDevamEdenBakim}</td>
          </tr>`
        )
        .join("")}
    </tbody>
  </table>`;
}

// ============================================================================
// 7. TARIFELER & AUDIT LOG
// ============================================================================
async function loadTarifeler() {
  const [tarifeler, loglar] = await Promise.all([
    api("/api/tarifeler"),
    api("/api/tarife-gecmisi"),
  ]);
  state.tarifeler = tarifeler;

  document.getElementById("tarifelerGrid").innerHTML = tarifeler
    .map(
      (t) => `
      <form class="tariff-card" onsubmit="submitTarife(event, ${t.TurID})">
        <div class="tariff-name">${esc(t.TurAdi)}</div>
        <div class="form-group">
          <label>Birim Fiyat (₺ / m³)</label>
          <input class="input mono" type="number" step="0.01" min="0.01" name="BirimFiyat" value="${t.BirimFiyat.toFixed(2)}" required />
        </div>
        <div class="form-group">
          <label>Atık Su Oranı (0.00 - 1.00)</label>
          <input class="input mono" type="number" step="0.01" min="0" max="1" name="AtikSuOrani" value="${t.AtikSuOrani.toFixed(2)}" required />
        </div>
        <button type="submit" class="btn btn-primary btn-sm">Güncelle &amp; Logla</button>
      </form>`
    )
    .join("");

  document.getElementById("tarifeGecmisiTable").innerHTML = `<table>
    <thead>
      <tr>
        <th>Log #</th>
        <th>Abone Türü</th>
        <th class="num">Eski → Yeni Fiyat</th>
        <th class="num">Değişim</th>
        <th class="num">Atık Su Oranı</th>
        <th>Değiştiren</th>
        <th>Tarih</th>
        <th>Açıklama</th>
      </tr>
    </thead>
    <tbody>
      ${loglar
        .map(
          (l) => `<tr>
            <td class="mono">${l.LogID}</td>
            <td class="cell-primary">${esc(l.AboneTuru)}</td>
            <td class="num mono">${fmtMoney(l.EskiBirimFiyat)} → <strong>${fmtMoney(l.YeniBirimFiyat)}</strong></td>
            <td class="num"><span class="badge ${l.DegisimYuzde >= 0 ? "badge-amber" : "badge-green"}">${l.DegisimYuzde >= 0 ? "+" : ""}${fmtNum(l.DegisimYuzde, 1)}%</span></td>
            <td class="num mono">${fmtNum(l.EskiAtikSuOrani, 2)} → ${fmtNum(l.YeniAtikSuOrani, 2)}</td>
            <td class="mono">${esc(l.DegistirenKullanici)}</td>
            <td class="mono">${esc(l.DegisiklikTarihi)}</td>
            <td>${esc(l.Aciklama || "")}</td>
          </tr>`
        )
        .join("")}
    </tbody>
  </table>`;
}

async function submitTarife(e, turId) {
  e.preventDefault();
  const fd = new FormData(e.target);
  try {
    const res = await api(`/api/tarifeler/${turId}`, {
      method: "PUT",
      body: JSON.stringify({
        BirimFiyat: Number(fd.get("BirimFiyat")),
        AtikSuOrani: Number(fd.get("AtikSuOrani")),
      }),
    });
    showToast(res.message, "success");
    await loadLookups();
    await loadTarifeler();
  } catch (err) {
    showToast(err.message, "error");
  }
}

// ============================================================================
// EVENT WIRING
// ============================================================================
document.getElementById("navMenu").addEventListener("click", (e) => {
  const btn = e.target.closest(".nav-item");
  if (btn) switchTab(btn.dataset.tab);
});

document.getElementById("refreshBtn").addEventListener("click", () => {
  loadActiveTab();
  showToast(
    state.mode === "live" ? "Veriler SQL Server'dan yenilendi." : "Demo verileri yenilendi.",
    "info"
  );
});

document.getElementById("modalBackdrop").addEventListener("click", (e) => {
  if (e.target.id === "modalBackdrop") closeModal();
});

["aboneSearch", "aboneIlceFilter", "aboneTipFilter"].forEach((id) => {
  document.getElementById(id).addEventListener("input", () => loadAboneler());
});
["faturaDonemFilter", "faturaDurumFilter", "faturaIlceFilter"].forEach((id) => {
  document.getElementById(id).addEventListener("change", () => loadFaturalar());
});
document.getElementById("arizaDurumFilter").addEventListener("change", () => loadArizalar());

(async function bootstrap() {
  await detectBackendMode();
  await loadLookups();
  switchTab("dashboard");
})();
