# Teknik Kararlar

Teknik kararlar, alternatifleri ve gerekçeleri burada tutulur. İş kuralları `business-rules.md` dosyasında.

Format: her karar tarihli, kısa ve gerekçeli. Değişen karar silinmez, üstü çizilir ve yenisi eklenir.

**Temel ilke – isimler:** Değişken, sınıf, dosya, komut, tablo ve Kubernetes kaynak adları **uzun ve çirkin olsa bile ilk okuyuşta anlaşılır** olur; kısaltma (`rot`, `db`, `cfg`) ve belirsiz tek kelimeler (`sync`, `files`, `setup`) kullanılmaz. Ör. `cronjobs/sync-ldap-users-every-hour.yaml`, `companyLdapServer.usersSearchBase` (LDAP'taki adı "base DN"), `bin/sync-ldap-users`. Gerekçe: kod yapay zekâ ile çok hızlı ve çok miktarda üretiliyor; darboğaz yazmak değil, okuyup anlamak ve review etmek. (2026-12-06)

## Kesinleşen kararlar

| Tarih | Karar | Alternatif | Gerekçe |
|---|---|---|---|
| 2026-12-05 | Eklenti **Ruby** ile, Redmine'ın kendi eklenti yapısıyla (`plugins/`) yazılır. | Redmine REST API'sini kullanan ayrı bir .NET servisi | Değerlendirmede "Redmine eklenti pratiklerine uyum" isteniyor. Ayrı servis eklenti sayılmaz; giriş ve yetkiyi iki yere bölerek riski artırır. |
| 2026-12-05 | Lokal Kubernetes için **OrbStack'in kendi Kubernetes'i** kullanılır. | k3d, kind, minikube | OrbStack makinede zaten kurulu; ek kurulum yok, tek tıkla açılıyor, Lens bağlanabiliyor. CI'da (OrbStack yok) kind/k3d kullanılır. |
| 2026-12-05 | Geçici seed verisi yok: dizin sunucusu (LDAP) en başta ayağa kalkar, sahte kurum doğrudan dizine yüklenir; eklenti baştan LDAP'a karşı geliştirilir. | Önce DB'ye seed, LDAP en sonda | Case hem girişin hem hiyerarşinin dizinden gelmesini istiyor; seed sonunda atılacak iş olurdu. Gerçek kaynağa karşı geliştirmek entegrasyon sorunlarını erken gösterir. |
| 2026-12-05 | Lokal dizin sunucusu **OpenLDAP** (osixia imajı); sahte kurum bir **LDIF** dosyasıyla yüklenir. Kullanıcı adı niteliği (`uid` ↔ AD'de `sAMAccountName`) ayar olarak tutulur. | Samba AD; 389 DS; Node.js ile sahte LDAP sunucusu | En hızlı kurulum, veri repoda okunabilir bir dosyada. Sahte Node sunucusu LDAP protokolünü taklit etmek zorunda kalır ve kendi varsayımlarımıza karşı test etmiş oluruz. Gerçek AD'ye geçişte değişen ayardır, kod değil. |
| 2026-12-05 | **Redmine'ın kendi tablolarının yapısına dokunulmaz** (kolon eklenmez, değiştirilmez). Eklentinin verisi eklentinin kendi tablolarında durur ve Redmine tablolarına foreign key ile bağlanır. Redmine tablolarına veri yazmak gerektiğinde (ör. kullanıcı oluşturmak) Redmine'ın kendi modelleri kullanılır, elle SQL yazılmaz. | `users` tablosuna `manager_id` vb. kolon eklemek | Redmine sürüm yükseltmelerinde sorun yaşanmasın; aynı tabloya dokunan başka eklentilerle çakışılmasın; eklenti kaldırıldığında Redmine'ın tabloları temiz kalsın. |
| 2026-12-05 | Hiyerarşi eklentinin kendi tablosu **`employees`**'ta tutulur (model `Employee`): her kullanıcının tek satırı, `manager_id` amirini gösterir (adjacency list, 1:N: bir kişinin tek amiri, bir amirin çok astı). | `users`'a `manager_id` kolonu; ayrı kenar tablosu (M:N, birden çok amir); closure table / nested set / path enumeration | AD'de `manager` tek değerli, yani gerçek ilişki 1:N. En sade model; alt ağaç birkaç bin kişi için bellekte hesaplanır. Closure/nested set sorguyu hızlandırır ama her senkronda yeniden hesap ister, bu ölçekte gereksiz karmaşa. |
| 2026-12-05 | Dizindeki veri DB'ye **kopyalanır** (saatlik senkron); ağaç ve yetki kararı DB'deki kopyadan okunur. Senkronu `redmine_organization_tree:sync_ldap_users` rake task'ı yapar; K8s'te **CronJob** (`0 * * * *`) tetikler, geliştirmede elle `bin/sync-ldap-users`, ayrıca admin ekranında "Şimdi senkronla" butonu. | Her istekte LDAP'ı okuyup cache'lemek (DB'de tutmamak); Sidekiq/Redis iş kuyruğu; sunucunun cron'u | LDAP kapalıyken de ağaç ve yetki çalışır; hiç giriş yapmamış kişiler de ağaçta görünür ve iş atanabilir; admin ne senkronlandığını görür. Redmine'da zamanlayıcı yok; K8s'in kendi CronJob'u ek bileşen gerektirmez. |
| 2026-12-05 | Senkron **tek transaction'da** çalışır: hata olursa hiçbir değişiklik kalmaz. | Kişi kişi kaydetmek | Yarıda kalan bir senkron yarım bir ağaç ve yanlış yetki kararları üretmesin. |
| 2026-12-05 | Ağaç **açılır kapanır** ve kademe kademe yüklenir: sayfa kişinin doğrudan astlarıyla açılır, bir kişiye tıklanınca tek bir endpoint (`GET /organization_tree/employees/:id/direct_reports`) onun doğrudan astlarını HTML parça olarak döner. Bütün ağaç hiçbir zaman belleğe alınmaz; **cache yok**. | Bütün tabloyu okuyup bellekte ağaç kurmak + cache; JSON API + frontend | 100 bin kişide de her istek sadece gereken satırları çeker. Cache'in senkronla tutarlı tutulması ilk aşamada gereksiz karmaşa. HTML parça Redmine'ın kendi yöntemi, frontend build zinciri yok. |
| 2026-12-05 | Demo verisi (projeler, üyelikler, görevler) **kodda değil, tek bir SQL dosyasında** (`seed/redmine-projects-and-tasks.sql`); elle, bir kez, sadece lokalde çalıştırılır. Kişilere id ile değil kullanıcı adıyla bağlanır. "Redmine tablolarına elle SQL yazılmaz" kuralının tek istisnası: kural eklentinin kodu için, bu dosya eklentinin parçası değil. | Ruby script'i içinde veri | Veri koddan ayrı ve okunur durur; ne yüklendiği tek dosyada görülür, istenince DBeaver'dan da çalıştırılır. |
| 2026-12-05 | Ana sayfa (`/`), giriş yapmış ve dizinde kaydı olan kullanıcıyı **organizasyon şemasına yönlendirir.** Redmine'ın koduna dokunulmaz; eklenti `WelcomeController`'a kendi içinden bir yönlendirme ekler. Dizinde olmayan (ör. yerel admin) Redmine'ın kendi ana sayfasını görür. | Ana sayfanın eklenti alanına (`view_welcome_index_left` hook) şemayı koymak | Hook alanı sayfanın yarısı kadar dar, şema sıkışır. Redmine'ın ana sayfasında sadece hoş geldin metni var, bir şey kaybedilmez. |
| 2026-12-06 | Platform **Kubernetes** (demo: OrbStack K8s), kurulum **Helm chart** (`kubernetes/`; kaynaklar türüne göre klasörlerde: `deployments/`, `services/`, `ingresses/`, `config-files/`, `persistent-disks/`, `cronjobs/`, `database/`). PostgreSQL **CloudNativePG** ile; dizin kurumda AD, demoda chart içindeki OpenLDAP. Şifreler repoda değil: `<release>-secrets` Secret'ı kurulumdan önce oluşturulur (`bin/k8s-create-secrets`; kurumda Vault/External Secrets). | Sunucuda docker compose; düz YAML; şifreleri values dosyasında tutmak | Doküman K8s öneriyor; Helm ile kurumun ortamı için sadece values dosyası değişir. Secret'ın dışarıda olması Argo CD ile de uyumlu. |
| 2026-12-06 | Cluster'da **zamanlanmış işler `cronjobs/` altında** (saatlik senkron; gece yedekleri ayrı kararda). Migration'ları Redmine pod'u açılışta kendisi çalıştırır; ayrı kurulum Job'u yok. | Her deploy'da migration + ilk senkron yapan ayrı bir Job | Pod sayısı 1, aynı anda iki migration çalışma riski yok; daha sade. Birden fazla pod'a geçilirse migration ayrı Job'a alınır (yol haritası). |
| 2026-12-06 | LDAP tanımı ve senkron **eklentinin rake komutları** (`redmine_organization_tree:setup_ldap_connection`, `:sync_ldap_users`); geliştirmede `bin/` script'leri, K8s'te CronJob aynı komutları çağırır. | Repo içinde ayrı Ruby script'leri | Canlı imajda sadece eklenti var; komutların eklentiyle birlikte gelmesi gerekiyor. |
| 2026-12-06 | Loglar container çıktısına yazılır (`RAILS_LOG_TO_STDOUT`); Loki toplar, Grafana'dan izlenir. | Log dosyası (pod içinde) | Pod silinince dosya kaybolur; merkezi toplama K8s'te standart. |
| 2026-12-06 | **Yedek:** her gece iki CronJob: `cronjobs/backup-database-every-night.yaml` (`pg_dump`) ve `cronjobs/backup-attachments-every-night.yaml` (görev eklerinin `tar.gz`'si), cluster içindeki yedek diskine (`database/`, `attachments/` klasörleri); 7 günden eskiler silinir. Yedeğin işe yaradığı `bin/k8s-test-backup-restore` ile denenir (geçici veritabanına geri yükleyip kayıt sayılarını karşılaştırır). | CloudNativePG'nin kendi yedeği (WAL arşivi + object storage, dakika hassasiyetinde geri dönüş) | Ek bileşen (MinIO/S3) gerektirmez, demoda uçtan uca gösterilebilir. Eksik: yedek cluster içinde; kurumda cluster dışı bir hedefe (NFS/object storage) gitmeli ve RPO 24 saat. CNPG WAL arşivi yol haritasında. |
| 2026-12-06 | **CI sadece `main`'e push'ta çalışır** (lint → test → imaj oluştur → ghcr.io'ya gönder). Feature branch'lerde ve pull request'lerde çalışmaz. Deploy edilen tek branch `main`. | Her push'ta ve pull request'te lint + test | Proje sahibinin tercihi: CI dakikası ve gürültü az olsun. Eksisi: hata ancak `main`'e gelince görülür; feature branch'te `bin/test` elle çalıştırılır. Staging eklenirse `staging` branch'i ayrı ortama deploy edilir (yol haritası). |
| 2026-12-06 | **Deploy Argo CD ile (GitOps):** Argo CD cluster'ın içinden GitHub'daki `kubernetes/` klasörünü izler; CI yeni imajın sürümünü `values.yaml`'a commit'ler, Argo CD kurar. Elle `helm upgrade` yok; cluster'da elle yapılan değişiklik geri alınır (selfHeal). | CI'dan cluster'a `helm upgrade` (push tabanlı); Argo CD Image Updater (commit atmadan imajı izler) | GitHub lokal cluster'a ulaşamaz, Argo CD ise içeriden GitHub'a ulaşır. Her deploy Git'te bir commit olarak kalır (kim, ne zaman, hangi sürüm) → dokümandaki "takip". Geri almak = Git'te geri dönmek. Eksisi: bot commit'i yüzünden push'tan önce `git pull --rebase` gerekir. |
| 2026-12-06 | **Loglama ayrı ve ortak bir eklentide** (`plugins/redmine_logging`): her eklenti kendi adıyla bir logger oluşturur (`RedmineLogging::Logger.new(source: ...)`), tek satırla `info` / `warn` / `error` yazar; satırlar `[kaynak] level=... event=... alan=değer` biçiminde. Satır Redmine'ın kendi logger'ına gider; logun nereye taşındığı ortamın işidir. | Log sınıfını eklentinin içine koymak; her yerde doğrudan `Rails.logger` | Başka eklentiler de aynı sınıfı ve aynı biçimi kullanır (.NET'te ortak class library). Tek biçim sayesinde log sisteminde tek sorguyla filtrelenir. |

## Onay bekleyen öneriler

### Ortam

| # | Konu | Öneri | Gerekçe |
|---|---|---|---|
| 1 | Redmine | Resmi Docker Hub imajı `redmine:6`; Redmine'ın kendi koduna dokunulmaz | Derlemeye gerek yok, eklenti `plugins/` klasörüne bağlanır |
| 2 | Veritabanı | PostgreSQL (`postgres:18`, makinede mevcut), ayrı container ve volume | accounting-crm ile çakışmasın; 5432 dışarıya açılmaz ya da 5433 kullanılır |
| 3 | Active Directory | Simüle: OpenLDAP container'ı + sahte kurum LDIF'i (~30 kişi, 4 seviye) | Kurumun AD'sine erişim yok; Redmine için ikisi de LDAP |
| 4 | Lokal geliştirme | Docker Compose (Redmine + Postgres + OpenLDAP); Ruby makineye kurulmaz | Her şey container'da, tek komutla ayağa kalkar |

### Eklenti

| # | Konu | Öneri | Alternatif | Gerekçe |
|---|---|---|---|---|
| 5 | LDAP ile giriş | Redmine'ın kendi `AuthSourceLdap`'ı (ilk girişte kullanıcı oluşturma) | Eklentide yeniden yazmak | Hazır ve test edilmiş; eklenti sadece hiyerarşiyi ekler |
| 6 | ~~Hiyerarşi verisi~~ | → Kesinleşti (`employees`) | | |
| 7 | ~~Senkron~~ | → Kesinleşti (saatlik CronJob + buton). Not: hazır `redmine_ldap_sync` eklentisi bakımsız ve Redmine 6 ile uyumsuz | | |
| 8 | ~~Ana sayfa~~ | → Kesinleşti (yönlendirme) | | |
| 9 | Arayüz | Redmine'da hazır gelen jQuery + `<ul>/<details>`, kişi paneli AJAX ile yüklenir | React/Vue | Ek build zinciri yok, Redmine görünümüyle uyumlu |
| 10 | Yetki kontrolü | Tek karar noktası `TaskVisibilityRule#can_view?(viewer, target)`, sunucu tarafında | Arayüzde gizleme | UI gizlemesi güvenlik değildir; tek nokta kolay test edilir |
| 11 | Hiyerarşinin proje yetkisiyle ilişkisi | **C:** sadece eklenti ekranında, salt okunur genişletme; `is_private` işler ve eklentinin kapalı olduğu projeler hariç | A) Kesişim (hiyerarşi ∩ Redmine görünürlüğü): güvenli ama amir projeye üye değilse astını göremez. B) `Issue.visible_condition` patch'i ile global genişletme: tutarlı ama çekirdeğe derin patch, sızıntı yüzeyi büyük | Değer üretir, sızıntı kontrollü. Eksisi: normal listelerde "üstün işini gizle" kuralını karşılamaz (bkz. business-rules açık soru 3) |
| 12 | Testler | Redmine'ın minitest altyapısı (`rake redmine:plugins:test`); TaskVisibilityRule için durumlar: kendisi, doğrudan ast, dolaylı ast, üst, kardeş, admin, kilitli kullanıcı, döngü | — | Yetki kuralı case'in kalbi, en yoğun test orada |

Eklenti yapısı:

```
plugins/redmine_organization_tree/
├── init.rb                                  # Redmine::Plugin.register, ayarlar
├── app/models/employee.rb                   # kurumdaki çalışan: amiri, unvanı, birimi
├── app/services/organization_tree/
│   ├── ldap/people_reader.rb                # LDAP'tan kişileri okur
│   ├── ldap/person.rb                       # LDAP'taki bir kişi (sade nesne)
│   ├── sync_ldap_users.rb               # dizini Redmine'a senkronlar
│   └── task_visibility_rule.rb              # kim kimin görevlerini görebilir
├── app/controllers/organization_tree_controller.rb
├── app/views/...
├── lib/redmine_organization_tree/hooks.rb   # ana sayfa hook'u
├── lib/tasks/organization_tree.rake         # zamanlanmış senkron
├── db/migrate/
└── test/{unit,functional,integration}
```

### Platform ve işletim

| # | Konu | Öneri | Gerekçe |
|---|---|---|---|
| 13 | Platform | On-prem Kubernetes; demo için lokalde OrbStack Kubernetes | Kamu kurumu: veri yerelliği / KVKK |
| 14 | İmaj | `redmine:6.x` + eklenti gömülü, değiştirilemez (immutable) imaj | Volume ile eklenti mount etmek sürüm takibini bozar |
| 15 | Veritabanı (prod) | CloudNativePG; base backup + WAL arşivi ile PITR (RPO ~5 dk) | Operatör yedeği ve failover'ı yönetir |
| 16 | Ekler (dosyalar) | RWX PVC; 2 replika | Redmine oturumu cookie'de, çoklu replika mümkün |
| 17 | Giriş | Ingress (nginx) + cert-manager (kurum içi CA); AD'ye LDAPS :636, salt okunur bind hesabı | — |
| 18 | CI/CD | rubocop → testler (Redmine + Postgres + OpenLDAP) → imaj build → Trivy → registry → Argo CD ile staging → manuel onayla prod; migration'lar pre-sync Job | GitOps: cluster durumu Git'te |
| 19 | İzleme | kube-prometheus-stack + Loki + blackbox probe; eklenti metrikleri: son sync zamanı, kullanıcı sayısı, döngü sayısı; "sync 2 saatten eski" alarmı | Eklentiye özel sağlık da izlenir |
| 20 | ~~Yedekleme~~ | → Kesinleşti (günlük pg_dump + ekler, geri yükleme denemesi) | |

```
             Ingress (nginx + cert-manager, kurum içi CA)
                          │
        Redmine Deployment (imaj + eklenti gömülü, 2 replika)
          │            │                 │
   CNPG PostgreSQL   RWX PVC          LDAPS :636 → AD (salt okunur bind hesabı)
   (WAL → MinIO)     (ekler)
          │
   CronJob: org sync │ CronJob: dosya yedeği (restic → MinIO)
   Monitoring: kube-prometheus-stack + Loki + blackbox
```

Zaman daralırsa ilk kesilecekler: Argo CD (yerine düz `kubectl apply`), Loki, çoklu replika. Eklenti, testler ve çalışan demo pazarlık konusu değil.

## Açık sorular (cevap bekleyen)

1. Ölçek ne (kullanıcı sayısı, birden fazla domain/forest)?
2. Mevcut platform ne (K8s, registry, object storage)?
3. RPO/RTO beklentisi ne?
