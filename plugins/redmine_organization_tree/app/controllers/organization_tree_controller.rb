# frozen_string_literal: true

# Organizasyon ağacı sayfası. Ağaç kademe kademe yüklenir:
# sayfa giriş yapan kişi ve doğrudan astlarıyla açılır, bir kişiye tıklanınca onun astları istenir.
class OrganizationTreeController < ApplicationController
  before_action :require_login

  # GET /organization_tree
  # Şema: bir üstteki amir (sadece adı ve unvanı) → giriş yapan kişi → doğrudan astları.
  def index
    @me = Employee.includes(:user).find_by(user: User.current)
    @my_manager = Employee.manager_of(@me)
    @direct_reports = Employee.direct_reports_of(User.current)
  end

  # GET /organization_tree/employees/:id/direct_reports
  # Bir kişinin doğrudan astları; sayfaya eklenecek HTML parça döner.
  def direct_reports
    manager = User.find(params[:id])
    render partial: 'employees', locals: { employees: Employee.direct_reports_of(manager) }
  rescue ActiveRecord::RecordNotFound
    render_404
  end

  # GET /organization_tree/employees/:id/tasks
  # Bir kişinin açık görevleri. Sadece kendisi ve üstündekiler görebilir; diğerlerine 404
  # (kişinin varlığı da sızdırılmaz).
  def tasks
    person = User.find(params[:id])
    unless OrganizationTree::TaskVisibility.allowed?(User.current, person)
      OrganizationTree::LOGGER.warn('task_view_denied', viewer: User.current.login, person: person.login)
      return render_404
    end

    OrganizationTree::LOGGER.info('task_view_allowed', viewer: User.current.login, person: person.login)
    render partial: 'tasks', locals: { person: person,
                                       person_employee_record: Employee.includes(:manager).find_by(user: person),
                                       tasks: OrganizationTree::TaskVisibility.open_tasks_of(person) }
  rescue ActiveRecord::RecordNotFound
    render_404
  end
end
