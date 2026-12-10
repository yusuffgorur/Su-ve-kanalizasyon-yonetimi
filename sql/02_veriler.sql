USE SuKanalizasyonDB;
GO

SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

-- ============================================================================
-- 1. ABONE TURLERI VE 2026 SU / ATIK SU TARIFELERI
-- ============================================================================
INSERT INTO AboneTurleri (TurAdi, BirimFiyat, AtikSuOrani) VALUES
(N'Mesken', 28.50, 0.50),
(N'Ticari', 58.00, 0.50),
(N'Sanayi', 74.50, 0.60),
(N'Kamu Kurumu', 34.00, 0.30);
GO

-- Tarife degisiklik gecmisi (Ekim 2026 tarife guncellemesi log kayitlari)
INSERT INTO TarifeGecmisi (TurID, EskiBirimFiyat, YeniBirimFiyat, EskiAtikSuOrani, YeniAtikSuOrani, DegistirenKullanici, DegisiklikTarihi, Aciklama) VALUES
(1, 25.00, 28.50, 0.50, 0.50, N'KASKI\tarife_admin', '2026-10-01 00:05:00', N'2026 4. çeyrek TÜFE güncellemesi - Mesken'),
(2, 52.00, 58.00, 0.50, 0.50, N'KASKI\tarife_admin', '2026-10-01 00:05:05', N'2026 4. çeyrek TÜFE güncellemesi - Ticari'),
(3, 68.00, 74.50, 0.60, 0.60, N'KASKI\tarife_admin', '2026-10-01 00:05:10', N'2026 4. çeyrek enerji ve işletme maliyeti güncellemesi - Sanayi'),
(4, 30.00, 34.00, 0.30, 0.30, N'KASKI\tarife_admin', '2026-10-01 00:05:15', N'2026 4. çeyrek tarife güncellemesi - Kamu Kurumu');
GO

-- ============================================================================
-- 2. ABONELER (Kayseri 6 ilce - 10 Bireysel + 6 Kurumsal, sentetik kimlik no)
-- ============================================================================
INSERT INTO Aboneler (AboneTipi, Ad, Soyad, Unvan, TCKN, VergiNo, Telefon, Eposta, Adres, Ilce, Mahalle, TurID, KayitTarihi, Durum) VALUES
(N'Bireysel', N'Ahmet',   N'Yılmaz',     NULL, '42599572520',  NULL, '05324182910', N'ahmet.yilmaz@ornek.com',   N'Eşref Bitlis Bulvarı No:42 D:7',           N'Melikgazi', N'Alpaslan',         1, '2021-03-08 10:15:00', 1),
(N'Bireysel', N'Fatma',   N'Karahan',    NULL, '71486938118',  NULL, '05336291405', N'fatma.karahan@ornek.com',  N'Kışla Cad. Çınar Apt. No:18 D:3',          N'Melikgazi', N'Köşk',             1, '2023-05-10 14:20:00', 1),
(N'Bireysel', N'Mehmet',  N'Kaya',       NULL, '19373293704',  NULL, '05427813324', N'mehmet.kaya@ornek.com',    N'Sivas Bulvarı No:114 D:9',                 N'Kocasinan', N'Fevziçakmak',      1, '2022-08-19 09:40:00', 1),
(N'Bireysel', N'Zeynep',  N'Arslan',     NULL, '48160559266',  NULL, '05059124481', N'zeynep.arslan@ornek.com',  N'İstasyon Cad. Güneş Sitesi B Blok D:11',   N'Kocasinan', N'Sahabiye',         1, '2024-04-02 11:05:00', 1),
(N'Bireysel', N'Ayşe',    N'Çelik',      NULL, '67057905818',  NULL, '05358472019', N'ayse.celik@ornek.com',     N'Papatya Cad. Park Konutları No:6 D:2',     N'Talas',     N'Mevlana',          1, '2023-09-12 15:30:00', 1),
(N'Bireysel', N'Mustafa', N'Öztürk',     NULL, '15944260472',  NULL, '05442095612', N'mustafa.ozturk@ornek.com', N'Halef Hoca Cad. Erciyes Evleri D:5',       N'Talas',     N'Bahçelievler',     1, '2022-04-25 13:10:00', 1),
(N'Bireysel', N'Emine',   N'Aydın',      NULL, '44731526002',  NULL, '05363198744', N'emine.aydin@ornek.com',    N'Turgut Özal Cad. No:27 D:4',               N'Melikgazi', N'Yıldırım Beyazıt', 1, '2024-06-09 16:00:00', 1),
(N'Bireysel', N'İbrahim', N'Kılıç',      NULL, '62628982632',  NULL, '05387412590', N'ibrahim.kilic@ornek.com',  N'Kayseri Cad. Huzur Apt. No:15 D:6',        N'Hacılar',   N'Aşağı Mahalle',    1, '2023-11-01 09:20:00', 1),
(N'Bireysel', N'Hatice',  N'Doğan',      NULL, '11415237172',  NULL, '05416583902', N'hatice.dogan@ornek.com',   N'Cumhuriyet Meydanı No:31 D:2',             N'Develi',    N'Harman',           1, '2024-08-17 10:50:00', 1),
(N'Bireysel', N'Hasan',   N'Yıldırım',   NULL, '49302593780', NULL, '05309914270', N'hasan.yildirim@ornek.com', N'Mimarsinan Cad. No:88 D:1',                N'Kocasinan', N'Gevher Nesibe',    1, '2021-07-05 11:30:00', 0),
(N'Kurumsal', N'Murat',   N'Şahin',      N'Şahin Otomotiv ve Servis Ltd. Şti.',     NULL, '7340281945', '03523204410', N'muhasebe@sahinotokys.com',   N'Yeni Sanayi 4. Cadde No:22',               N'Kocasinan', N'Yeni Sanayi',      2, '2023-03-14 08:45:00', 1),
(N'Kurumsal', N'Selin',   N'Aksoy',      N'Anadolu Lezzet Gıda İşletmeleri A.Ş.',   NULL, '6180492731', '03522316680', N'finans@anadolulezzet.com',   N'Atatürk Bulvarı No:95/A',                  N'Melikgazi', N'Alpaslan',         2, '2024-01-20 14:15:00', 1),
(N'Kurumsal', N'Özlem',   N'Demir',      N'Erciyes Tekstil ve Dokuma San. A.Ş.',    NULL, '3890517264', '03523221900', N'teknik@erciyestekstil.com',  N'Kayseri OSB 12. Cadde No:14',              N'Melikgazi', N'Organize Sanayi',  3, '2022-02-07 09:00:00', 1),
(N'Kurumsal', N'Kerem',   N'Polat',      N'İncesu Metal ve Makine İmalat A.Ş.',     NULL, '4920638152', '03526913450', N'isletme@incesumetal.com',    N'İncesu OSB 3. Bulvar No:9',                N'İncesu',    N'Organize Sanayi',  3, '2023-07-17 10:30:00', 1),
(N'Kurumsal', NULL,       NULL,          N'Talas İlçe Sağlık Müdürlüğü',            NULL, '8150349217', '03524371122', N'talas.saglik@kurum.gov.tr',  N'Bahçelievler Mah. Mevlana Cad. No:18',     N'Talas',     N'Bahçelievler',     4, '2021-08-29 08:30:00', 1),
(N'Kurumsal', NULL,       NULL,          N'Melikgazi Şehit Pilot Anadolu Lisesi',   NULL, '9260471835', '03522245570', N'meb.380412@kurum.gov.tr',    N'Köşk Mah. Talas Bulvarı No:64',            N'Melikgazi', N'Köşk',             4, '2022-10-10 09:15:00', 1);
GO

