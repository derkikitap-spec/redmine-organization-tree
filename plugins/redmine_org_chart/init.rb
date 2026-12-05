# frozen_string_literal: true

Redmine::Plugin.register :redmine_org_chart do
  name 'Org Chart'
  author 'derkikitap'
  description 'Shows the organization hierarchy from the corporate directory (AD/LDAP) ' \
              'and lets managers see the issues of their reports.'
  version '0.1.0'
  url 'https://github.com/derkikitap-spec/redmine-org-chart'

  requires_redmine version_or_higher: '6.0.0'
end
