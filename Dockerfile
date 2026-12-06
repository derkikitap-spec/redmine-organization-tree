# Canlı imaj: resmi Redmine + eklentiler gömülü (değiştirilemez imaj).
# Lokal geliştirme imajı ayrıdır: docker/redmine-dev/Dockerfile
FROM redmine:6.1

# Ortak log eklentisi (redmine_organization_tree bunu kullanır) ve asıl eklenti
COPY --chown=redmine:redmine plugins/redmine_logging /usr/src/redmine/plugins/redmine_logging
COPY --chown=redmine:redmine plugins/redmine_organization_tree /usr/src/redmine/plugins/redmine_organization_tree

# Açılışta Redmine ve eklenti migration'larını çalıştır.
ENV REDMINE_PLUGINS_MIGRATE=1