-- ============================================================================
-- 3. SAYACLAR (15 Aktif + 2 Pasif/Degisen sayac)
-- ============================================================================
INSERT INTO Sayaclar (SeriNo, AboneID, MontajTarihi, SonOkumaTarihi, SonEndeks, AktifMi) VALUES
('KASKI-2021-04118', 1, '2021-03-10', '2024-02-15', 412.00, 0),
('KASKI-2024-18402', 1, '2024-02-18', '2026-12-05', 239.00, 1),
('KASKI-2023-11294', 2, '2023-05-12', '2026-12-05', 331.00, 1),
('KASKI-2022-09341', 3, '2022-08-21', '2026-12-05', 385.00, 1),
('KASKI-2024-21055', 4, '2024-04-04', '2026-12-05', 174.50, 1),
('KASKI-2023-14780', 5, '2023-09-14', '2026-12-05', 217.00, 1),
('KASKI-2022-07823', 6, '2022-04-28', '2026-12-05', 486.00, 1),
('KASKI-2024-23910', 7, '2024-06-11', '2026-12-05', 112.00, 1),
('KASKI-2023-16304', 8, '2023-11-03', '2026-12-05', 227.00, 1),
('KASKI-2024-25112', 9, '2024-08-19', '2026-12-05', 83.00, 1),
('KASKI-2021-05890', 10, '2021-07-07', '2026-09-05', 516.00, 0),
('KASKI-2023-12901', 11, '2023-03-15', '2026-12-05', 905.00, 1),
('KASKI-2024-19640', 12, '2024-01-22', '2026-12-05', 579.50, 1),
('KASKI-2022-06120', 13, '2022-02-09', '2026-12-05', 3082.00, 1),
('KASKI-2023-15220', 14, '2023-07-19', '2026-12-05', 2316.00, 1),
('KASKI-2021-03410', 15, '2021-09-01', '2026-12-05', 1581.00, 1),
('KASKI-2022-08814', 16, '2022-10-12', '2026-12-05', 1145.00, 1);
GO

