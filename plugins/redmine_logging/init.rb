# frozen_string_literal: true

# Ortak log eklentisi: Redmine eklentilerinin tek satırla, aynı biçimde log yazması için.
# .NET'teki ortak bir class library gibi; başka eklentiler "requires_redmine_plugin :redmine_logging" ile kullanır.
Redmine::Plugin.register :redmine_logging do
  name 'Redmine Logging'
  author 'derkikitap'
  description 'Shared structured logging for Redmine plugins: one line per event, the same format everywhere.'
  version '0.1.0'
  url 'https://github.com/derkikitap-spec/redmine-organization-tree'

  requires_redmine version_or_higher: '6.0.0'
end
