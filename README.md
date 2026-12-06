# Redmine Org Chart

Redmine için kurumsal organizasyon ağacı eklentisi.

Kurumun AD/LDAP dizinindeki amir-ast ilişkilerini okuyup Redmine ana sayfasında ağaç olarak gösterir. Ağaçta bir kişiye tıklanınca o kişinin işleri görünür. Görünürlük hiyerarşiye dayanır: amir alt ağacını görür, çalışan üstünü göremez.

> Durum: geliştirme aşamasında.

## Klasör yapısı

```
plugins/redmine_organization_tree/  # eklentinin kendisi (Ruby)
docker/redmine-dev/         # lokal geliştirme/test imajı (dev + test gem'leri)
Dockerfile                  # canlı imaj: Redmine 6.1 + eklenti gömülü
docker-compose.yml          # lokal geliştirme ortamı: Postgres + Redmine + OpenLDAP
deploy/helm/                # Kubernetes kurulumu (Helm chart)
ldap/seed.ldif              # seed: sahte kurumun kişileri ve amirleri (30 kişi, 4 seviye)
db/seed-projects-and-tasks.sql  # seed: demo projeleri ve görevleri (sadece demo)
bin/test                    # testler ve lint (Docker içinde)
.github/workflows/ci.yml    # CI: lint + test + imaj build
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
bin/load-ldap-seed   # sahte kurumu (ldap/seed.ldif) dizine yükler (tekrar çalıştırmak güvenli)
```

30 kişi, 4 seviye: Genel Müdür → 3 Daire Başkanı → 6 Şube Müdürü → 20 çalışan. Hiyerarşi `manager` niteliğinde.
Kullanıcı adları `ldap/seed.ldif` içinde (ör. `mehmet.demir`, `tolga.sen`, `ayse.yilmaz`, `ali.kurt`).
Tüm kullanıcıların şifresi (sadece lokal geliştirme): `Parola123!`

### Redmine'a LDAP ile giriş

```bash
bin/setup-redmine-ldap-connection   # Redmine'a "Kurum dizini" LDAP tanımını yapar (tekrar çalıştırmak güvenli)
bin/sync-ldap-users                 # dizindeki kişileri ve amirlerini Redmine'a senkronlar (tekrar çalıştırmak güvenli)
```

Ardından http://localhost:3000/login adresinde dizindeki herhangi bir kullanıcıyla giriş yapılabilir (ör. `ayse.yilmaz` / `Parola123!`). Redmine kullanıcıyı ilk girişte otomatik oluşturur; şifre Redmine'da saklanmaz, her girişte dizine sorulur.

### Demo verisi (sadece lokal)

Redmine boş gelir. Demo için 3 proje ve 40 görev `db/seed-projects-and-tasks.sql` dosyasındadır; `bin/sync-ldap-users`'ten sonra, boş bir Redmine'a bir kez yüklenir:

```bash
docker compose exec redmine bundle exec rake redmine:load_default_data REDMINE_LANG=tr   # Redmine'ın hazır verisi: iş tipleri, durumlar, roller
docker compose exec -T db psql -U redmine -d redmine < db/seed-projects-and-tasks.sql
```
- Eklenti klasörü container'a bağlı; kod değişiklikleri development modunda yeniden yüklenir.

Durdurmak: `docker compose down` (veriler volume'larda kalır). Sıfırlamak: `docker compose down -v`.

## Test

```bash
bin/test        # eklenti testleri (ayrı test veritabanında)
bin/test lint   # rubocop, Redmine'ın kod stili kurallarıyla
```

## Kubernetes (lokalde OrbStack)

Chart (`deploy/helm/redmine-organization-tree/templates/`):

| Dosya | Ne |
|---|---|
| `redmine-deployment.yaml` | Redmine + eklenti (imaja gömülü); açılışta migration'ları kendisi çalıştırır |
| `redmine-service.yaml`, `redmine-ingress.yaml` | Cluster içi adres ve dışarıdan erişim (nginx) |
| `redmine-attachments-disk.yaml` | Görev ekleri için kalıcı disk |
| `postgres-cluster.yaml` | PostgreSQL (CloudNativePG); DB şifresini operatör üretir |
| `sync-ldap-users-cronjob.yaml` | Saatte bir LDAP'tan senkron |
| `demo-ldap-server.yaml` | Demo dizini: OpenLDAP + `ldap/seed.ldif` (kurumda kapatılır, AD kullanılır) |

Loglar container çıktısındadır (Loki toplar, Grafana'dan izlenir). Gerekenler: cluster'da ingress-nginx ve CloudNativePG operatörü.

```bash
docker build -t redmine-organization-tree:local .   # canlı imaj (OrbStack K8s lokal imajı doğrudan kullanır)
bin/k8s-create-secrets                               # Secret'ı .env'den oluşturur (repoya şifre girmez)
helm upgrade --install redmine deploy/helm/redmine-organization-tree \
  --kube-context=orbstack -n redmine --set-file demoLdap.seedLdif=ldap/seed.ldif
kubectl --context=orbstack -n redmine create job --from=cronjob/redmine-sync-ldap-users redmine-sync-ldap-users-now   # ilk senkron, saat başını beklemeden
bin/k8s-load-demo-data                               # demo projeleri ve görevleri (bir kez)
```

Adres: http://redmine.k8s.orb.local

Kurumun ortamında: `demoLdap.enabled=false`, `ldap.host` kurumun AD'si, `ldap.loginAttribute=sAMAccountName`, `ingress.host` kurumun adresi.