-- ============================================================================
-- 4. FATURALAR (4 Donem: 2026-09, 2026-10, 2026-11, 2026-12 - 61 Fatura)
-- ============================================================================
INSERT INTO Faturalar (SayacID, Donem, IlkEndeks, SonEndeks, BirimFiyat, AtikSuTutari, ToplamTutar, FaturaTarihi, SonOdemeTarihi, OdendiMi, OdemeTarihi) VALUES
(2, '2026-09', 185.00, 199.50, 25.00, 181.25, 543.75, '2026-09-05', '2026-09-25', 1, '2026-09-11 10:17:00'),
(2, '2026-10', 199.50, 212.50, 28.50, 185.25, 555.75, '2026-10-05', '2026-10-26', 1, '2026-10-12 11:34:00'),
(2, '2026-11', 212.50, 225.00, 28.50, 178.13, 534.38, '2026-11-05', '2026-11-25', 1, '2026-11-13 12:51:00'),
(2, '2026-12', 225.00, 239.00, 28.50, 199.50, 598.50, '2026-12-05', '2026-12-25', 1, '2026-12-08 13:08:00'),
(3, '2026-09', 264.00, 282.00, 25.00, 225.00, 675.00, '2026-09-05', '2026-09-25', 1, '2026-09-15 14:25:00'),
(3, '2026-10', 282.00, 298.50, 28.50, 235.13, 705.38, '2026-10-05', '2026-10-26', 1, '2026-10-16 15:42:00'),
(3, '2026-11', 298.50, 313.50, 28.50, 213.75, 641.25, '2026-11-05', '2026-11-25', 0, NULL),
(3, '2026-12', 313.50, 331.00, 28.50, 249.38, 748.13, '2026-12-05', '2026-12-25', 0, NULL),
(4, '2026-09', 340.00, 351.00, 25.00, 137.50, 412.50, '2026-09-05', '2026-09-25', 1, '2026-09-19 09:33:00'),
(4, '2026-10', 351.00, 361.50, 28.50, 149.63, 448.88, '2026-10-05', '2026-10-26', 1, '2026-10-20 10:50:00'),
(4, '2026-11', 361.50, 373.50, 28.50, 171.00, 513.00, '2026-11-05', '2026-11-25', 1, '2026-11-21 11:07:00'),
(4, '2026-12', 373.50, 385.00, 28.50, 163.88, 491.63, '2026-12-05', '2026-12-25', 1, '2026-12-07 12:24:00'),
(5, '2026-09', 96.00, 117.00, 25.00, 262.50, 787.50, '2026-09-05', '2026-09-25', 1, '2026-09-29 16:49:00'),
(5, '2026-10', 117.00, 136.50, 28.50, 277.88, 833.63, '2026-10-05', '2026-10-26', 1, '2026-10-10 14:58:00'),
(5, '2026-11', 136.50, 154.50, 28.50, 256.50, 769.50, '2026-11-05', '2026-11-25', 1, '2026-11-11 15:15:00'),
(5, '2026-12', 154.50, 174.50, 28.50, 285.00, 855.00, '2026-12-05', '2026-12-25', 0, NULL),
(6, '2026-09', 178.00, 187.50, 25.00, 118.75, 356.25, '2026-09-05', '2026-09-25', 1, '2026-09-13 17:49:00'),
(6, '2026-10', 187.50, 197.50, 28.50, 142.50, 427.50, '2026-10-05', '2026-10-26', 0, NULL),
(6, '2026-11', 197.50, 206.50, 28.50, 128.25, 384.75, '2026-11-05', '2026-11-25', 0, NULL),
(6, '2026-12', 206.50, 217.00, 28.50, 149.63, 448.88, '2026-12-05', '2026-12-25', 0, NULL),
(7, '2026-09', 425.00, 441.00, 25.00, 200.00, 600.00, '2026-09-05', '2026-09-25', 1, '2026-09-17 12:57:00'),
(7, '2026-10', 441.00, 456.00, 28.50, 213.75, 641.25, '2026-10-05', '2026-10-26', 1, '2026-10-18 13:14:00'),
(7, '2026-11', 456.00, 470.50, 28.50, 206.63, 619.88, '2026-11-05', '2026-11-25', 1, '2026-11-19 14:31:00'),
(7, '2026-12', 470.50, 486.00, 28.50, 220.88, 662.63, '2026-12-05', '2026-12-25', 1, '2026-12-07 15:48:00'),
(8, '2026-09', 62.00, 75.00, 25.00, 162.50, 487.50, '2026-09-05', '2026-09-25', 1, '2026-09-21 16:05:00'),
(8, '2026-10', 75.00, 87.00, 28.50, 171.00, 513.00, '2026-10-05', '2026-10-26', 1, '2026-10-31 15:38:00'),
(8, '2026-11', 87.00, 98.50, 28.50, 163.88, 491.63, '2026-11-05', '2026-11-25', 1, '2026-11-23 09:39:00'),
(8, '2026-12', 98.50, 112.00, 28.50, 192.38, 577.13, '2026-12-05', '2026-12-25', 0, NULL),
(9, '2026-09', 144.00, 166.50, 25.00, 281.25, 843.75, '2026-09-05', '2026-09-25', 1, '2026-09-11 11:13:00'),
(9, '2026-10', 166.50, 186.50, 28.50, 285.00, 855.00, '2026-10-05', '2026-10-26', 1, '2026-10-12 12:30:00'),
(9, '2026-11', 186.50, 206.00, 28.50, 277.88, 833.63, '2026-11-05', '2026-11-25', 1, '2026-11-28 13:43:00'),
(9, '2026-12', 206.00, 227.00, 28.50, 299.25, 897.75, '2026-12-05', '2026-12-25', 0, NULL),
(10, '2026-09', 48.00, 56.50, 25.00, 106.25, 318.75, '2026-09-05', '2026-09-25', 1, '2026-09-15 15:21:00'),
(10, '2026-10', 56.50, 65.50, 28.50, 128.25, 384.75, '2026-10-05', '2026-10-26', 1, '2026-10-16 16:38:00'),
(10, '2026-11', 65.50, 73.50, 28.50, 114.00, 342.00, '2026-11-05', '2026-11-25', 1, '2026-11-17 17:55:00'),
(10, '2026-12', 73.50, 83.00, 28.50, 135.38, 406.13, '2026-12-05', '2026-12-25', 0, NULL),
(11, '2026-09', 510.00, 516.00, 25.00, 75.00, 225.00, '2026-09-05', '2026-09-25', 0, NULL),
(12, '2026-09', 680.00, 734.00, 52.00, 1404.00, 4212.00, '2026-09-05', '2026-09-25', 1, '2026-09-29 13:14:00'),
(12, '2026-10', 734.00, 792.00, 58.00, 1682.00, 5046.00, '2026-10-05', '2026-10-26', 1, '2026-10-21 12:03:00'),
(12, '2026-11', 792.00, 844.00, 58.00, 1508.00, 4524.00, '2026-11-05', '2026-11-25', 0, NULL),
(12, '2026-12', 844.00, 905.00, 58.00, 1769.00, 5307.00, '2026-12-05', '2026-12-25', 0, NULL),
(13, '2026-09', 420.00, 458.50, 52.00, 1001.00, 3003.00, '2026-09-05', '2026-09-25', 1, '2026-09-10 15:54:00'),
(13, '2026-10', 458.50, 499.50, 58.00, 1189.00, 3567.00, '2026-10-05', '2026-10-26', 1, '2026-10-11 16:11:00'),
(13, '2026-11', 499.50, 535.50, 58.00, 1044.00, 3132.00, '2026-11-05', '2026-11-25', 1, '2026-11-12 17:28:00'),
(13, '2026-12', 535.50, 579.50, 58.00, 1276.00, 3828.00, '2026-12-05', '2026-12-25', 1, '2026-12-07 09:45:00'),
(14, '2026-09', 2450.00, 2595.00, 68.00, 5916.00, 15776.00, '2026-09-05', '2026-09-25', 1, '2026-09-14 10:02:00'),
(14, '2026-10', 2595.00, 2757.00, 74.50, 7241.40, 19310.40, '2026-10-05', '2026-10-26', 0, NULL),
(14, '2026-11', 2757.00, 2912.00, 74.50, 6928.50, 18476.00, '2026-11-05', '2026-11-25', 0, NULL),
(14, '2026-12', 2912.00, 3082.00, 74.50, 7599.00, 20264.00, '2026-12-05', '2026-12-25', 0, NULL),
(15, '2026-09', 1820.00, 1938.00, 68.00, 4814.40, 12838.40, '2026-09-05', '2026-09-25', 1, '2026-09-18 14:10:00'),
(15, '2026-10', 1938.00, 2064.00, 74.50, 5632.20, 15019.20, '2026-10-05', '2026-10-26', 1, '2026-10-19 15:27:00'),
(15, '2026-11', 2064.00, 2184.00, 74.50, 5364.00, 14304.00, '2026-11-05', '2026-11-25', 1, '2026-11-20 16:44:00'),
(15, '2026-12', 2184.00, 2316.00, 74.50, 5900.40, 15734.40, '2026-12-05', '2026-12-25', 0, NULL),
(16, '2026-09', 1260.00, 1332.00, 30.00, 648.00, 2808.00, '2026-09-05', '2026-09-25', 1, '2026-09-22 09:18:00'),
(16, '2026-10', 1332.00, 1416.00, 34.00, 856.80, 3712.80, '2026-10-05', '2026-10-26', 1, '2026-10-23 10:35:00'),
(16, '2026-11', 1416.00, 1495.00, 34.00, 805.80, 3491.80, '2026-11-05', '2026-11-25', 1, '2026-11-10 11:52:00'),
(16, '2026-12', 1495.00, 1581.00, 34.00, 877.20, 3801.20, '2026-12-05', '2026-12-25', 1, '2026-12-07 12:09:00'),
(17, '2026-09', 940.00, 988.00, 30.00, 432.00, 1872.00, '2026-09-05', '2026-09-25', 1, '2026-09-12 13:26:00'),
(17, '2026-10', 988.00, 1040.00, 34.00, 530.40, 2298.40, '2026-10-05', '2026-10-26', 1, '2026-10-13 14:43:00'),
(17, '2026-11', 1040.00, 1090.00, 34.00, 510.00, 2210.00, '2026-11-05', '2026-11-25', 1, '2026-11-14 15:00:00'),
(17, '2026-12', 1090.00, 1145.00, 34.00, 561.00, 2431.00, '2026-12-05', '2026-12-25', 0, NULL);
GO

