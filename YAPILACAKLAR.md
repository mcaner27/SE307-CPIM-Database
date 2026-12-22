# Teslimden önce yapılacaklar

Son teslim: **25 Aralık 2026 Cuma, 23:59**

Şema, veri, sorgular ve rapor yazıldı. Betikler SQL Server uyumlu bir motorda (Babelfish 5.6) hatasız çalıştı, ama Microsoft SQL Server'da henüz çalıştırılmadı. Kalan iş bu çalıştırma, ekran görüntüleri, rapordaki iki bölümün güncellenmesi ve yükleme.

| Adım | Sorumlu | Durum |
|---|---|---|
| 1. Betikleri SQL Server'da çalıştır | | [ ] |
| 2. Sonuçları raporla karşılaştır | | [ ] |
| 3. Ekran görüntülerini al | | [ ] |
| 4. Raporu güncelle | | [ ] |
| 5. Projeyi ekipçe gözden geçir | herkes | [ ] |
| 6. ZIP'i hazırla ve yükle | | [ ] |

## 1. Betikleri SQL Server'da çalıştır

SQL Server 2017 veya daha yeni bir sürüm gerekir. Sürümü görmek için `SELECT @@VERSION;` çalıştırın ve çıktıyı not alın, 4. adımda lazım olacak.

`01_schema.ddl`, `CPIM` adında bir veritabanı oluşturur. Bilgisayarınızda aynı adda bir veritabanı varsa içindeki proje tabloları silinip yeniden kurulur, önce bunu kontrol edin.

SSMS'te sırayla açıp F5 ile çalıştırın:

1. `01_schema.ddl`: Messages sekmesinde `CPIM schema created: 20 tables, 8 triggers.` yazmalı. SSMS dosyayı düz metin olarak açarsa içeriği yeni bir sorgu penceresine yapıştırın.
2. `02_seed_data.sql`: 13 satırlık yükleme tablosu gelmeli. Her satırda `loaded`, `required_minimum` değerine eşit veya ondan büyük olmalı.
3. `03_queries.sql`: 8 sonuç tablosu gelmeli.
4. `04_integrity_tests.sql`: 20 satır gelmeli. 1. satır `ACCEPTED`, diğer 19 satır `REJECTED` olmalı.

Bir betik hata verirse ilk hata mesajını, numarasını ve satırını kaydedin. Sonraki hatalar çoğunlukla ilkinden kaynaklanır. En dikkat edilecek yer `01_schema.ddl` içindeki `dbo.fn_HasRole` kullanan CHECK kısıtları: test motoru bu yazımı desteklemediği için o kısım uyarlanarak denendi.

## 2. Sonuçları raporla karşılaştır

| Sorgu | Satır | Kontrol edilecek değer |
|---|---|---|
| 1 | 13 | Fraud detection projesinin becerilerinde Apache Spark ve Kubernetes olmamalı |
| 2 | 3 | Proje 11, takım Nova ve takım CodeHarbor |
| 3 | 16 | İlk satır 7.00, son satır 0.00 |
| 4 | 10 | 2 Full, 3 Available, 5 Inactive |
| 5 | 8 | Skyline 2 gün ve %10, Pulse 1 gün ve %5 |
| 6 | 7 | Quantix 93.82, Skyline 71.33, Pulse 71.09 |
| 7 | 20 | FPGA Programming: talep 2, arz 0 |
| 8 | 3 | Pulse 63.10, Orbit 73.55, RouteX 75.14 |

Sorgu 1, 2, 5 ve 6 içinde bulunulan akademik yılı `GETDATE()` ile bulur. Bilgisayarın tarihi doğru olmalı. Aynı ada sahip değerlerin sırası, sunucunun dil ayarına göre Türkçe harflerde değişebilir. Bu bir hata değildir.

## 3. Ekran görüntülerini al

