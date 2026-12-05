# frozen_string_literal: true

# Kurumdaki çalışanlar: her Redmine kullanıcısının amiri, unvanı ve birimi.
# Veri kurum dizininden (LDAP/AD) senkronlanır; gerçek kaynak dizindir, bu tablo onun kopyasıdır.
# Her kullanıcı için en fazla bir satır (bir kişinin tek amiri olur).
class CreateEmployees < ActiveRecord::Migration[7.2]
  def change
    create_table :employees do |t|
      t.references :user, null: false, index: { unique: true },
                          foreign_key: { on_delete: :cascade }
      t.references :manager, null: true, # en üstteki kişinin amiri yok
                             foreign_key: { to_table: :users, on_delete: :nullify }
      t.string :dn, null: false          # dizindeki tam adres, ör. uid=ayse.yilmaz,ou=people,...
      t.string :title                    # unvan (dizindeki title)
      t.string :department               # birim (dizindeki ou)
      t.datetime :synced_at, null: false # son senkron zamanı
      t.timestamps
    end
  end
end