-- ============================================================================
-- 5. ODEMELER (Tum kanallar - zamaninda ve gecikme zamli tahsilatlar)
-- ============================================================================
INSERT INTO Odemeler (FaturaID, OdemeTutari, GecikmeZammi, OdemeKanali, MakbuzNo, OdemeTarihi) VALUES
(1, 543.75, 0.00, N'Otomatik Ödeme', 'MKB-20260911-0001', '2026-09-11 10:17:00'),
(2, 555.75, 0.00, N'İnternet Bankacılığı', 'MKB-20261012-0002', '2026-10-12 11:34:00'),
(3, 534.38, 0.00, N'Vezne', 'MKB-20261113-0003', '2026-11-13 12:51:00'),
(4, 598.50, 0.00, N'e-Devlet', 'MKB-20261208-0004', '2026-12-08 13:08:00'),
(5, 675.00, 0.00, N'Mobil Uygulama', 'MKB-20260915-0005', '2026-09-15 14:25:00'),
(6, 705.38, 0.00, N'Otomatik Ödeme', 'MKB-20261016-0006', '2026-10-16 15:42:00'),
(9, 412.50, 0.00, N'e-Devlet', 'MKB-20260919-0007', '2026-09-19 09:33:00'),
(10, 448.88, 0.00, N'Mobil Uygulama', 'MKB-20261020-0008', '2026-10-20 10:50:00'),
(11, 513.00, 0.00, N'Otomatik Ödeme', 'MKB-20261121-0009', '2026-11-21 11:07:00'),
(12, 491.63, 0.00, N'İnternet Bankacılığı', 'MKB-20261207-0010', '2026-12-07 12:24:00'),
(13, 787.50, 3.15, N'Vezne', 'MKB-20260929-0011', '2026-09-29 16:49:00'),
(14, 833.63, 0.00, N'e-Devlet', 'MKB-20261010-0012', '2026-10-10 14:58:00'),
(15, 769.50, 0.00, N'Mobil Uygulama', 'MKB-20261111-0013', '2026-11-11 15:15:00'),
(17, 356.25, 0.00, N'İnternet Bankacılığı', 'MKB-20260913-0014', '2026-09-13 17:49:00'),
(21, 600.00, 0.00, N'Otomatik Ödeme', 'MKB-20260917-0015', '2026-09-17 12:57:00'),
(22, 641.25, 0.00, N'İnternet Bankacılığı', 'MKB-20261018-0016', '2026-10-18 13:14:00'),
(23, 619.88, 0.00, N'Vezne', 'MKB-20261119-0017', '2026-11-19 14:31:00'),
(24, 662.63, 0.00, N'e-Devlet', 'MKB-20261207-0018', '2026-12-07 15:48:00'),
(25, 487.50, 0.00, N'Mobil Uygulama', 'MKB-20260921-0019', '2026-09-21 16:05:00'),
(26, 513.00, 2.57, N'Otomatik Ödeme', 'MKB-20261031-0020', '2026-10-31 15:38:00'),
(27, 491.63, 0.00, N'İnternet Bankacılığı', 'MKB-20261123-0021', '2026-11-23 09:39:00'),
(29, 843.75, 0.00, N'e-Devlet', 'MKB-20260911-0022', '2026-09-11 11:13:00'),
(30, 855.00, 0.00, N'Mobil Uygulama', 'MKB-20261012-0023', '2026-10-12 12:30:00'),
(31, 833.63, 2.50, N'Otomatik Ödeme', 'MKB-20261128-0024', '2026-11-28 13:43:00'),
(33, 318.75, 0.00, N'Vezne', 'MKB-20260915-0025', '2026-09-15 15:21:00'),
(34, 384.75, 0.00, N'e-Devlet', 'MKB-20261016-0026', '2026-10-16 16:38:00'),
(35, 342.00, 0.00, N'Mobil Uygulama', 'MKB-20261117-0027', '2026-11-17 17:55:00'),
(38, 4212.00, 16.85, N'Vezne', 'MKB-20260929-0028', '2026-09-29 13:14:00'),
(39, 5046.00, 0.00, N'e-Devlet', 'MKB-20261021-0029', '2026-10-21 12:03:00'),
(42, 3003.00, 0.00, N'İnternet Bankacılığı', 'MKB-20260910-0030', '2026-09-10 15:54:00'),
(43, 3567.00, 0.00, N'Vezne', 'MKB-20261011-0031', '2026-10-11 16:11:00'),
(44, 3132.00, 0.00, N'e-Devlet', 'MKB-20261112-0032', '2026-11-12 17:28:00'),
(45, 3828.00, 0.00, N'Mobil Uygulama', 'MKB-20261207-0033', '2026-12-07 09:45:00'),
(46, 15776.00, 0.00, N'Otomatik Ödeme', 'MKB-20260914-0034', '2026-09-14 10:02:00'),
(50, 12838.40, 0.00, N'Mobil Uygulama', 'MKB-20260918-0035', '2026-09-18 14:10:00'),
(51, 15019.20, 0.00, N'Otomatik Ödeme', 'MKB-20261019-0036', '2026-10-19 15:27:00'),
(52, 14304.00, 0.00, N'İnternet Bankacılığı', 'MKB-20261120-0037', '2026-11-20 16:44:00'),
(54, 2808.00, 0.00, N'e-Devlet', 'MKB-20260922-0038', '2026-09-22 09:18:00'),
(55, 3712.80, 0.00, N'Mobil Uygulama', 'MKB-20261023-0039', '2026-10-23 10:35:00'),
(56, 3491.80, 0.00, N'Otomatik Ödeme', 'MKB-20261110-0040', '2026-11-10 11:52:00'),
(57, 3801.20, 0.00, N'İnternet Bankacılığı', 'MKB-20261207-0041', '2026-12-07 12:09:00'),
(58, 1872.00, 0.00, N'Vezne', 'MKB-20260912-0042', '2026-09-12 13:26:00'),
(59, 2298.40, 0.00, N'e-Devlet', 'MKB-20261013-0043', '2026-10-13 14:43:00'),
(60, 2210.00, 0.00, N'Mobil Uygulama', 'MKB-20261114-0044', '2026-11-14 15:00:00');
GO

