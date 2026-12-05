# frozen_string_literal: true

# Kurumdaki bir çalışan: amiri, unvanı ve birimi.
# Satırları sadece dizin senkronu yazar; elle düzenlenmez.
class Employee < ApplicationRecord
  belongs_to :user
  belongs_to :manager, class_name: 'User', optional: true

  validates :user_id, uniqueness: true
  validates :dn, :synced_at, presence: true
end
