# frozen_string_literal: true

# Redmine'a kurum dizinini (LDAP) kimlik doğrulama kaynağı olarak tanımlar.
# Admin > LDAP kimlik doğrulama ekranında elle yapılacak ayarın kodla yapılmış hali.
# Tekrar çalıştırmak güvenli: aynı isimli tanım varsa güncellenir.
#
# Çalıştırma: bin/redmine-ldap-setup

source = AuthSourceLdap.find_or_initialize_by(name: 'Kurum dizini')

source.assign_attributes(
  host: ENV.fetch('LDAP_HOST'),
  port: Integer(ENV.fetch('LDAP_PORT', '389')),
  ldap_mode: :ldap,                          # canlıda: :ldaps_verify_peer (LDAPS, sertifika doğrulamalı)
  account: ENV.fetch('LDAP_BIND_DN'),        # salt okunur servis hesabı
  account_password: ENV.fetch('LDAP_BIND_PASSWORD'),
  base_dn: ENV.fetch('LDAP_BASE_DN'),
  filter: '(objectClass=inetOrgPerson)',
  attr_login: 'uid',                         # AD'de: sAMAccountName
  attr_firstname: 'givenName',
  attr_lastname: 'sn',
  attr_mail: 'mail',
  onthefly_register: true,                   # ilk girişte Redmine kullanıcısını otomatik oluştur
  timeout: 10
)

source.save!
puts "LDAP tanımı hazır: #{source.name} (id=#{source.id}, #{source.host}:#{source.port}, #{source.base_dn})"

# Bağlantıyı servis hesabıyla dene.
source.test_connection
puts 'Bağlantı testi başarılı.'
