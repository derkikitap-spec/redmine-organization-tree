# frozen_string_literal: true

module OrganizationTree
  module Ldap
    # LDAP'taki bir kişi: senkronun ihtiyaç duyduğu alanlar, LDAP kütüphanesinden bağımsız sade bir nesne.
    Person = Struct.new(
      :dn, :login, :firstname, :lastname, :mail, :title, :department, :manager_dn,
      keyword_init: true
    )
  end
end
