# frozen_string_literal: true

# Eklentinin komutları. Hem geliştirmede (bin/setup-redmine-ldap-connection, bin/sync-ldap-users) hem Kubernetes'te
# (saatlik CronJob) aynı komutlar çalışır.
namespace :redmine_organization_tree do
  desc "Redmine'a kurum dizinini (LDAP) giriş kaynağı olarak tanımlar. Ayarlar LDAP_* ortam değişkenlerinden okunur."
  task setup_ldap_connection: :environment do
    # Admin > LDAP kimlik doğrulama ekranında elle yapılacak ayarın kodla yapılmış hali.
    # Tekrar çalıştırmak güvenli: aynı isimli tanım varsa güncellenir.
    ldap_auth_source = AuthSourceLdap.find_or_initialize_by(name: OrganizationTree::LDAP_AUTH_SOURCE_NAME)
    ldap_auth_source.assign_attributes(
      host: ENV.fetch('LDAP_HOST'),
      port: Integer(ENV.fetch('LDAP_PORT', '389')),
      ldap_mode: :ldap,                          # canlıda: :ldaps_verify_peer (LDAPS, sertifika doğrulamalı)
      account: ENV.fetch('LDAP_BIND_DN'),        # salt okunur servis hesabı
      account_password: ENV.fetch('LDAP_BIND_PASSWORD'),
      base_dn: ENV.fetch('LDAP_BASE_DN'),
      filter: '(objectClass=inetOrgPerson)',
      attr_login: ENV.fetch('LDAP_LOGIN_ATTRIBUTE', 'uid'), # AD'de: sAMAccountName
      attr_firstname: 'givenName',
      attr_lastname: 'sn',
      attr_mail: 'mail',
      onthefly_register: true,                   # ilk girişte Redmine kullanıcısını otomatik oluştur
      timeout: 10
    )
    ldap_auth_source.save!
    puts "LDAP tanımı hazır: #{ldap_auth_source.name} (#{ldap_auth_source.host}:#{ldap_auth_source.port}, #{ldap_auth_source.base_dn})"

    ldap_auth_source.test_connection
    puts 'Bağlantı testi başarılı.'
  end

  desc 'Kurum dizinini Redmine\'a senkronlar: kişiler users\'a, kim kimin amiri employees\'a.'
  task sync_ldap_users: :environment do
    ldap_auth_source = AuthSourceLdap.find_by!(name: OrganizationTree::LDAP_AUTH_SOURCE_NAME)
    puts OrganizationTree::SyncLdapUsers.new(ldap_auth_source: ldap_auth_source).call
  end
end
