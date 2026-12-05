# frozen_string_literal: true

# Kurumdaki bir çalışan: amiri, unvanı ve birimi.
# Satırları sadece dizin senkronu yazar; elle düzenlenmez.
class Employee < ApplicationRecord
  belongs_to :user
  belongs_to :manager, class_name: 'User', optional: true

  validates :user_id, uniqueness: true
  validates :dn, :synced_at, presence: true

  # Bir kişinin doğrudan astları (ağaçta bir alt kademe), ada göre sıralı.
  # Kilitli (ör. dizinden çıkmış) kullanıcılar gelmez.
  def self.direct_reports_of(manager)
    joins(:user).merge(User.active).includes(:user)
                .where(manager_id: manager.id)
                .order('users.firstname', 'users.lastname')
  end
end