-- ============================================================================
-- 6. SAHA VE ARIZA EKIPLERI (6 Ilce)
-- ============================================================================
INSERT INTO Ekipler (EkipAdi, SorumluKisi, IletisimTel, Bolge, AktifMi) VALUES
(N'Melikgazi Acil Şebeke Ekibi',   N'Ali Rıza Şimşek',  '05321012233', N'Melikgazi', 1),
(N'Kocasinan Kanal Açma Ekibi',    N'Veli Tekin',       '05321023344', N'Kocasinan', 1),
(N'Talas Arıza ve Sayaç Ekibi',    N'Hasan Koç',        '05321034455', N'Talas',     1),
(N'İncesu OSB Altyapı Ekibi',      N'Kemal Yıldız',     '05321045566', N'İncesu',    1),
(N'Hacılar İçme Suyu Bakım Ekibi', N'Osman Güler',      '05321056677', N'Hacılar',   1),
(N'Develi Şebeke ve Kanal Ekibi',  N'Ramazan Çetin',    '05321067788', N'Develi',    1);
GO

-- ============================================================================
-- 7. ARIZA TURLERI VE SLA HEDEF SURELERI
-- ============================================================================
INSERT INTO ArizaTurleri (TurAdi, Kategori, VarsayilanOncelik, HedefCozumSaat) VALUES
(N'Ana İsale Hattı Patlağı',       N'İçme Suyu',    N'Acil',   4),
(N'Şebeke Basınç Düşüklüğü',       N'İçme Suyu',    N'Yüksek', 8),
(N'Branşman Bağlantı Sızıntısı',   N'İçme Suyu',    N'Normal', 16),
(N'Ana Kanalizasyon Tıkanıklığı',  N'Kanalizasyon', N'Acil',   6),
(N'Bina Gideri Geri Basması',      N'Kanalizasyon', N'Yüksek', 12),
(N'Rögar Kapağı Hasarı',           N'Kanalizasyon', N'Yüksek', 12),
(N'Sayaç Arızası / Okunmama',      N'Sayaç',        N'Normal', 48),
(N'Yağmur Suyu Mazgal Tıkanıklığı', N'Yağmur Suyu', N'Normal', 24);
GO

