# frozen_string_literal: true

# Redmine'ın kendi test altyapısını yükler (fixtures, assertion'lar, test DB).
require File.expand_path('../../../test/test_helper', __dir__)

# Testlerde Redmine'ın loguna yazılanları yakalar: blok içinde yazılan log satırlarını döner.
module CaptureRedmineLog
  def capture_redmine_log
    output = StringIO.new
    original = Rails.logger
    Rails.logger = ActiveSupport::Logger.new(output)
    yield
    output.string
  ensure
    Rails.logger = original
  end
end
ActiveSupport.on_load(:active_support_test_case) { include CaptureRedmineLog }
