# frozen_string_literal: true

# Eklentinin servisleri bu namespace altında.
module OrganizationTree
  # Redmine'daki LDAP tanımının adı; senkron bu tanımı kullanır.
  LDAP_AUTH_SOURCE_NAME = 'Kurum dizini'

  # Eklentinin log yazıcısı (ortak redmine_logging eklentisinden). Kullanım:
  #   OrganizationTree::LOGGER.warn('task_view_denied', viewer: 'ali.kurt', person: 'mehmet.demir')
  LOGGER = RedmineLogging::Logger.new(source: 'redmine_organization_tree')
end
