# Redmine Organization Tree

Redmine için kurumsal organizasyon ağacı eklentisi.

Kurumun AD/LDAP dizinindeki amir-ast ilişkilerini okuyup Redmine ana sayfasında ağaç olarak gösterir. Ağaçta bir kişiye tıklanınca o kişinin işleri görünür. Görünürlük hiyerarşiye dayanır: amir alt ağacını görür, çalışan üstünü göremez.

> Durum: geliştirme aşamasında.

## Mimari

**1. Çalışırken:** kullanıcı Redmine'ı açar; giriş ve hiyerarşi kurumun dizininden gelir.

```mermaid
flowchart LR
  user([Kullanıcı]) --> nginx[nginx ingress] --> redmine[Redmine<br/>+ eklentiler]
  redmine --> pg[(PostgreSQL)]
  redmine --> files[(Görev ekleri<br/>diski)]
  redmine -- giriş --> ad[(Kurumun AD / LDAP)]
  sync[[Saatlik<br/>LDAP senkronu]] -- kişiler ve amirler --> ad
  sync --> pg
  backup[[Gece yedekleri]] --> pg
  backup --> files
  backup --> backups[(Yedek diski)]
```

**2. Kod canlıya nasıl gider:** `main`'e push edilen kod, kimse elle komut yazmadan Kubernetes'e kurulur.

```mermaid
flowchart LR
  dev([Geliştirici]) -- push --> repo[(GitHub repo)]
  repo --> ci[CI: GitHub Actions<br/>lint → test → imaj]
  ci --> ghcr[(ghcr.io<br/>imaj)]
  ci -- yeni sürümü<br/>values.yaml'a yazar --> repo
  argo[Argo CD<br/>cluster'ın içinde] -- izler --> repo
  argo -- kurar --> k8s[Kubernetes'teki<br/>Redmine]
  ghcr -. imaj çekilir .-> k8s
```

**3. İzleme:** loglar ve sağlık sayıları aynı ekranda.

```mermaid
flowchart LR
  redmine[Redmine ve<br/>diğer pod'lar] -. console logları .-> alloy[Alloy<br/>toplayıcı] --> loki[(Loki<br/>log deposu)] --> grafana[Grafana<br/>ekran]
  k8s[Kubernetes] -. pod durumu, CPU/RAM,<br/>CronJob sonuçları .-> prom[(Prometheus<br/>sağlık sayıları)] --> grafana
```

| Bileşen | Görevi |
|---|---|
| Redmine + eklentiler | `redmine_organization_tree` (şema, görev paneli, yetki) ve ortak `redmine_logging` |
| PostgreSQL | Redmine'ın verisi + eklentinin `employees` tablosu (kim kimin amiri) |
| AD / LDAP | Giriş (şifre her girişte sorulur) ve hiyerarşinin kaynağı |
| Saatlik LDAP senkronu | Dizindeki kişileri ve amirleri Redmine'a kopyalar |
| Gece yedekleri | Veritabanı (`pg_dump`) ve görev ekleri, 7 gün saklanır |
| CI + Argo CD | `main`'e push → test → imaj → otomatik deploy |
| Alloy + Loki + Grafana | Loglar: toplanır, saklanır, tarayıcıda gösterilir |
| Prometheus + Grafana | Sağlık: Redmine ayakta mı, senkron ve yedek başarılı mı, CPU/RAM |

## Klasör yapısı

```
plugins/redmine_organization_tree/  # eklentinin kendisi (Ruby)
plugins/redmine_logging/            # ortak log eklentisi: tek satırla, aynı biçimde log (başka eklentiler de kullanabilir)
docker/redmine-dev/         # lokal geliştirme/test imajı (dev + test gem'leri)
Dockerfile                  # canlı imaj: Redmine 6.1 + eklenti gömülü
docker-compose.yml          # lokal geliştirme ortamı: Postgres + Redmine + OpenLDAP
kubernetes/                 # uygulamayı Kubernetes'te çalıştıran her şey (Helm chart)
deploy/argocd/              # otomatik deploy: Argo CD kurulum ayarları + GitHub'ı izleme dosyası
seed/                       # demo verisi (sadece lokal/demo)
  ldap-people-and-managers.ldif    # sahte kurumun kişileri ve amirleri (30 kişi, 4 seviye), LDAP'a
  redmine-projects-and-tasks.sql   # demo projeleri ve görevleri, Postgres'e
bin/test                    # testler ve lint (Docker içinde)
.github/workflows/ci-lint-test-and-publish-image.yml  # CI (sadece main): lint + test + imajı ghcr.io'ya gönder
brain/                      # iş kuralları ve teknik kararlar
```

## Çalıştırma

Gereksinim: Docker (ör. OrbStack). Ruby kurmaya gerek yok.

```bash
cp .env.example .env   # değerleri doldur
docker compose up -d --build
```

