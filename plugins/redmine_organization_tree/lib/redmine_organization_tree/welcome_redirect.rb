# frozen_string_literal: true

module RedmineOrganizationTree
  # Redmine'ın ana sayfası (/) açılınca organizasyon şemasına yönlendirir.
  # Sadece giriş yapmış ve kurum dizininde kaydı olan kullanıcılar için; diğerleri (ör. yerel admin)
  # Redmine'ın kendi ana sayfasını görür. Redmine'ın koduna dokunulmaz, WelcomeController'a eklenti içinden eklenir.
  module WelcomeRedirect
    def self.prepended(base)
      base.before_action :redirect_to_organization_tree, only: :index
    end

    private

    def redirect_to_organization_tree
      return unless User.current.logged? && Employee.exists?(user_id: User.current.id)

      redirect_to organization_tree_path
    end
  end
end
