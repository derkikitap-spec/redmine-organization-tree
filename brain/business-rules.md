# İş Kuralları

Bu dosyada sadece **iş kuralları** tutulur: kim neyi görür, kapsam ve kurallar. Teknik kararlar `technical-decisions.md` dosyasında.

Format: her karar tarihli, kısa ve gerekçeli. Değişen karar silinmez, üstü çizilir ve yenisi eklenir.

## Bağlam

Kaynak: `redmine-eklenti-case.pdf` (5 iş günü; çıktı: Git deposu + ~30 dk sunum + soru-cevap). Pozisyon: **yazılımcı**.

Bir kamu kurumu iş takibi için Redmine kullanıyor. Kurum, görev yönetimini organizasyon yapısıyla birleştirmek istiyor:
- Kullanıcılar kurumsal dizin (AD/LDAP) hesaplarıyla giriş yapar.
- Ana sayfada organizasyon hiyerarşisi ağaç olarak gösterilir.
- Ağaçtaki bir kişiye tıklanınca o kişinin görevleri ve bilgileri görünür.
- Amirler bağlı çalışanlarının görevlerini görür; çalışanlar üstlerinin görevlerini göremez.

Değerlendirme: kod kalitesi, mimari, güvenlik ve yetkilendirme, işletilebilirlik, önceliklendirme, iletişim. Ağırlık kod kadar kararlar ve gerekçelerinde.

## Kesinleşen kararlar

| Tarih | Karar | Gerekçe |
|---|---|---|
| 2026-12-05 | Kişi **kendisini ve alt ağacını** (doğrudan ve dolaylı astlarını) görür. **Üstünü ve aynı seviyedekileri (aynı amire bağlı kişiler) göremez.** | Doküman sadece "amir astını görür, çalışan üstünü göremez" diyor; aynı seviye için bir şey söylemiyor. Belirsiz noktada en az yetki prensibi seçildi. Sunumda varsayım olarak belirtilecek. |
| 2026-12-06 | Şemada kişinin **sadece bir üstündeki amiri** görünür: adı ve unvanı, "Amiriniz" etiketiyle. Amirin **görevleri görünmez**, kutusu tıklanamaz; amirin amiri ve aynı seviyedeki kişiler gösterilmez. | Kişi kime bağlı olduğunu bilsin; görev görünürlüğü kuralı değişmez (üstün görevleri yine 404). |
| 2026-12-05 | **Hiç giriş yapmamış çalışan da ağaçta görünür:** senkron, Redmine kullanıcısını (şifresiz, dizine bağlı) kendisi oluşturur. | Ağaç baştan tam olur; henüz giriş yapmamış birine de iş atanabilir. |
| 2026-12-05 | **Dizinden çıkarılan çalışan Redmine'da kilitlenir, silinmez;** ağaçtan düşer. | Eski işleri ve geçmişi korunur, artık giriş yapamaz. AD'de "devre dışı" hesaplar da aynı şekilde ele alınacak (adım 17). |
| 2026-12-05 | Redmine'da aynı kullanıcı adıyla **yerel (dizine bağlı olmayan) bir hesap varsa senkron ona dokunmaz,** raporda uyarı verir. | Yerel admin gibi hesapların yetkisi karışmasın. |

## Onay bekleyen öneriler

| # | Konu | Öneri |
|---|---|---|
| 1 | Hiyerarşi kaynağı | AD `manager` niteliği (OU yapısı değil) |
| 2 | Görünürlük derinliği | Amir tüm alt seviyeleri görür (sadece doğrudan astları değil) |
| 3 | Ağaç kime açık | Ağacın yapısı (isim, unvan, birim) herkese açık; görevler sadece yetkili kişiye |
| 4 | ~~Kim kimi görür~~ | ~~Kişi kendisini ve alt ağacını görür; üstünü ve kardeşlerini göremez~~ → kesinleşti (2026-12-05) |
| 5 | Hiyerarşi ve proje yetkisi | Hiyerarşi Redmine proje yetkisini sadece eklenti ekranında ve salt okunur aşar |
| 6 | Hariç tutulanlar | Gizli (`is_private`) işler ve eklentinin kapalı olduğu projeler (ör. teftiş, İK) hiyerarşiyle görünmez |
| 7 | Admin | Redmine admin herkesi görür; görüntülemeleri loglanır |
| 8 | "Görev" tanımı | Kişiye atanmış işler |
| 9 | Kişi paneli | Bilgiler (unvan, birim, e-posta, amir), açık işler, gecikenler, durum dağılımı |
| 10 | Yetkisiz erişim | Kişi bulunamadı (404) gibi davranılır; varlığı sızdırılmaz |
| 11 | ~~Ayrılan çalışan~~ | → kesinleşti (2026-12-05) |
| 12 | ~~Hiç giriş yapmamış çalışan~~ | → kesinleşti (2026-12-05) |

## İş riskleri

- AD'de `manager` alanını düzenleyebilen herkes fiilen görünürlük yetkisi dağıtır. AD'de bu yetkinin kimde olduğu kurumla netleşmeli.
- Birim değiştiren kişi bir sonraki senkrona kadar eski ekibinin işlerini görmeye devam eder.
- AD verisi hatalı olabilir (döngü, kendini amir gösterme, amiri olmayan kişi). Bu kayıtlar ağaçta işaretlenmeli ve admin'e raporlanmalı.

## Açık sorular (cevap bekleyen)

1. Hiyerarşi `manager` niteliğinden mi, OU/birim yapısından mı okunuyor?
2. Sadece doğrudan astlar mı görünecek, tüm alt ağaç mı?
3. "Üstün görevlerini göremez" kuralı normal iş listelerinde (ortak projelerde) de geçerli mi, yoksa sadece eklenti ekranında mı?
4. Vekil amir / birden fazla amir (matris yapı) durumu var mı?
5. Hiyerarşiden muaf tutulacak gizli projeler var mı?