-- ============================================================================
-- 8. ARIZA KAYITLARI (12 Kayit - Acik, Inceleniyor, Cozuldu, Iptal)
-- ============================================================================
INSERT INTO Arizalar (AboneID, ArizaTurID, Oncelik, Aciklama, Ilce, Adres, BildirimTarihi, Durum, AtananEkipID, CozumTarihi) VALUES
(NULL, 1, N'Acil',   N'Ana bulvar kavşağında 200mm içme suyu hattında patlak ve yol yüzeyine su çıkışı.', N'Melikgazi', N'Alpaslan Mah. Eşref Bitlis Bulvarı Kavşağı', '2026-11-12 06:40:00', N'Çözüldü',     1, '2026-11-12 09:50:00'),
(5,    5, N'Yüksek', N'Apartman ana kanalizasyon bağlantısında geri basma ve koku şikayeti.',              N'Talas',     N'Mevlana Mah. Papatya Cad. Park Konutları',    '2026-11-15 16:20:00', N'Çözüldü',     3, '2026-11-15 18:10:00'),
(NULL, 6, N'Yüksek', N'Ağır tonajlı araç geçişi sonucu rögar kapağı çatlamış, trafik güvenliği riski.',   N'Kocasinan', N'Fevziçakmak Mah. Sivas Bulvarı No:110 Önü',   '2026-11-18 09:15:00', N'Çözüldü',     2, '2026-11-18 11:30:00'),
(13,   2, N'Yüksek', N'OSB üretim hattı girişinde su basıncı 2 barın altına düştü.',                      N'Melikgazi', N'Kayseri OSB 12. Cadde No:14',                 '2026-11-22 10:05:00', N'Çözüldü',     1, '2026-11-22 14:40:00'),
(8,    3, N'Normal', N'Bahçe duvarı dibindeki abone branşman vanasından sürekli sızıntı.',                N'Hacılar',   N'Aşağı Mahalle Kayseri Cad. No:15',            '2026-11-26 13:30:00', N'Çözüldü',     5, '2026-11-26 17:15:00'),
(NULL, 8, N'Normal', N'Yağış sonrası cadde kotundaki 3 adet yağmur suyu mazgalı tıkandı.',                N'Develi',    N'Harman Mah. Cumhuriyet Meydanı Güneyi',       '2026-11-29 15:00:00', N'Çözüldü',     6, '2026-11-29 19:20:00'),
(11,   7, N'Normal', N'Sayaç camı buğulanmış ve mekanik numaratör dönmüyor.',                             N'Kocasinan', N'Yeni Sanayi 4. Cadde No:22',                  '2026-12-03 11:10:00', N'Çözüldü',     2, '2026-12-04 10:30:00'),
(3,    7, N'Normal', N'Yanlış adrese yapılan mükerrer sayaç arıza bildirimi.',                            N'Kocasinan', N'Fevziçakmak Mah. Sivas Bulvarı No:114',       '2026-12-05 14:00:00', N'İptal',       NULL, NULL),
(NULL, 4, N'Acil',   N'Ana kolektör hattında tıkanıklık, iki parsel rögarında taşma başladı.',            N'Kocasinan', N'Sahabiye Mah. İstasyon Cad. No:40 Önü',       '2026-12-09 22:15:00', N'İnceleniyor', 2, NULL),
(14,   2, N'Yüksek', N'OSB 3. Bulvar doğu kolunda sabah saatlerinden itibaren basınç dalgalanması.',      N'İncesu',    N'İncesu OSB 3. Bulvar No:9',                   '2026-12-10 08:30:00', N'İnceleniyor', 4, NULL),
(NULL, 1, N'Acil',   N'Kaldırım altından yoğun temiz su sızıntısı bildirildi, acil vana kapatma gerekli.', N'Melikgazi', N'Köşk Mah. Kışla Cad. No:24 Önü',             '2026-12-10 12:20:00', N'Açık',        1, NULL),
(6,    7, N'Normal', N'Dijital sayaç ekranında pil uyarısı ve okuma hatası görülüyor.',                   N'Talas',     N'Bahçelievler Mah. Halef Hoca Cad. D:5',       '2026-12-10 13:05:00', N'Açık',        3, NULL);
GO

