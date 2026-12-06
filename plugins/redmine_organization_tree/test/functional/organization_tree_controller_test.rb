# frozen_string_literal: true

require_relative '../test_helper'

class OrganizationTreeControllerTest < Redmine::ControllerTest
  tests OrganizationTreeController
  fixtures :users, :email_addresses, :projects, :members, :member_roles, :roles, :trackers,
           :projects_trackers, :enabled_modules, :issue_statuses, :enumerations, :issues

  # John (2) → Dave (3) → Some (7)
  def setup
    employee(2, manager: nil, title: 'Genel Müdür')
    employee(3, manager: 2, title: 'Şube Müdürü')
    employee(7, manager: 3, title: 'Uzman')
  end

  def test_page_shows_my_manager_without_tasks
    @request.session[:user_id] = 3   # Dave: amiri John
    get :index

    assert_response :success
    assert_select '.org-chart > ul > li > .org-node-manager-only .org-name', text: 'John Smith'
    assert_select '.org-node-manager-only[data-tasks-url]', count: 0   # amirin görevleri istenemez
    assert_select '.org-chart ul ul > li > .org-node .org-name', text: 'Dave Lopper'
  end

  def test_page_shows_me_and_my_direct_reports_only
    @request.session[:user_id] = 2
    get :index

    assert_response :success
    assert_select '.org-node-manager-only', count: 0   # John'un amiri yok
    assert_select '.org-chart > ul > li > .org-node .org-name', text: 'John Smith'
    assert_select '.org-chart ul ul .org-name', text: 'Dave Lopper'
    assert_select '.org-chart ul ul li', count: 1 # Some (Dave'in astı) ilk açılışta gelmez
    assert_select '.org-chart ul ul .org-toggle', count: 1 # Dave'in astı var, açma butonu çıkar
  end

  def test_direct_reports_returns_one_level_down
    @request.session[:user_id] = 2
    get :direct_reports, params: { id: 3 }, xhr: true

    assert_response :success
    assert_select '.org-name', text: 'Some One'
  end

  def test_person_without_reports_returns_nothing
    @request.session[:user_id] = 2
    get :direct_reports, params: { id: 7 }, xhr: true

    assert_response :success
    assert_empty response.body.strip
  end

  def test_unknown_person_returns_404
    @request.session[:user_id] = 2
    get :direct_reports, params: { id: 999 }, xhr: true

    assert_response :not_found
  end

  def test_manager_sees_report_tasks
    Issue.generate!(project_id: 1, assigned_to: User.find(3), subject: 'Dave görevi')
    @request.session[:user_id] = 2
    get :tasks, params: { id: 3 }, xhr: true

    assert_response :success
    assert_select 'td.subject', text: 'Dave görevi'
    assert_select '.organization-tree-person-info td', text: 'Şube Müdürü'   # unvan
    assert_select '.organization-tree-person-info td', text: 'John Smith'    # amiri
  end

  def test_employee_cannot_see_manager_tasks
    @request.session[:user_id] = 3
    log = capture_redmine_log { get :tasks, params: { id: 2 }, xhr: true }

    assert_response :not_found
    assert_includes log, '[redmine_organization_tree] level=warn event=task_view_denied viewer=dlopper person=jsmith'
  end

  def test_anonymous_user_is_sent_to_login
    get :index

    assert_response :redirect
  end

  private

  def employee(user_id, manager:, title:)
    Employee.create!(user_id: user_id, manager_id: manager, title: title,
                     dn: "uid=user#{user_id}", synced_at: Time.current)
  end
end
