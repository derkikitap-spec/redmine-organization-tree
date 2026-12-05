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

  def test_page_shows_me_and_my_direct_reports_only
    @request.session[:user_id] = 2
    get :index

    assert_response :success
    assert_select 'p strong', text: 'John Smith'
    assert_select '.organization-tree li strong', text: 'Dave Lopper'
    assert_select '.organization-tree li', count: 1 # Some (Dave'in astı) ilk açılışta gelmez
  end

  def test_direct_reports_returns_one_level_down
    @request.session[:user_id] = 2
    get :direct_reports, params: { id: 3 }, xhr: true

    assert_response :success
    assert_select 'li strong', text: 'Some One'
  end

  def test_person_without_reports_shows_empty_message
    @request.session[:user_id] = 2
    get :direct_reports, params: { id: 7 }, xhr: true

    assert_select '.organization-tree-empty'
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
  end

  def test_employee_cannot_see_manager_tasks
    @request.session[:user_id] = 3
    get :tasks, params: { id: 2 }, xhr: true

    assert_response :not_found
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
