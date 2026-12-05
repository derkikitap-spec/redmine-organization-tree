# Redmine Org Chart

Redmine için kurumsal organizasyon ağacı eklentisi.

Kurumun AD/LDAP dizinindeki amir-ast ilişkilerini okuyup Redmine ana sayfasında ağaç olarak gösterir. Ağaçta bir kişiye tıklanınca o kişinin işleri görünür. Görünürlük hiyerarşiye dayanır: amir alt ağacını görür, çalışan üstünü göremez.

> Durum: geliştirme aşamasında.

## Klasör yapısı

```
plugins/redmine_org_chart/  # eklentinin kendisi (Ruby)
docker/redmine-dev/         # lokal geliştirme/test imajı (dev + test gem'leri)
Dockerfile                  # canlı imaj: Redmine 6.1 + eklenti gömülü
docker-compose.yml          # lokal ortam: Postgres + Redmine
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
- Eklenti klasörü container'a bağlı; kod değişiklikleri development modunda yeniden yüklenir.

Durdurmak: `docker compose down` (veriler volume'larda kalır). Sıfırlamak: `docker compose down -v`.

## Test

```bash
bin/test        # eklenti testleri (ayrı test veritabanında)
bin/test lint   # rubocop, Redmine'ın kod stili kurallarıyla
```

## Canlı imaj

```bash
docker build -t redmine-org-chart .
```
