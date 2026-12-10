USE SuKanalizasyonDB;
GO

-- Abone Turleri
INSERT INTO AboneTurleri (TurAdi, BirimFiyat, AtikSuOrani) VALUES
(N'Mesken', 18.50, 0.50),
(N'Ticari', 32.00, 0.50),
(N'Sanayi', 45.00, 0.60),
(N'Kamu Kurumu', 15.00, 0.30);
GO

-- Aboneler
INSERT INTO Aboneler (AboneTipi, Ad, Soyad, Unvan, TCKN, VergiNo, Telefon, Eposta, Adres, Ilce, Mahalle, TurID) VALUES
(N'Bireysel', N'Ahmet', N'Yılmaz', NULL, '11111111110', NULL, '05551112233', N'ahmet.yilmaz@mail.com', N'Atatürk Cad. No:12 D:4', N'Melikgazi', N'Alpaslan', 1),
(N'Bireysel', N'Mehmet', N'Kaya', NULL, '22222222220', NULL, '05552223344', N'mehmet.kaya@mail.com', N'Sivas Cad. No:45', N'Kocasinan', N'Fevziçakmak', 1),
(N'Kurumsal', N'Özlem', N'Demir', N'Demir Tekstil San. Tic. A.Ş.', NULL, '1234567890', '05553334455', N'info@demirtekstil.com', N'Organize Sanayi 12. Cadde No:8', N'İncesu', N'Sanayi', 3),
(N'Bireysel', N'Ayşe', N'Çelik', NULL, '44444444440', NULL, '05554445566', N'ayse.celik@mail.com', N'Millet Cad. Park Apt. D:2', N'Talas', N'Mevlana', 1),
(N'Kurumsal', N'Murat', N'Şahin', N'Şahin Otomotiv Ltd. Şti.', NULL, '9876543210', '05555556677', N'iletisim@sahinoto.com', N'Sanayi Bölgesi 4. Sokak', N'Melikgazi', N'Organize', 2),
(N'Kurumsal', NULL, NULL, N'Talas İlçe Sağlık Müdürlüğü', NULL, '5556667778', '03524371122', N'talas.saglik@gov.tr', N'Bahçelievler Mah. Mevlana Cad. No:18', N'Talas', N'Bahçelievler', 4);
GO

-- Sayaclar
INSERT INTO Sayaclar (SeriNo, AboneID, MontajTarihi, SonOkumaTarihi, SonEndeks, AktifMi) VALUES
('SYC-2024-001', 1, '2024-01-15', '2024-03-01', 134.50, 1),
('SYC-2024-002', 2, '2024-02-10', '2024-03-01', 52.00, 1),
('SYC-2024-003', 3, '2023-11-05', '2024-03-01', 980.00, 1),
('SYC-2024-004', 4, '2024-01-20', '2024-03-01', 38.00, 1),
('SYC-2024-005', 5, '2023-08-14', '2024-03-01', 465.00, 1),
('SYC-2024-006', 6, '2023-06-01', '2024-03-01', 240.00, 1);
GO

-- Faturalar
INSERT INTO Faturalar (SayacID, Donem, IlkEndeks, SonEndeks, BirimFiyat, AtikSuTutari, ToplamTutar, FaturaTarihi, SonOdemeTarihi, OdendiMi, OdemeTarihi) VALUES
(1, '2024-03', 120.00, 134.50, 18.50, 134.13, 402.38, '2024-03-01', '2024-03-20', 1, '2024-03-15 14:20:00'),
(2, '2024-03', 45.00, 52.00, 18.50, 64.75, 194.25, '2024-03-01', '2024-03-20', 0, NULL),
(3, '2024-03', 850.00, 980.00, 45.00, 3510.00, 9360.00, '2024-03-01', '2024-03-25', 0, NULL),
(4, '2024-03', 30.00, 38.00, 18.50, 74.00, 222.00, '2024-03-01', '2024-03-20', 1, '2024-03-10 09:45:00'),
(5, '2024-03', 410.00, 465.00, 32.00, 880.00, 2640.00, '2024-03-01', '2024-03-22', 0, NULL),
(6, '2024-03', 200.00, 240.00, 15.00, 180.00, 780.00, '2024-03-01', '2024-03-25', 1, '2024-03-18 11:10:00');
GO

-- Ekipler
INSERT INTO Ekipler (EkipAdi, SorumluKisi, IletisimTel, Bolge, AktifMi) VALUES
(N'Melikgazi Acil Müdahale', N'Ali Usta', '05001234567', N'Melikgazi', 1),
(N'Kocasinan Kanal Açma', N'Veli Tekin', '05009876543', N'Kocasinan', 1),
(N'Talas Arıza Onarım', N'Hasan Koç', '05005557788', N'Talas', 1),
(N'İncesu Şebeke Bakım', N'Kemal Yıldız', '05004443322', N'İncesu', 1);
GO

-- Arizalar
INSERT INTO Arizalar (AboneID, ArizaTuru, Oncelik, Aciklama, Ilce, Adres, BildirimTarihi, Durum, AtananEkipID, CozumTarihi) VALUES
(1, N'Sayaç Arızası', N'Normal', N'Sayaç ekranı okunmuyor, su akışı devam ediyor.', N'Melikgazi', N'Atatürk Cad. No:12 D:4 Melikgazi', '2024-03-02 10:15:00', N'İnceleniyor', 1, NULL),
(NULL, N'Ana Boru Patlağı', N'Acil', N'Kaldırım altından ana hatta su sızıntısı var.', N'Kocasinan', N'İstasyon Cad. Meydan Girişi Kocasinan', '2024-03-03 08:30:00', N'Açık', 2, NULL),
(4, N'Kanal Tıkanıklığı', N'Yüksek', N'Bina ana giderinde geri basma yaşanıyor.', N'Talas', N'Millet Cad. Park Apt. Önü Talas', '2024-03-01 16:45:00', N'Çözüldü', 3, '2024-03-01 18:30:00');
GO
