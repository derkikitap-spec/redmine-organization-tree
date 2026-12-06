# frozen_string_literal: true

module RedmineLogging
  # Eklentilerin ortak log sınıfı. .NET'teki ILogger<T> gibi: her eklenti kendi adıyla bir tane oluşturur,
  # sonra tek satırla log yazar:
  #
  #   LOGGER = RedmineLogging::Logger.new(source: 'redmine_organization_tree')
  #   LOGGER.warn('task_view_denied', viewer: 'ali.kurt', person: 'mehmet.demir')
  #
  # Ürettiği satır (hepsi aynı biçimde, aranması ve filtrelenmesi kolay):
  #   [redmine_organization_tree] level=warn event=task_view_denied viewer=ali.kurt person=mehmet.demir
  #
  # Satırı Redmine'ın kendi logger'ına (Rails.logger) yazar. Logun nereye gittiğini (dosya, ekran, log sistemi)
  # bu sınıf bilmez; ortamın ayarıdır.
  class Logger
    def initialize(source:)
      @source = source
    end

    def info(event, **details)
      write(:info, event, details)
    end

    def warn(event, **details)
      write(:warn, event, details)
    end

    def error(event, **details)
      write(:error, event, details)
    end

    # Bir log satırının metni (test edilebilsin diye ayrı).
    def line(level, event, details)
      fields = { level: level, event: event }.merge(details)
      "[#{@source}] " + fields.map { |name, value| "#{name}=#{format_value(value)}" }.join(' ')
    end

    private

    def write(level, event, details)
      Rails.logger.public_send(level, line(level, event, details))
    end

    # Boşluk, tırnak ya da "=" içeren değerler tırnak içine alınır: satır bölünmeden okunabilsin.
    def format_value(value)
      text = value.to_s
      text.match?(/[\s"=]/) ? text.inspect : text
    end
  end
end
