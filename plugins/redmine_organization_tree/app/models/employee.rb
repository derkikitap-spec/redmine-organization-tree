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
  # Her satırda reports_count da gelir (o kişinin kaç astı var): şemada açma butonu sadece astı olana çıkar.
  def self.direct_reports_of(manager)
    joins(:user).merge(User.active).preload(:user)
                .where(manager_id: manager.id)
                .select('employees.*',
                        '(SELECT COUNT(*) FROM employees r WHERE r.manager_id = employees.user_id) AS reports_count')
                .order('users.firstname', 'users.lastname')
  end

  # Bir çalışanın bir üstündeki amir (Employee kaydı, kullanıcısıyla). Amiri yoksa ya da amir kilitliyse nil.
  def self.manager_of(employee)
    return nil if employee&.manager_id.nil?

    joins(:user).merge(User.active).preload(:user).find_by(user_id: employee.manager_id)
  end

  # employee, manager'ın altında mı (doğrudan ya da dolaylı)?
  # Tek sorgu: employee'den başlayıp amir zincirini yukarı doğru çıkarır, zincirde manager var mı bakar.
  # UNION tekrar eden satırı atar; veride döngü olsa da (A'nın amiri B, B'nin amiri A) sorgu biter.
  def self.reports_to?(employee, manager)
    sql = <<~SQL.squish
      WITH RECURSIVE managers_above(user_id) AS (
        SELECT manager_id FROM employees WHERE user_id = :employee_id
        UNION
        SELECT e.manager_id FROM employees e JOIN managers_above m ON e.user_id = m.user_id
      )
      SELECT 1 FROM managers_above WHERE user_id = :manager_id LIMIT 1
    SQL
    connection.select_value(sanitize_sql([sql, { employee_id: employee.id, manager_id: manager.id }])).present?
  end
end
