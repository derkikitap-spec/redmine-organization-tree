# frozen_string_literal: true

require_relative '../test_helper'

class LdapPeopleReaderTest < ActiveSupport::TestCase
  # Gerçek bir LDAP sunucusu yerine, aranan sonuçları döndüren sahte bağlantı.
  class FakeConnection
    attr_reader :last_search

    def initialize(entries)
      @entries = entries
    end

    def search(**options)
      @last_search = options
      @entries
    end
  end

  def test_reads_people_with_their_manager
    top = person('mehmet.demir', 'Mehmet', 'Demir', 'Genel Müdür', 'Genel Müdürlük')
    report = person('ayse.yilmaz', 'Ayşe', 'Yılmaz', 'Şube Müdürü', 'Yazılım Şubesi', manager: 'mehmet.demir')

    mehmet, ayse = build_reader([top, report]).people

    assert_nil mehmet.manager_dn
    assert_equal 'ayse.yilmaz', ayse.login
    assert_equal 'Ayşe', ayse.firstname
    assert_equal 'Şube Müdürü', ayse.title
    assert_equal 'Yazılım Şubesi', ayse.department
    assert_equal dn('mehmet.demir'), ayse.manager_dn
  end

  def test_skips_entries_without_login
    service_account = Net::LDAP::Entry.new('cn=readonly,dc=kurum,dc=gov,dc=tr')

    assert_empty build_reader([service_account]).people
  end

  def test_searches_under_base_dn_with_configured_filter
    connection = FakeConnection.new([])
    build_reader(connection: connection).people

    assert_equal 'ou=people,dc=kurum,dc=gov,dc=tr', connection.last_search[:base]
    assert_equal '(objectClass=inetOrgPerson)', connection.last_search[:filter].to_s
    assert_includes connection.last_search[:attributes], 'manager'
  end

  private

  def build_reader(entries = [], connection: FakeConnection.new(entries))
    OrganizationTree::Ldap::PeopleReader.new(ldap_auth_source: ldap_auth_source, connection: connection)
  end

  def ldap_auth_source
    AuthSourceLdap.new(
      name: 'Kurum dizini', host: 'ldap', port: 389, base_dn: 'ou=people,dc=kurum,dc=gov,dc=tr',
      filter: '(objectClass=inetOrgPerson)', attr_login: 'uid', attr_firstname: 'givenName',
      attr_lastname: 'sn', attr_mail: 'mail'
    )
  end

  def dn(login)
    "uid=#{login},ou=people,dc=kurum,dc=gov,dc=tr"
  end

  def person(login, firstname, lastname, title, department, manager: nil)
    entry = Net::LDAP::Entry.new(dn(login))
    entry[:uid] = login
    entry[:givenName] = firstname
    entry[:sn] = lastname
    entry[:mail] = "#{login}@kurum.gov.tr"
    entry[:title] = title
    entry[:ou] = department
    entry[:manager] = dn(manager) if manager
    entry
  end
end
