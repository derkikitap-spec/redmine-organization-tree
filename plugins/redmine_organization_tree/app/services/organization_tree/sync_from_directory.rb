# frozen_string_literal: true

module OrganizationTree
  # Dizindeki (LDAP/AD) kişileri Redmine'a senkronlar:
  #   1. Dizinde olup Redmine'da olmayan kişiyi oluşturur (hiç giriş yapmamış kişiler de ağaçta görünsün).
  #   2. Var olan kişinin adını ve e-postasını dizine göre günceller.
  #   3. employees tablosunu (amiri, unvanı, birimi) yeniden yazar.
  #   4. Bu dizinden gelip artık dizinde olmayan kişiyi kilitler (silmez) ve ağaçtan çıkarır.
  #
  # Hepsi tek transaction'da yapılır: senkron yarıda kalırsa hiçbir şey değişmez.
  # Gerçek kaynak dizindir; bu sınıf dizine hiçbir şey yazmaz.
  class SyncFromDirectory
    Result = Struct.new(:read, :created, :updated, :locked, :warnings, keyword_init: true) do
      def to_s
        "#{read} kişi okundu, #{created} oluşturuldu, #{updated} güncellendi, " \
          "#{locked} kilitlendi, #{warnings.size} uyarı"
      end
    end

    def initialize(auth_source:, directory: Ldap::PeopleReader.new(auth_source: auth_source), now: Time.current)
      @source = auth_source
      @directory = directory
      @now = now
    end

    # @return [OrganizationTree::SyncFromDirectory::Result]
    def call
      people = @directory.people
      @result = Result.new(read: people.size, created: 0, updated: 0, locked: 0, warnings: [])

      ActiveRecord::Base.transaction do
        users_by_dn = people.to_h { |person| [person.dn, find_or_create_user(person)] }.compact
        write_employees(people, users_by_dn)
        lock_users_missing_from(users_by_dn.values)
      end

      @result
    end

    private

    def find_or_create_user(person)
      user = User.find_by_login(person.login)

      if user.nil?
        create_user(person)
      elsif user.auth_source_id != @source.id
        # Aynı kullanıcı adıyla yerel (ör. admin) ya da başka kaynaktan bir hesap var: dokunma.
        warn(person, "Redmine'da aynı kullanıcı adıyla dizine bağlı olmayan bir hesap var, atlandı")
        nil
      else
        update_user(user, person)
      end
    end

    # Redmine'ın ilk girişte yaptığının aynısı (User.try_to_login!), sadece girişi beklemeden.
    def create_user(person)
      user = User.new(firstname: person.firstname, lastname: person.lastname, mail: person.mail)
      user.login = person.login
      user.auth_source_id = @source.id
      user.language = Setting.default_language

      unless user.save
        warn(person, "oluşturulamadı: #{user.errors.full_messages.to_sentence}")
        return nil
      end

      @result.created += 1
      user
    end

    def update_user(user, person)
      user.assign_attributes(firstname: person.firstname, lastname: person.lastname, mail: person.mail)
      # E-posta Redmine'da ayrı tabloda (email_addresses) durur; user.changed? onu görmez.
      return user unless user.changed? || user.email_address&.changed?

      if user.save
        @result.updated += 1
      else
        # Güncellenemese de kişi dizinde var: ağaçta kalır, kilitlenmez.
        warn(person, "güncellenemedi: #{user.errors.full_messages.to_sentence}")
        user.restore_attributes
      end
      user
    end

    def write_employees(people, users_by_dn)
      people.each do |person|
        user = users_by_dn[person.dn] or next

        Employee.find_or_initialize_by(user_id: user.id).update!(
          manager: users_by_dn[person.manager_dn], # amiri dizinde yoksa boş kalır
          dn: person.dn,
          title: person.title,
          department: person.department,
          synced_at: @now
        )
      end

      Employee.where.not(user_id: users_by_dn.values.map(&:id)).delete_all
    end

    # Dizinden çıkarılmış (ör. işten ayrılmış) kişi: Redmine'da kilitlenir, verisi silinmez.
    def lock_users_missing_from(present_users)
      User.where(auth_source_id: @source.id, status: User::STATUS_ACTIVE)
          .where.not(id: present_users.map(&:id))
          .find_each do |user|
        user.lock!
        @result.locked += 1
      end
    end

    def warn(person, message)
      @result.warnings << "#{person.login}: #{message}"
    end
  end
end
