# Canlı imaj: resmi Redmine + eklenti gömülü (değiştirilemez imaj).
# Lokal geliştirme imajı ayrıdır: docker/redmine-dev/Dockerfile
FROM redmine:6.1

COPY --chown=redmine:redmine plugins/redmine_organization_tree /usr/src/redmine/plugins/redmine_organization_tree

# Açılışta Redmine ve eklenti migration'larını çalıştır.
ENV REDMINE_PLUGINS_MIGRATE=1
