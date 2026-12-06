# Redmine Organization Tree

Redmine için kurumsal organizasyon ağacı eklentisi ve onu çalıştıran uçtan uca altyapı (Kubernetes, CI/CD, izleme, yedekleme).

- **Ana sayfada organizasyon şeması:** kurumun AD/LDAP dizinindeki amir-ast ilişkilerinden, kademe kademe açılan bir ağaç.
- **Kişiye tıklayınca:** unvanı, birimi, e-postası, amiri ve açık görevleri.
- **Hiyerarşiye dayalı yetki:** herkes kendisinin ve altındakilerin görevlerini görür. Üstünün ve aynı seviyedekilerin görevlerini göremez; istenirse 404 döner. Şemada sadece bir üstteki amirin adı ve unvanı görünür.
- **Dizin hesabıyla giriş:** şifre Redmine'da saklanmaz, her girişte dizine sorulur. Kişiler ve amirler saatte bir dizinden senkronlanır.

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
plugins/redmine_organization_tree/  # eklentinin kendisi (Ruby): şema, görev paneli, yetki, senkron
plugins/redmine_logging/            # ortak log eklentisi: tek satırla, aynı biçimde log (başka eklentiler de kullanabilir)
docker-compose.yml                  # lokal geliştirme ortamı: Redmine + Postgres + OpenLDAP
docker/redmine-dev/                 # lokal geliştirme/test imajı (test gem'leriyle)
Dockerfile                          # canlı imaj: Redmine 6.1 + eklentiler gömülü
kubernetes/                         # cluster'da NE çalışıyor (Helm chart)
deploy/argocd/                      # kod cluster'a NASIL gidiyor (Argo CD)
monitoring/                         # cluster NASIL izleniyor (Loki, Alloy, Prometheus, Grafana + dashboard'lar)
.github/workflows/                  # CI: lint + test + imajı ghcr.io'ya gönder + values.yaml'ı güncelle (sadece main)
seed/                               # demo verisi: sahte kurum (LDAP) ve demo projeleri/görevleri (Postgres)
bin/                                # tek komutluk işler: test, senkron, kurulumlar, yedek denemesi
brain/                              # iş kuralları ve teknik kararlar (alternatifler ve gerekçeleriyle)
```

## Lokal geliştirme

Gereksinim: Docker (ör. OrbStack). Ruby kurmaya gerek yok; her şey container'da çalışır.

```bash
cp .env.example .env                       # 1. şifreleri doldur (repoya girmez)
docker compose up -d --build               # 2. Redmine + Postgres + OpenLDAP
bin/load-ldap-seed                         # 3. sahte kurumu LDAP'a yükle (30 kişi, 4 seviye)
bin/setup-redmine-ldap-connection          # 4. Redmine'a LDAP bağlantısını tanımla
bin/sync-ldap-users                        # 5. kişileri ve amirleri Redmine'a senkronla
docker compose exec redmine bundle exec rake redmine:load_default_data REDMINE_LANG=tr   # 6. Redmine'ın hazır verisi
docker compose exec -T db psql -U redmine -d redmine < seed/redmine-projects-and-tasks.sql   # 7. demo projeleri ve görevleri
```

Ardından http://localhost:3000 → dizindeki herhangi bir kullanıcıyla giriş: `tolga.sen`, `ayse.yilmaz`, `ali.kurt`... Şifre (sadece demo): `Parola123!`. Kod değişiklikleri sayfayı yenileyince görünür.

| Ne | Nerede |
|---|---|
| Redmine | http://localhost:3000 (yerel yönetici: `admin` / `admin`, ilk girişte şifre değiştirmeyi ister) |
| PostgreSQL (DBeaver vb.) | `127.0.0.1:5433`, veritabanı ve kullanıcı `redmine`, şifre `.env`'de |
| OpenLDAP | `ldap://127.0.0.1:3389`, base DN `dc=kurum,dc=gov,dc=tr`, salt okunur hesap `cn=readonly,...` (şifre `.env`'de) |
| Loglar | `docker compose logs -f redmine \| grep redmine_organization_tree` |

Durdurmak: `docker compose down` (veriler kalır). Sıfırlamak: `docker compose down -v`.

## Test

```bash
bin/test        # iki eklentinin testleri, ayrı bir test veritabanında
bin/test lint   # rubocop, Redmine'ın kod stili kurallarıyla
```

## Kubernetes'e kurulum (lokalde OrbStack)

Ön koşul: cluster'da **ingress-nginx** ve **CloudNativePG** operatörü kurulu olmalı.

