# frozen_string_literal: true

require_relative '../test_helper'

class TaskVisibilityTest < ActiveSupport::TestCase
  fixtures :users, :email_addresses, :projects, :members, :member_roles, :roles, :trackers,
           :projects_trackers, :enabled_modules, :issue_statuses, :enumerations, :issues

  # Test kurumu (Redmine'ın hazır test kullanıcılarıyla):
  #
  #   John (2)
  #   ├── Dave (3)
  #   │   └── Some (7)
  #   └── Robert (4)
  #
  #   Hatalı veri: User 8'in amiri User 9, User 9'un amiri User 8 (döngü)
  def setup
    employee(2, manager: nil)
    employee(3, manager: 2)
    employee(4, manager: 2)
    employee(7, manager: 3)
    employee(8, manager: 9)
    employee(9, manager: 8)
  end

  def test_sees_own_tasks
    assert allowed?(viewer: 3, person: 3)
  end

  def test_manager_sees_direct_report
    assert allowed?(viewer: 2, person: 3)
  end

  def test_manager_sees_indirect_report
    assert allowed?(viewer: 2, person: 7)
  end

  def test_employee_does_not_see_manager
    assert_not allowed?(viewer: 3, person: 2)
  end

  def test_peers_do_not_see_each_other
    assert_not allowed?(viewer: 3, person: 4)
  end

  def test_admin_sees_everyone
    assert allowed?(viewer: 1, person: 7)
  end

  def test_cycle_in_directory_data_does_not_hang
    assert_not allowed?(viewer: 2, person: 8)
  end

  def test_open_tasks_skip_private_and_closed_tasks
    dave = User.find(3)
    Issue.where(assigned_to: dave).delete_all
    visible = Issue.generate!(project_id: 1, assigned_to: dave, subject: 'Açık görev')
    Issue.generate!(project_id: 1, assigned_to: dave, is_private: true)
    Issue.generate!(project_id: 1, assigned_to: dave, status_id: 5) # kapalı

    assert_equal [visible], OrganizationTree::TaskVisibility.open_tasks_of(dave).to_a
  end

  private

  def allowed?(viewer:, person:)
    OrganizationTree::TaskVisibility.allowed?(User.find(viewer), User.find(person))
  end

  def employee(user_id, manager:)
    Employee.create!(user_id: user_id, manager_id: manager, dn: "uid=user#{user_id}", synced_at: Time.current)
  end
end
