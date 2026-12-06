# frozen_string_literal: true

require_relative '../test_helper'

class RedmineLoggingLoggerTest < ActiveSupport::TestCase
  def setup
    @logger = RedmineLogging::Logger.new(source: 'test_plugin')
  end

  def test_line_has_source_level_event_and_details
    assert_equal '[test_plugin] level=warn event=task_view_denied viewer=ali.kurt person=mehmet.demir',
                 @logger.line(:warn, 'task_view_denied', viewer: 'ali.kurt', person: 'mehmet.demir')
  end

  def test_values_with_spaces_are_quoted
    assert_equal '[test_plugin] level=error event=ldap_unreachable error="connection timed out"',
                 @logger.line(:error, 'ldap_unreachable', error: 'connection timed out')
  end

  def test_writes_to_redmine_log_with_the_same_level
    written = capture_rails_log { @logger.warn('something_happened', count: 3) }

    assert_includes written, 'WARN'
    assert_includes written, '[test_plugin] level=warn event=something_happened count=3'
  end

  private

  def capture_rails_log
    output = StringIO.new
    original = Rails.logger
    Rails.logger = ActiveSupport::Logger.new(output)
    Rails.logger.formatter = proc { |severity, _time, _program, message| "#{severity} #{message}\n" }
    yield
    output.string
  ensure
    Rails.logger = original
  end
end
