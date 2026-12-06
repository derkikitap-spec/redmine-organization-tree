# frozen_string_literal: true

# Ana sayfa (/) organizasyon şemasına yönlensin. Redmine bu dosyayı her kod yüklemesinde çalıştırır.
WelcomeController.prepend(RedmineOrganizationTree::WelcomeRedirect)

Redmine::Plugin.register :redmine_organization_tree do
  name 'Organization Tree'
  author 'derkikitap'
  description 'Shows the organization tree from the corporate directory (AD/LDAP) ' \
              'and lets managers see the tasks of the people under them.'
  version '0.1.0'
  url 'https://github.com/derkikitap-spec/redmine-organization-tree'

  requires_redmine version_or_higher: '6.0.0'
  requires_redmine_plugin :redmine_logging, version_or_higher: '0.1.0'   # ortak log eklentisi

  menu :top_menu, :organization_tree, { controller: 'organization_tree', action: 'index' },
       caption: 'Organizasyon', if: proc { User.current.logged? }
end
