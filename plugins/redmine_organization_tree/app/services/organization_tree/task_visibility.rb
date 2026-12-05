# frozen_string_literal: true

module OrganizationTree
  # Kim kimin görevlerini görebilir; görev listesi.
  #
  # Kural: kişi kendisinin ve altındaki herkesin (doğrudan ya da dolaylı) görevlerini görür.
  # Üstünün ve aynı seviyedekilerin görevlerini göremez. Redmine admin'i herkesi görür.
  class TaskVisibility
    def self.allowed?(viewer, person)
      viewer == person || viewer.admin? || Employee.reports_to?(person, viewer)
    end

    # Kişiye atanmış açık görevler, bitiş tarihine göre (tarihsizler en sonda).
    # Gizli (is_private) görevler ve kapalı/arşivlenmiş projelerin görevleri gelmez.
    def self.open_tasks_of(person)
      Issue.open
           .where(assigned_to: person, is_private: false)
           .joins(:project).where(projects: { status: Project::STATUS_ACTIVE })
           .includes(:project, :status, :priority, :tracker)
           .order(Arel.sql('issues.due_date ASC NULLS LAST, issues.id'))
    end
  end
end