Hoca, kısıtların geçersiz veriyi engellediğini gösteren ekran görüntüsü veya sorgu çıktısı istiyor.

- `04_integrity_tests.sql` sonucunun tamamı (20 satır, hata numaraları ve mesajlar görünsün)
- 6. takım üyesi denemesinin doğrudan hatası. Aşağıdaki komutu tek başına çalıştırın, hata 547 ve `CK_Membership_SeatRange` görünmeli:

```sql
USE CPIM;
INSERT INTO dbo.Team_Membership
    (team_id, student_id, invitation_status, seat_no, invited_at, responded_at)
VALUES (5, 143, 'Accepted', 6, '2026-09-20 10:00:00', '2026-09-20 11:00:00');
```

- İsteğe bağlı: 8 sorgunun SSMS sonuçları

## 4. Raporu güncelle

Kaynak dosya `report/main.tex`. Overleaf'e `report/` klasöründeki üç dosyayı yükleyin (derleyici: pdfLaTeX).

- **Bölüm 1.1, Test environment:** "The scripts have not yet been run on Microsoft SQL Server itself" cümlesini kaldırın. Yerine kullandığınız SQL Server sürümünü ve çalıştırma tarihini yazın. Babelfish ile ilgili iki madde de o zaman gereksiz kalır. Bu değişikliği betikleri gerçekten çalıştırdıktan sonra yapın.
- **Bölüm 5, Integrity proof:** Tablo 6'daki mesajları SQL Server'ın mesajlarıyla değiştirin ve 3. adımdaki ekran görüntülerini ekleyin. 3 ve 16 numaralı testlerin hata numarası SQL Server'da 2627 yerine 2601 olur.
- **Bölüm 6:** Bir sonuç farklı çıktıysa tabloyu ve altındaki açıklamayı düzeltin.
- **Kapak:** Öğrenci numaraları bu depo herkese açık olduğu için kapaktan çıkarıldı. Teslim edilecek PDF'te adların yanına ekleyin.

## 5. Projeyi ekipçe gözden geçir

Sunumda veya sözlüde sorulabilecek noktalar:

- Takımda en fazla 5 üye kuralı nasıl çalışıyor? (`seat_no` 1-5 arası CHECK ve takım içinde tekrar etmeyen koltuk numarası)
- Neden bazı kurallar CHECK, bazıları tetikleyici? (Tek satırla ilgili kurallar CHECK, birden çok satırı veya tabloyu karşılaştıranlar tetikleyici)
- Neden 18 tablo 20 oldu? (`Skill` ve `Student_Skill`, Sorgu 7'deki arz-talep karşılaştırması için eklendi)
- `ON DELETE CASCADE`, `NO ACTION` ve `SET NULL` nerede, neden kullanıldı?
- Gecikme cezası nasıl hesaplanıyor? (Başlayan her 24 saat bir gün, gün sayısı x günlük yüzde, en fazla 100)
- Atanmış projeler neden "approved" sayılıyor? (Raporda Bölüm 1.2)
- Sorgu 6'da Skyline'ın notu elle nasıl bulunur? (Raporda Bölüm 6.6)

## 6. ZIP'i hazırla ve yükle

ZIP adı `Student_Name_SE307_Term_Project_Part2.zip` biçiminde olmalı. PDF'in adı da aynı kalıpta olmalı. Yükleyen kişi değişirse iki addaki ismi de değiştirin.

ZIP'in içinde yalnızca şu dört dosya olmalı:

1. `01_schema.ddl`
2. `02_seed_data.sql`
3. `03_queries.sql`
4. `Student_Name_SE307_Term_Project_Part2.pdf`

`04_integrity_tests.sql`, `README.md`, bu dosya ve `report/` klasörü ZIP'e girmez. Yüklemeden önce ZIP'i açıp PDF'in güncel sürüm olduğunu ve kapakta öğrenci numaralarının bulunduğunu kontrol edin. Ekip adına tek kişi yükler.