-- ============================================================================
-- 9. ARIZA MUDAHALE VE MALZEME KAYITLARI
-- ============================================================================
INSERT INTO ArizaMudahaleleri (ArizaID, EkipID, BaslangicTarihi, BitisTarihi, YapilanIslem, KullanilanMalzeme, Maliyet) VALUES
(1,  1, '2026-11-12 07:05:00', '2026-11-12 09:45:00', N'Bölge vanaları kapatıldı, kazı yapılarak patlayan DN200 boru paslanmaz tamir kelepçesi ile onarıldı.', N'DN200 Paslanmaz Tamir Kelepçesi, EPDM Conta', 7850.00),
(2,  3, '2026-11-15 16:45:00', '2026-11-15 18:05:00', N'Kombine kanal açma aracı ile yüksek basınçlı yıkama yapılarak yağ ve tortu tıkanıklığı giderildi.',       N'Kombine Kanal Açma Aracı (1.5 saat)',          1450.00),
(3,  2, '2026-11-18 09:40:00', '2026-11-18 11:25:00', N'Kırık kapak ve çerçeve söküldü, yeni D400 ağır yük sınıfı sfero döküm kapak monte edildi.',              N'D400 Sfero Döküm Rögar Kapağı, Hızlı Priz Harç', 4200.00),
(4,  1, '2026-11-22 10:40:00', '2026-11-22 14:35:00', N'OSB girişindeki basınç düşürücü vana diyaframı değiştirildi ve hat basıncı 4.5 bara dengelendi.',        N'DN150 Basınç Düşürücü Diyafram Kiti',          6100.00),
(5,  5, '2026-11-26 14:00:00', '2026-11-26 17:10:00', N'Sızdıran branşman küresel vanası ve HDPE bağlantı rakoru yenilendi.',                                    N'Q32 HDPE Kaplin Manşon, 1" Küresel Vana',       920.00),
(6,  6, '2026-11-29 15:40:00', '2026-11-29 19:15:00', N'3 adet yağmur suyu mazgalı vidanjör ile temizlendi, kırık ızgara yenisiyle değiştirildi.',               N'1 Adet Döküm Yağmur Suyu Izgarası',            2150.00),
(7,  2, '2026-12-04 09:15:00', '2026-12-04 10:25:00', N'Arızalı sayaç sökülerek kalibrasyonlu yeni mekanik sayaç takıldı ve mühürlendi.',                        N'DN20 Kalibrasyonlu Su Sayacı, Mühür Takımı',   1850.00),
(9,  2, '2026-12-09 23:00:00', NULL,                  N'Kameralı kanal görüntüleme cihazı ile tıkanıklık noktası tespit edildi, vidanjör sevk edildi.',           N'CCTV Kanal Görüntüleme Ekipmanı',              1200.00),
(10, 4, '2026-12-10 09:15:00', NULL,                  N'Terfi istasyonu çıkış manometreleri kontrol ediliyor, hat üzerinde akustik kaçak dinlemesi başlatıldı.',  N'Akustik Dinleme Cihazı',                        450.00);
GO

