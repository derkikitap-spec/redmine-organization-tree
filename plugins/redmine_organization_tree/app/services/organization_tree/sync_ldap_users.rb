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
  class SyncLdapUsers
    Result = Struct.new(:read, :created, :updated, :locked, :warnings, keyword_init: true) do
      def to_s
        "#{read} kişi okundu, #{created} oluşturuldu, #{updated} güncellendi, " \
          "#{locked} kilitlendi, #{warnings.size} uyarı"
      end
    end

    def initialize(ldap_auth_source:, ldap_people_reader: Ldap::PeopleReader.new(ldap_auth_source: ldap_auth_source),
                   now: Time.current)
      @ldap_auth_source = ldap_auth_source
      @ldap_people_reader = ldap_people_reader
      @now = now
    end

    # @return [OrganizationTree::SyncLdapUsers::Result]
    def call
      ldap_people = @ldap_people_reader.people
      @result = Result.new(read: ldap_people.size, created: 0, updated: 0, locked: 0, warnings: [])

      ActiveRecord::Base.transaction do
        redmine_users_by_ldap_dn = ldap_people.to_h { |ldap_person| [ldap_person.dn, find_or_create_user(ldap_person)] }.compact
        write_employees(ldap_people, redmine_users_by_ldap_dn)
        lock_users_missing_from(redmine_users_by_ldap_dn.values)
      end

      log_result
      @result
    rescue Ldap::PeopleReader::Error => e
      LOGGER.error('ldap_unreachable', host: @ldap_auth_source.host, error: e.message)
      raise
    rescue StandardError => e
      LOGGER.error('ldap_sync_failed', error: "#{e.class}: #{e.message}")
      raise
    end

    private

    def find_or_create_user(ldap_person)
      user = User.find_by_login(ldap_person.login)

      if user.nil?
        create_user(ldap_person)
      elsif user.auth_source_id != @ldap_auth_source.id
        # Aynı kullanıcı adıyla yerel (ör. admin) ya da başka kaynaktan bir hesap var: dokunma.
        warn(ldap_person, "Redmine'da aynı kullanıcı adıyla dizine bağlı olmayan bir hesap var, atlandı")
        nil
      else
        update_user(user, ldap_person)
      end
    end

    # Redmine'ın ilk girişte yaptığının aynısı (User.try_to_login!), sadece girişi beklemeden.
    def create_user(ldap_person)
      user = User.new(firstname: ldap_person.firstname, lastname: ldap_person.lastname, mail: ldap_person.mail)
      user.login = ldap_person.login
      user.auth_source_id = @ldap_auth_source.id
      user.language = Setting.default_language

      unless user.save
        warn(ldap_person, "oluşturulamadı: #{user.errors.full_messages.to_sentence}")
        return nil
      end

      @result.created += 1
      user
    end

    def update_user(user, ldap_person)
      user.assign_attributes(firstname: ldap_person.firstname, lastname: ldap_person.lastname, mail: ldap_person.mail)
      # E-posta Redmine'da ayrı tabloda (email_addresses) durur; user.changed? onu görmez.
      return user unless user.changed? || user.email_address&.changed?

      if user.save
        @result.updated += 1
      else
        # Güncellenemese de kişi dizinde var: ağaçta kalır, kilitlenmez.
        warn(ldap_person, "güncellenemedi: #{user.errors.full_messages.to_sentence}")
        user.restore_attributes
      end
      user
    end

    def write_employees(ldap_people, redmine_users_by_ldap_dn)
      ldap_people.each do |ldap_person|
        user = redmine_users_by_ldap_dn[ldap_person.dn] or next

        Employee.find_or_initialize_by(user_id: user.id).update!(
          manager: redmine_users_by_ldap_dn[ldap_person.manager_dn], # amiri dizinde yoksa boş kalır
          dn: ldap_person.dn,
          title: ldap_person.title,
          department: ldap_person.department,
          synced_at: @now
        )
      end

      Employee.where.not(user_id: redmine_users_by_ldap_dn.values.map(&:id)).delete_all
    end

    # Dizinden çıkarılmış (ör. işten ayrılmış) kişi: Redmine'da kilitlenir, verisi silinmez.
    def lock_users_missing_from(present_users)
      User.where(auth_source_id: @ldap_auth_source.id, status: User::STATUS_ACTIVE)
          .where.not(id: present_users.map(&:id))
          .find_each do |user|
        user.lock!
        @result.locked += 1
      end
    end

    def log_result
      @result.warnings.each { |warning| LOGGER.warn('ldap_sync_warning', detail: warning) }
      LOGGER.info('ldap_sync_finished', read: @result.read, created: @result.created, updated: @result.updated,
                                        locked: @result.locked, warnings: @result.warnings.size)
    end

    def warn(ldap_person, message)
      @result.warnings << "#{ldap_person.login}: #{message}"
    end
  end
end
