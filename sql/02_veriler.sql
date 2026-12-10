USE SuKanalizasyonDB;
GO

-- Abone Turleri
INSERT INTO AboneTurleri (TurAdi, BirimFiyat) VALUES
(N'Mesken', 18.50),
(N'Ticari', 32.00),
(N'Sanayi', 45.00),
(N'Kamu Kurumu', 15.00);
GO

-- Aboneler
INSERT INTO Aboneler (Ad, Soyad, TCKN, Telefon, Eposta, Adres, Ilce, Mahalle, TurID) VALUES
(N'Ahmet', N'Yılmaz', '11111111110', '05551112233', N'ahmet.yilmaz@mail.com', N'Atatürk Cad. No:12 D:4', N'Melikgazi', N'Alpaslan', 1),
(N'Mehmet', N'Kaya', '22222222220', '05552223344', N'mehmet.kaya@mail.com', N'Sivas Cad. No:45', N'Kocasinan', N'Fevziçakmak', 1),
(N'Özlem', N'Demir', '33333333330', '05553334455', N'ozlem.demir@mail.com', N'Organize Sanayi 12. Cadde No:8', N'İncesu', N'Sanayi', 3),
(N'Ayşe', N'Çelik', '44444444440', '05554445566', N'ayse.celik@mail.com', N'Millet Cad. Park Apt. D:2', N'Talas', N'Mevlana', 1),
(N'Murat', N'Şahin', '55555555550', '05555556677', N'murat.sahin@mail.com', N'Sanayi Bölgesi 4. Sokak', N'Melikgazi', N'Organize', 2);
GO

-- Sayaclar
INSERT INTO Sayaclar (SeriNo, AboneID, MontajTarihi, SonOkumaTarihi, AktifMi) VALUES
('SYC-2024-001', 1, '2024-01-15', '2024-03-01', 1),
('SYC-2024-002', 2, '2024-02-10', '2024-03-01', 1),
('SYC-2024-003', 3, '2023-11-05', '2024-03-01', 1),
('SYC-2024-004', 4, '2024-01-20', '2024-03-01', 1),
('SYC-2024-005', 5, '2023-08-14', '2024-03-01', 1);
GO

-- Faturalar
INSERT INTO Faturalar (SayacID, IlkEndeks, SonEndeks, ToplamTutar, FaturaTarihi, SonOdemeTarihi, OdendiMi, OdemeTarihi) VALUES
(1, 120.00, 134.50, 268.25, '2024-03-01', '2024-03-20', 1, '2024-03-15 14:20:00'),
(2, 45.00, 52.00, 129.50, '2024-03-01', '2024-03-20', 0, NULL),
(3, 850.00, 980.00, 5850.00, '2024-03-01', '2024-03-25', 0, NULL),
(4, 30.00, 38.00, 148.00, '2024-03-01', '2024-03-20', 1, '2024-03-10 09:45:00'),
(5, 410.00, 465.00, 1760.00, '2024-03-01', '2024-03-22', 0, NULL);
GO

-- Ekipler
INSERT INTO Ekipler (EkipAdi, SorumluKisi, IletisimTel, Bolge) VALUES
(N'Melikgazi Acil Müdahale', N'Ali Usta', '05001234567', N'Melikgazi'),
(N'Kocasinan Kanal Açma', N'Veli Tekin', '05009876543', N'Kocasinan'),
(N'Talas Arıza Onarım', N'Hasan Koç', '05005557788', N'Talas');
GO

-- Arizalar
INSERT INTO Arizalar (AboneID, ArizaTuru, Aciklama, Adres, BildirimTarihi, Durum, AtananEkipID, CozumTarihi) VALUES
(1, N'Sayaç Arızası', N'Sayaç ekranı okunmuyor, su akışı devam ediyor.', N'Atatürk Cad. No:12 D:4 Melikgazi', '2024-03-02 10:15:00', N'İnceleniyor', 1, NULL),
(NULL, N'Ana Boru Patlağı', N'Kaldırım altından ana hatta su sızıntısı var.', N'İstasyon Cad. Meydan Girişi Kocasinan', '2024-03-03 08:30:00', N'Açık', 2, NULL),
(4, N'Kanal Tıkanıklığı', N'Bina ana giderinde geri basma yaşanıyor.', N'Millet Cad. Park Apt. Önü Talas', '2024-03-01 16:45:00', N'Çözüldü', 3, '2024-03-01 18:30:00');
GO
