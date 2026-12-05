# frozen_string_literal: true

# Kurumdaki bir kişi: amiri, unvanı, birimi.
# Satırları sadece dizin senkronu yazar; elle düzenlenmez.
class OrganizationMember < ApplicationRecord
  belongs_to :user
  belongs_to :manager, class_name: 'User', optional: true

  validates :user_id, uniqueness: true
  validates :dn, :synced_at, presence: true
end