-- ============================================================================
-- 10. PERIYODIK ALTYAPI VE KANALIZASYON BAKIM PLANLARI (8 Plan)
-- ============================================================================
INSERT INTO BakimPlanlari (Baslik, HatTuru, Ilce, Mahalle, EkipID, PlanlananTarih, TamamlanmaTarihi, Durum, Notlar) VALUES
(N'Sonbahar Kolektör Hattı Temizliği',          N'Kanalizasyon Hattı', N'Kocasinan', N'Fevziçakmak',     2, '2026-10-15', '2026-10-15', N'Tamamlandı',   N'1.8 km ana kolektör hattı yüksek basınçlı yıkama ile temizlendi.'),
(N'Alpaslan Kış Öncesi Vana ve Hidrant Bakımı', N'İçme Suyu Hattı',    N'Melikgazi', N'Alpaslan',        1, '2026-11-08', '2026-11-09', N'Tamamlandı',   N'24 adet yangın hidrantı ve 16 hat vanasının bakımı tamamlandı.'),
(N'Talas Terfi Merkezi Pompa Revizyonu',        N'Terfi Merkezi',      N'Talas',     N'Bahçelievler',    3, '2026-11-20', '2026-11-21', N'Tamamlandı',   N'2 numaralı yedek pompa rulman ve mekanik salmastra değişimi yapıldı.'),
(N'OSB İçme Suyu Basınç Regülatörü Kontrolü',   N'İçme Suyu Hattı',    N'İncesu',    N'Organize Sanayi', 4, '2026-12-09', NULL,         N'Devam Ediyor', N'Gece debisi ve minimum basınç ölçüm cihazları yerleştiriliyor.'),
(N'Sahabiye Yağmur Suyu Izgara Temizliği',      N'Yağmur Suyu Hattı',  N'Kocasinan', N'Sahabiye',        2, '2026-12-10', NULL,         N'Devam Ediyor', N'Kış yağışları öncesi ana cadde ızgaraları temizleniyor.'),
(N'Hacılar Depo Klorlama Ünitesi Kalibrasyonu', N'Terfi Merkezi',      N'Hacılar',   N'Aşağı Mahalle',   5, '2026-12-16', NULL,         N'Planlandı',    N'Otomatik dozaj pompası ve SCADA sensör kalibrasyonu yapılacak.'),
(N'Develi Merkez Kanalizasyon Görüntüleme',     N'Kanalizasyon Hattı', N'Develi',    N'Harman',          6, '2026-12-22', NULL,         N'Planlandı',    N'Eski beton boru hattı robot kamera ile taranacak.'),
(N'Köşk Mahallesi Kış Şebeke Yalıtım Kontrolü', N'İçme Suyu Hattı',    N'Melikgazi', N'Köşk',            1, '2026-12-14', NULL,         N'Ertelendi',    N'Acil ana boru patlağı müdahalesi nedeniyle bir hafta ileri alındı.');
GO