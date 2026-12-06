-- Seed: demo projeleri, proje üyelikleri ve 40 görev. SADECE lokal/demo içindir, canlıya yüklenmez.
--
-- Önce (README'deki sırayla):
--   1. bin/setup-redmine-ldap-connection   → Redmine'a LDAP tanımı
--   2. bin/sync-ldap-users                 → dizindeki 30 kişi users ve employees tablolarına
--   3. Redmine'ın hazır Türkçe verisi (iş tipleri, durumlar, roller, öncelikler):
--      docker compose exec redmine bundle exec rake redmine:load_default_data REDMINE_LANG=tr
-- Sonra bu dosya:
--   docker compose exec -T db psql -U redmine -d redmine < seed/redmine-projects-and-tasks.sql
--
-- Kişiler id ile değil kullanıcı adıyla (login) bağlanır; id'ler senkronda oluşur.
-- Görev tarihleri bugüne göre: eksi gün = gecikmiş.

BEGIN;

DO $$
BEGIN
  IF EXISTS (SELECT 1 FROM projects) THEN
    RAISE EXCEPTION 'Projeler zaten var; demo verisi boş bir Redmine''a yüklenir.';
  END IF;
  IF NOT EXISTS (SELECT 1 FROM employees) THEN
    RAISE EXCEPTION 'employees boş; önce bin/sync-ldap-users çalıştırın.';
  END IF;
  IF NOT EXISTS (SELECT 1 FROM trackers) THEN
    RAISE EXCEPTION 'Redmine varsayılan verisi yok; önce load_default_data çalıştırın.';
  END IF;
END $$;

-- Ayarlar: giriş yapmadan hiçbir şey görünmesin, arayüz Türkçe olsun
DELETE FROM settings WHERE name IN ('login_required', 'default_language');
INSERT INTO settings (name, value, updated_on) VALUES
  ('login_required', '1', now()),
  ('default_language', 'tr', now());
UPDATE users SET language = 'tr' WHERE auth_source_id IS NOT NULL;

-- Projeler: her daire bir proje
INSERT INTO projects (name, identifier, description, is_public, status, lft, rgt, inherit_members, created_on, updated_on) VALUES
  ('Bilgi İşlem Dairesi',      'bilgi-islem',      'Yazılım ve Sistem/Ağ şubelerinin işleri', false, 1, 1, 2, false, now(), now()),
  ('Mali Hizmetler Dairesi',   'mali-hizmetler',   'Bütçe ve Muhasebe şubelerinin işleri',    false, 1, 3, 4, false, now(), now()),
  ('İnsan Kaynakları Dairesi', 'insan-kaynaklari', 'Personel ve Eğitim şubelerinin işleri',   false, 1, 5, 6, false, now(), now());

-- Projede iş takibi açık ve bütün iş tipleri kullanılabilir
INSERT INTO enabled_modules (project_id, name)
SELECT p.id, m.name FROM projects p CROSS JOIN (VALUES ('issue_tracking'), ('calendar'), ('gantt')) m(name);

INSERT INTO projects_trackers (project_id, tracker_id)
SELECT p.id, t.id FROM projects p CROSS JOIN trackers t;

-- Hangi birim hangi projede
CREATE TEMP TABLE demo_departments (project text, department text) ON COMMIT DROP;
INSERT INTO demo_departments VALUES
  ('bilgi-islem', 'Bilgi İşlem Dairesi'), ('bilgi-islem', 'Yazılım Şubesi'), ('bilgi-islem', 'Sistem ve Ağ Şubesi'),
  ('mali-hizmetler', 'Mali Hizmetler Dairesi'), ('mali-hizmetler', 'Bütçe Şubesi'), ('mali-hizmetler', 'Muhasebe Şubesi'),
  ('insan-kaynaklari', 'İnsan Kaynakları Dairesi'), ('insan-kaynaklari', 'Personel Şubesi'), ('insan-kaynaklari', 'Eğitim Şubesi');

-- Üyeler: dairenin çalışanları + Genel Müdür her projede
INSERT INTO members (user_id, project_id, created_on, mail_notification)
SELECT e.user_id, p.id, now(), false
FROM employees e
JOIN demo_departments d ON d.department = e.department
JOIN projects p ON p.identifier = d.project
UNION
SELECT e.user_id, p.id, now(), false
FROM employees e CROSS JOIN projects p
WHERE e.manager_id IS NULL;

-- Rol: Genel Müdür ve daire başkanları Yönetici, diğerleri Geliştirici (görev atanabilir)
INSERT INTO member_roles (member_id, role_id)
SELECT m.id, r.id
FROM members m
JOIN employees e ON e.user_id = m.user_id
JOIN roles r ON r.name = CASE WHEN e.title IN ('Genel Müdür', 'Daire Başkanı') THEN 'Yönetici' ELSE 'Geliştirici' END;

-- Görevler
INSERT INTO issues (project_id, tracker_id, subject, status_id, priority_id, author_id, assigned_to_id,
                    start_date, due_date, done_ratio, is_private, lock_version, lft, rgt, created_on, updated_on, closed_on)
SELECT p.id, t.id, v.subject, s.id, pr.id, author.id, assignee.id,
       current_date + v.due_in_days - 14, current_date + v.due_in_days, 0, false, 0, 1, 2, now(), now(),
       CASE WHEN s.is_closed THEN now() END
FROM (VALUES
  -- proje,             görev,                                   atanan,          yazan,           tip,       durum,         öncelik,  bitişe kalan gün
  ('bilgi-islem',      'e-Belge entegrasyonu',                   'tolga.sen',     'mehmet.demir',  'Özellik', 'Yapılıyor',   'Yüksek',  -3),
  ('bilgi-islem',      'Personel portalı giriş sayfası',         'ayse.yilmaz',   'tolga.sen',     'Özellik', 'Yapılıyor',   'Normal',  10),
  ('bilgi-islem',      'VPN bağlantı kopması',                   'ali.kurt',      'ayse.yilmaz',   'Hata',    'Yeni',        'Acil',    -2),
  ('bilgi-islem',      'Raporlama ekranı yavaş açılıyor',        'ali.kurt',      'ayse.yilmaz',   'Hata',    'Yapılıyor',   'Yüksek',   4),
  ('bilgi-islem',      'Veritabanı sürüm yükseltmesi',           'selin.koc',     'ayse.yilmaz',   'Özellik', 'Yeni',        'Normal',  -7),
  ('bilgi-islem',      'Mobil uygulama bildirim hatası',         'selin.koc',     'ayse.yilmaz',   'Hata',    'Geribildirim','Normal',   6),
  ('bilgi-islem',      'Test ortamı kurulumu',                   'murat.aksoy',   'ayse.yilmaz',   'Destek',  'Çözüldü',     'Normal',   2),
  ('bilgi-islem',      'Kod inceleme süreci dokümanı',           'deniz.polat',   'ayse.yilmaz',   'Destek',  'Kapatıldı',   'Düşük',   -1),
  ('bilgi-islem',      'Yedekleme sunucusu disk uyarısı',        'emre.sahin',    'tolga.sen',     'Hata',    'Yapılıyor',   'Yüksek',   3),
  ('bilgi-islem',      'Güvenlik duvarı kural gözden geçirmesi', 'kemal.erdem',   'emre.sahin',    'Destek',  'Yeni',        'Normal',  12),
  ('bilgi-islem',      'Sunucu sertifika yenileme',              'kemal.erdem',   'emre.sahin',    'Destek',  'Yeni',        'Acil',    -4),
  ('bilgi-islem',      'Kablosuz ağ kapsama sorunu',             'gizem.cetin',   'emre.sahin',    'Hata',    'Yapılıyor',   'Normal',   8),
  ('bilgi-islem',      'Yazıcı sürücüleri güncellemesi',         'onur.kilic',    'emre.sahin',    'Destek',  'Kapatıldı',   'Düşük',   -6),
  ('bilgi-islem',      'Yeni kullanıcı hesabı açılışları',       'onur.kilic',    'emre.sahin',    'Destek',  'Yeni',        'Normal',   5),
  ('mali-hizmetler',   '2027 bütçe taslağı',                     'mustafa.celik', 'mehmet.demir',  'Özellik', 'Yapılıyor',   'Yüksek',  15),
  ('mali-hizmetler',   'Ödenek aktarım talepleri',               'elif.yildiz',   'mustafa.celik', 'Destek',  'Yeni',        'Normal',   7),
  ('mali-hizmetler',   'Bütçe gerçekleşme raporu',               'nur.aslan',     'elif.yildiz',   'Destek',  'Yapılıyor',   'Normal',  -5),
  ('mali-hizmetler',   'Harcama yetkilisi raporu',               'volkan.ates',   'elif.yildiz',   'Destek',  'Çözüldü',     'Normal',   3),
  ('mali-hizmetler',   'Ödeme emri onay akışı',                  'seda.eren',     'elif.yildiz',   'Özellik', 'Yeni',        'Düşük',   20),
  ('mali-hizmetler',   'Aylık mizan kontrolü',                   'can.dogan',     'mustafa.celik', 'Destek',  'Yapılıyor',   'Yüksek',  -2),
  ('mali-hizmetler',   'Banka mutabakatı',                       'yusuf.korkmaz', 'can.dogan',     'Destek',  'Yeni',        'Normal',   4),
  ('mali-hizmetler',   'Yıl sonu kesin hesap',                   'yusuf.korkmaz', 'can.dogan',     'Özellik', 'Yeni',        'Yüksek',  25),
  ('mali-hizmetler',   'Taşınır kayıt düzeltmeleri',             'merve.sari',    'can.dogan',     'Hata',    'Geribildirim','Normal',  -8),
  ('mali-hizmetler',   'Avans kapatma işlemleri',                'baris.uslu',    'can.dogan',     'Destek',  'Kapatıldı',   'Normal',  -3),
  ('mali-hizmetler',   'Fatura arşivi düzenlemesi',              'ozge.tekin',    'can.dogan',     'Destek',  'Yeni',        'Düşük',    9),
  ('mali-hizmetler',   'Vergi beyanname kontrolü',               'ozge.tekin',    'can.dogan',     'Destek',  'Yapılıyor',   'Acil',     1),
  ('mali-hizmetler',   'Satın alma dosyası incelemesi',          'merve.sari',    'can.dogan',     'Destek',  'Yeni',        'Normal',  11),
  ('insan-kaynaklari', 'Kadro planlaması',                       'zeynep.arslan', 'mehmet.demir',  'Özellik', 'Yapılıyor',   'Yüksek',  18),
  ('insan-kaynaklari', 'İzin kayıtları kontrolü',                'fatma.ozturk',  'zeynep.arslan', 'Destek',  'Yeni',        'Normal',  -4),
  ('insan-kaynaklari', 'Özlük dosyası güncellemeleri',           'hakan.ozdemir', 'fatma.ozturk',  'Destek',  'Yapılıyor',   'Normal',   6),
  ('insan-kaynaklari', 'Atama kararnamesi hazırlığı',            'hakan.ozdemir', 'fatma.ozturk',  'Destek',  'Yeni',        'Acil',    -1),
  ('insan-kaynaklari', 'Emeklilik işlemleri',                    'ebru.tas',      'fatma.ozturk',  'Destek',  'Çözüldü',     'Normal',   2),
  ('insan-kaynaklari', 'Personel kimlik kartları',               'serkan.yavuz',  'fatma.ozturk',  'Destek',  'Yeni',        'Düşük',   14),
  ('insan-kaynaklari', 'Performans değerlendirme formu',         'ebru.tas',      'fatma.ozturk',  'Özellik', 'Geribildirim','Normal',  -9),
  ('insan-kaynaklari', 'Hizmet içi eğitim takvimi',              'burak.aydin',   'zeynep.arslan', 'Özellik', 'Yapılıyor',   'Yüksek',   5),
  ('insan-kaynaklari', 'Yeni personel oryantasyonu',             'tuba.gunes',    'burak.aydin',   'Destek',  'Yeni',        'Normal',   8),
  ('insan-kaynaklari', 'Uzaktan eğitim platformu içerikleri',    'tuba.gunes',    'burak.aydin',   'Özellik', 'Yapılıyor',   'Normal',  -6),
  ('insan-kaynaklari', 'Mesleki gelişim anketi',                 'oguz.bulut',    'burak.aydin',   'Destek',  'Kapatıldı',   'Düşük',   -2),
  ('insan-kaynaklari', 'Görevde yükselme sınavı',                'oguz.bulut',    'burak.aydin',   'Özellik', 'Yeni',        'Yüksek',  30),
  ('insan-kaynaklari', 'Eğitim salonu rezervasyonu',             'cenk.aras',     'burak.aydin',   'Destek',  'Yeni',        'Düşük',    3)
) v(project, subject, assignee, author, tracker, status, priority, due_in_days)
JOIN projects p            ON p.identifier = v.project
JOIN trackers t            ON t.name = v.tracker
JOIN issue_statuses s      ON s.name = v.status
JOIN enumerations pr       ON pr.type = 'IssuePriority' AND pr.name = v.priority
JOIN users author          ON author.login = v.author
JOIN users assignee        ON assignee.login = v.assignee;

-- Redmine her görevi kendi alt görev ağacının kökü olarak tutar
UPDATE issues SET root_id = id WHERE root_id IS NULL;

DO $$
BEGIN
  IF (SELECT count(*) FROM issues) <> 40 THEN
    RAISE EXCEPTION 'Beklenen 40 görev oluşmadı (bir kullanıcı adı ya da durum adı eşleşmedi).';
  END IF;
END $$;

COMMIT;
