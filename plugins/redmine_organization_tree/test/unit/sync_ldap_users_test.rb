# frozen_string_literal: true

require_relative '../test_helper'

class SyncLdapUsersTest < ActiveSupport::TestCase
  fixtures :users, :email_addresses

  # Gerçek LDAP yerine sabit bir kişi listesi döndüren sahte okuyucu.
  FakeLdapPeopleReader = Struct.new(:people)

  def setup
    @ldap_auth_source = AuthSourceLdap.create!(name: 'Kurum dizini', host: 'ldap', port: 389,
                                     base_dn: 'ou=people,dc=kurum,dc=gov,dc=tr', attr_login: 'uid')
  end

  def test_creates_users_and_manager_relations
    result = sync(person('mehmet.demir'), person('ayse.yilmaz', manager: 'mehmet.demir'))

    ayse = User.find_by_login('ayse.yilmaz')

    assert_equal 2, result.created
    assert_equal @ldap_auth_source.id, ayse.auth_source_id
    assert_equal User.find_by_login('mehmet.demir'), Employee.find_by(user: ayse).manager
    assert_nil Employee.find_by(user: User.find_by_login('mehmet.demir')).manager
  end

  def test_updates_changed_mail
    sync(person('ali.kurt'))
    sync(person('ali.kurt', mail: 'ali.kurt@yeni.gov.tr'))

    assert_equal 'ali.kurt@yeni.gov.tr', User.find_by_login('ali.kurt').mail
  end

  def test_updates_changed_name_and_title
    sync(person('ayse.yilmaz', title: 'Uzman'))
    result = sync(person('ayse.yilmaz', lastname: 'Kaya', title: 'Şube Müdürü'))

    ayse = User.find_by_login('ayse.yilmaz')

    assert_equal 1, result.updated
    assert_equal 'Kaya', ayse.lastname
    assert_equal 'Şube Müdürü', Employee.find_by(user: ayse).title
  end

  def test_locks_user_removed_from_directory_and_drops_relation
    sync(person('mehmet.demir'), person('ali.kurt', manager: 'mehmet.demir'))
    result = sync(person('mehmet.demir'))

    ali = User.find_by_login('ali.kurt')

    assert_equal 1, result.locked
    assert ali.locked?
    assert_nil Employee.find_by(user: ali)
  end

  def test_does_not_touch_local_account_with_same_login
    result = sync(person('admin'))

    assert_nil User.find_by_login('admin').auth_source_id
    assert_equal 1, result.warnings.size
  end

  def test_manager_missing_from_directory_leaves_manager_empty
    sync(person('ali.kurt', manager: 'nobody'))

    assert_nil Employee.find_by(user: User.find_by_login('ali.kurt')).manager
  end

  def test_user_that_cannot_be_updated_is_warned_but_not_locked
    sync(person('ali.kurt'))
    result = sync(person('ali.kurt', mail: 'admin@somenet.foo')) # e-posta başka bir kullanıcıda

    assert_equal 1, result.warnings.size
    assert_not User.find_by_login('ali.kurt').locked?
    assert Employee.find_by(user: User.find_by_login('ali.kurt'))
  end

  def test_writes_summary_to_log
    log = capture_redmine_log { sync(person('mehmet.demir'), person('ayse.yilmaz', manager: 'mehmet.demir')) }

    assert_includes log, 'level=info event=ldap_sync_finished read=2 created=2 updated=0 locked=0 warnings=0'
  end

  def test_nothing_changes_when_sync_fails_halfway
    broken = person('ali.kurt').tap { |p| p.dn = nil } # dn'i olmayan kayıt employees'a yazılamaz

    assert_raises(ActiveRecord::RecordInvalid) { sync(person('mehmet.demir'), broken) }
    assert_nil User.find_by_login('mehmet.demir')
  end

  private

  def sync(*entries)
    OrganizationTree::SyncLdapUsers.new(ldap_auth_source: @ldap_auth_source,
                                        ldap_people_reader: FakeLdapPeopleReader.new(entries)).call
  end

  def person(login, manager: nil, lastname: 'Soyad', title: 'Uzman', mail: "#{login}@kurum.gov.tr")
    OrganizationTree::Ldap::Person.new(
      dn: dn(login), login: login, firstname: login.split('.').first.capitalize, lastname: lastname,
      mail: mail, title: title, department: 'Birim', manager_dn: manager && dn(manager)
    )
  end

  def dn(login)
    "uid=#{login},ou=people,dc=kurum,dc=gov,dc=tr"
  end
end