```bash
bin/k8s-create-secrets          # 1. uygulamanın şifreleri, .env'den (repoya şifre girmez)
bin/k8s-install-argocd          # 2. Argo CD'yi kurar; Argo CD uygulamayı GitHub'dan alıp kurar
kubectl --context=orbstack -n redmine create job --from=cronjob/redmine-sync-ldap-users redmine-sync-ldap-users-now   # 3. ilk senkron
bin/k8s-load-demo-projects-and-tasks   # 4. demo projeleri ve görevleri (bir kez)
bin/k8s-install-monitoring      # 5. izleme: Loki, Alloy, Prometheus, Grafana + dashboard'lar
```

| Ne | Adres |
|---|---|
| Redmine | http://redmine.k8s.orb.local |
| Argo CD (hangi sürüm kurulu, son deploy) | http://argocd.k8s.orb.local (kullanıcı `admin`, şifreyi script yazdırır) |
| Grafana (loglar ve sağlık) | http://grafana.k8s.orb.local (kullanıcı `admin`, şifreyi almanın komutunu script yazdırır) |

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

Kurumun ortamında sadece `values.yaml` değişir: `demoLdapServer.enabled: false`, `companyLdapServer.address` kurumun AD'si, `companyLdapServer.usernameAttribute: sAMAccountName`, `redmine.publicAddress` kurumun adresi.

### Yedekleme

Her gece 03:00'te veritabanı (`pg_dump`) ve görev ekleri (`tar.gz`) yedek diskine alınır; 7 günden eskiler silinir. Yedeğin gerçekten geri yüklenebildiğini denemek için (canlı veritabanına dokunmaz; geçici bir veritabanına geri yükleyip kayıt sayılarını karşılaştırır):

```bash
bin/k8s-test-backup-restore
```

## Otomatik deploy: CI + Argo CD

**Deploy = `main`'e push.** Kimse elle `helm upgrade` yazmaz.

```
push → CI (GitHub Actions): lint → test → imajı ghcr.io'ya gönder → values.yaml'a yeni imaj sürümünü yaz
                                                                              ↓
                                          Argo CD (cluster'ın içinde) değişikliği görür → kurar
```

- CI: `.github/workflows/ci-lint-test-and-publish-image.yml`. Sadece `main`'e push'ta çalışır.
- Argo CD: `deploy/argocd/watch-github-and-deploy-redmine.yaml` → "bu reponun `kubernetes/` klasörünü izle, `redmine` namespace'ine kur". Cluster'da elle yapılan değişiklikleri GitHub'daki haline geri getirir.
- CI'ın attığı `deploy: redmine image ...` commit'i yüzünden, bir sonraki push'tan önce `git pull --rebase` gerekir.

## İzleme

```
loglar:  pod'ların console çıktısı → Alloy (toplar) → Loki (saklar) ─┐
                                                                     ├→ Grafana (gösterir)
sağlık:  Kubernetes → Prometheus (pod durumu, CPU/RAM, CronJob'lar) ─┘
```

Grafana'da iki hazır dashboard var; ikisi de kodda (`monitoring/dashboards/`) duruyor ve Grafana açılınca kendisi yükleniyor:

| Dashboard | İçinde |
|---|---|
| **Redmine – loglar** (açılış sayfası) | Yanlış şifre denemeleri, reddedilen görev istekleri, hatalar, senkron sonuçları, kim kimin görevlerine baktı |
| **Redmine – sağlık** | Redmine ve Postgres ayakta mı, son başarılı senkron ve yedekler ne zaman, yeniden başlamalar, RAM ve CPU |

Eklentiler ortak `redmine_logging` eklentisiyle tek satırla log yazar (.NET'teki `ILogger` gibi):

```ruby
OrganizationTree::LOGGER.warn('task_view_denied', viewer: 'ali.kurt', person: 'mehmet.demir')
# → [redmine_organization_tree] level=warn event=task_view_denied viewer=ali.kurt person=mehmet.demir
```

| Olay | Seviye | Ne zaman |
|---|---|---|
| `task_view_allowed` | info | Biri bir kişinin görevlerini görüntüledi (denetim kaydı) |
| `task_view_denied` | warn | Yetkisi olmayan birinin görevleri istendi (404 döndü) |
| `ldap_sync_finished` | info | Senkron bitti: kaç kişi okundu, oluşturuldu, kilitlendi |
| `ldap_sync_warning` | warn | Senkronda atlanan ya da güncellenemeyen kişi |
| `ldap_unreachable` | error | LDAP'a ulaşılamadı |
| `ldap_sync_failed` | error | Senkron başka bir hatayla durdu |

## Kararlar

Önemli teknik kararlar, alternatifleri ve gerekçeleri: [brain/technical-decisions.md](brain/technical-decisions.md). İş kuralları ve varsayımlar: [brain/business-rules.md](brain/business-rules.md).