- Redmine: http://localhost:3000 (ilk giriş `admin` / `admin`, Redmine şifre değiştirmeyi ister)
- PostgreSQL (DBeaver vb.): `127.0.0.1:5433`, veritabanı ve kullanıcı `redmine`, şifre `.env`'de
- OpenLDAP: `ldap://127.0.0.1:3389`, base DN `dc=kurum,dc=gov,dc=tr`. Anonim okuma kapalı.
  - Salt okunur hesap: `cn=readonly,dc=kurum,dc=gov,dc=tr` (şifre `.env`'de `LDAP_READONLY_PASSWORD`)
  - Yönetici: `cn=admin,dc=kurum,dc=gov,dc=tr` (şifre `.env`'de `LDAP_ADMIN_PASSWORD`)
  - Deneme: `ldapsearch -x -H ldap://127.0.0.1:3389 -b dc=kurum,dc=gov,dc=tr -D cn=readonly,dc=kurum,dc=gov,dc=tr -W`

### Sahte kurum

```bash
bin/load-ldap-seed   # sahte kurumu (seed/ldap-people-and-managers.ldif) dizine yükler (tekrar çalıştırmak güvenli)
```

30 kişi, 4 seviye: Genel Müdür → 3 Daire Başkanı → 6 Şube Müdürü → 20 çalışan. Hiyerarşi `manager` niteliğinde.
Kullanıcı adları `seed/ldap-people-and-managers.ldif` içinde (ör. `mehmet.demir`, `tolga.sen`, `ayse.yilmaz`, `ali.kurt`).
Tüm kullanıcıların şifresi (sadece lokal geliştirme): `Parola123!`

### Redmine'a LDAP ile giriş

```bash
bin/setup-redmine-ldap-connection   # Redmine'a "Kurum dizini" LDAP tanımını yapar (tekrar çalıştırmak güvenli)
bin/sync-ldap-users                 # dizindeki kişileri ve amirlerini Redmine'a senkronlar (tekrar çalıştırmak güvenli)
```

Ardından http://localhost:3000/login adresinde dizindeki herhangi bir kullanıcıyla giriş yapılabilir (ör. `ayse.yilmaz` / `Parola123!`). Redmine kullanıcıyı ilk girişte otomatik oluşturur; şifre Redmine'da saklanmaz, her girişte dizine sorulur.

### Demo verisi (sadece lokal)

Redmine boş gelir. Demo için 3 proje ve 40 görev `seed/redmine-projects-and-tasks.sql` dosyasındadır; `bin/sync-ldap-users`'ten sonra, boş bir Redmine'a bir kez yüklenir:

```bash
docker compose exec redmine bundle exec rake redmine:load_default_data REDMINE_LANG=tr   # Redmine'ın hazır verisi: iş tipleri, durumlar, roller
docker compose exec -T db psql -U redmine -d redmine < seed/redmine-projects-and-tasks.sql
```
- Eklenti klasörü container'a bağlı; kod değişiklikleri development modunda yeniden yüklenir.

Durdurmak: `docker compose down` (veriler volume'larda kalır). Sıfırlamak: `docker compose down -v`.

## Test

```bash
bin/test        # eklenti testleri (ayrı test veritabanında)
bin/test lint   # rubocop, Redmine'ın kod stili kurallarıyla
```

## Kubernetes (lokalde OrbStack)

`kubernetes/` klasörü (Helm chart). Kaynaklar türlerine göre klasörlerde; dosya adı neye ait olduğunu söyler:

```
kubernetes/
├── Chart.yaml                                  # chart'ın adı ve sürümü
├── values.yaml                                 # ortama göre değişen ayarlar (şifre yok)
└── templates/                                  # Helm bu klasör adını zorunlu tutuyor
    ├── _shared-names-labels-and-environment-variables.tpl   # ortak tanımlar
    ├── deployments/                            # sürekli çalışan uygulamalar
    │   ├── redmine-deployment.yaml             # Redmine + eklenti; açılışta migration'ları kendisi çalıştırır
    │   └── demo-ldap-server-deployment.yaml    # kurumun AD'si yerine demo LDAP (kurumda kapatılır)
    ├── services/                               # cluster içi sabit adresler
    │   ├── redmine-service.yaml
    │   └── demo-ldap-server-service.yaml
    ├── ingresses/                              # dışarıdan erişim (nginx)
    │   └── redmine-ingress.yaml
    ├── config-files/
    │   └── demo-ldap-seed-file.yaml            # demo LDAP'a açılışta yüklenen sahte kurum (seed/ldap-people-and-managers.ldif)
    ├── persistent-disks/                       # pod silinse de kalan diskler
    │   ├── redmine-attachments-disk.yaml       # görev ekleri
    │   └── backups-disk.yaml                   # yedekler (database/, attachments/)
    ├── cronjobs/                               # zamanlanmış işler
    │   ├── sync-ldap-users-every-hour.yaml     # saatte bir LDAP'tan senkron
    │   ├── backup-database-every-night.yaml    # her gece veritabanı yedeği; 7 günden eskiler silinir
    │   └── backup-attachments-every-night.yaml # her gece görev ekleri yedeği; 7 günden eskiler silinir
    └── database/
        └── postgres-cluster.yaml               # PostgreSQL (CloudNativePG); DB şifresini operatör üretir
```

Loglar container çıktısındadır (Loki toplar, Grafana'dan izlenir). Gerekenler: cluster'da ingress-nginx ve CloudNativePG operatörü.

```bash
bin/k8s-create-secrets                               # Secret'ı .env'den oluşturur (repoya şifre girmez)
helm upgrade --install redmine kubernetes \
  --kube-context=orbstack -n redmine --set-file demoLdapServer.seedFile=seed/ldap-people-and-managers.ldif
kubectl --context=orbstack -n redmine create job --from=cronjob/redmine-sync-ldap-users redmine-sync-ldap-users-now   # ilk senkron, saat başını beklemeden
bin/k8s-load-demo-projects-and-tasks                 # demo projeleri ve görevleri (bir kez)
```

Adres: http://redmine.k8s.orb.local

İmajı CI oluşturur ve `ghcr.io/derkikitap-spec/redmine-organization-tree`'ye gönderir; `kubernetes/values.yaml`'daki `redmine.image.tag`'i de CI her `main` push'unda yeni imajın commit koduna çevirir.

Yedeğin geri yüklenebildiğini denemek (canlı veritabanına dokunmaz; geçici bir veritabanına geri yükleyip kayıt sayılarını karşılaştırır):

```bash
bin/k8s-test-backup-restore
```

Kurumun ortamında (`values.yaml`): `demoLdapServer.enabled: false`, `companyLdapServer.address` kurumun AD'si, `companyLdapServer.usernameAttribute: sAMAccountName`, `redmine.publicAddress` kurumun adresi.

## Otomatik deploy (Argo CD)

Argo CD cluster'ın içinde çalışır ve GitHub'daki `kubernetes/` klasörünü izler. CI her `main` push'unda yeni imajın sürümünü `kubernetes/values.yaml`'a yazar; Argo CD bu değişikliği birkaç dakika içinde görüp kurar. Yani **deploy = `main`'e push**; elle `helm upgrade` yazılmaz.

```
push → CI: lint + test → imajı ghcr.io'ya gönder → values.yaml'a yeni sürümü yaz
                                                          ↓
                                Argo CD (cluster'da) değişikliği görür → kurar
```

```
deploy/                                       # kod cluster'a NASIL gidiyor (kubernetes/ ise cluster'da NE çalışıyor)
└── argocd/
    ├── install-argocd-settings.yaml          # Argo CD'nin kendi kurulum ayarları (web ekranı adresi vb.)
    └── watch-github-and-deploy-redmine.yaml  # Argo CD'ye: "bu reponun kubernetes/ klasörünü izle, redmine namespace'ine kur"
```

```bash
bin/k8s-create-secrets      # uygulamanın şifreleri (bir kez)
bin/k8s-install-argocd      # Argo CD'yi kurar, izleme dosyasını uygular, web ekranı şifresini yazdırır
```

Web ekranı: http://argocd.k8s.orb.local (kullanıcı `admin`). Hangi sürümün kurulu olduğu, son deploy zamanı ve bozuk bir şey olup olmadığı burada görünür.

## Loglar

Eklentiler ortak `redmine_logging` eklentisiyle tek satırla log yazar (.NET'teki `ILogger` gibi):

```ruby
OrganizationTree::LOGGER.warn('task_view_denied', viewer: 'ali.kurt', person: 'mehmet.demir')
```

Hepsi aynı biçimde tek satır üretir:

```
[redmine_organization_tree] level=warn event=task_view_denied viewer=ali.kurt person=mehmet.demir
[redmine_organization_tree] level=info event=ldap_sync_finished read=30 created=0 updated=0 locked=0 warnings=0
```

| Olay | Seviye | Ne zaman |
|---|---|---|
| `task_view_allowed` | info | Biri bir kişinin görevlerini görüntüledi (denetim kaydı) |
| `task_view_denied` | warn | Yetkisi olmayan birinin görevleri istendi (404 döndü) |
| `ldap_sync_finished` | info | Senkron bitti: kaç kişi okundu, oluşturuldu, kilitlendi |
| `ldap_sync_warning` | warn | Senkronda atlanan ya da güncellenemeyen kişi |
| `ldap_unreachable` | error | LDAP'a ulaşılamadı |
| `ldap_sync_failed` | error | Senkron başka bir hatayla durdu |

Lokalde görmek için: `docker compose logs -f redmine | grep redmine_organization_tree`

