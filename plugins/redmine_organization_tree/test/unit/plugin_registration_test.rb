# frozen_string_literal: true

require_relative '../test_helper'

class PluginRegistrationTest < ActiveSupport::TestCase
  def test_plugin_is_registered
    plugin = Redmine::Plugin.find(:redmine_organization_tree)

    assert_equal 'Organization Tree', plugin.name
    assert_equal '0.1.0', plugin.version
  end
end
