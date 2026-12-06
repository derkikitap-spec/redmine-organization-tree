# frozen_string_literal: true

module OrganizationTree
  module Ldap
    # Kurum dizinindeki (LDAP/AD) kişileri amirleriyle birlikte okur. Dizine hiçbir şey yazmaz.
    #
    # Bağlantı bilgileri Redmine'ın kendi LDAP tanımından (AuthSourceLdap) gelir; böylece
    # giriş ve senkron aynı ayarı kullanır, bilgiler iki yerde tutulmaz.
    class PeopleReader
      # Unvan, birim ve amir için dizindeki nitelik adları.
      # OpenLDAP (inetOrgPerson) varsayılanları; AD'de birim için 'department' kullanılır.
      DEFAULT_ATTRIBUTES = { title: 'title', department: 'ou', manager: 'manager' }.freeze

      class Error < StandardError; end

      def initialize(ldap_auth_source:, attributes: DEFAULT_ATTRIBUTES, connection: nil)
        @ldap_auth_source = ldap_auth_source
        @attributes = DEFAULT_ATTRIBUTES.merge(attributes)
        @connection = connection
      end

      # @return [Array<OrganizationTree::Ldap::Person>]
      def people
        results = connection.search(base: @ldap_auth_source.base_dn, filter: filter,
                                    attributes: requested_attributes, return_result: true)
        raise Error, "LDAP search failed: #{connection.get_operation_result.message}" if results.nil?

        results.filter_map { |entry| to_person(entry) }
      end

      private

      def to_person(entry)
        login = value(entry, @ldap_auth_source.attr_login)
        return if login.blank? # kullanıcı adı olmayan kayıt (ör. servis hesabı) atlanır

        Person.new(
          dn: entry.dn,
          login: login,
          firstname: value(entry, @ldap_auth_source.attr_firstname),
          lastname: value(entry, @ldap_auth_source.attr_lastname),
          mail: value(entry, @ldap_auth_source.attr_mail),
          title: value(entry, @attributes[:title]),
          department: value(entry, @attributes[:department]),
          manager_dn: value(entry, @attributes[:manager]).presence
        )
      end

      def value(entry, attribute)
        AuthSourceLdap.get_attr(entry, attribute)
      end

      def filter
        Net::LDAP::Filter.construct(@ldap_auth_source.filter.presence || '(objectClass=*)')
      end

      def requested_attributes
        ['dn', @ldap_auth_source.attr_login, @ldap_auth_source.attr_firstname, @ldap_auth_source.attr_lastname, @ldap_auth_source.attr_mail,
         *@attributes.values].compact_blank.uniq
      end

      # Redmine'ın giriş için kurduğu bağlantının aynısı (TLS ayarları dahil), servis hesabıyla.
      def connection
        @connection ||= @ldap_auth_source.send(:initialize_ldap_con, @ldap_auth_source.account, @ldap_auth_source.account_password)
      end
    end
  end
end
