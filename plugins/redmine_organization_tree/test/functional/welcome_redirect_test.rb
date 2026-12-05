# frozen_string_literal: true

require_relative '../test_helper'

class WelcomeRedirectTest < Redmine::ControllerTest
  tests WelcomeController
  fixtures :users, :email_addresses, :news, :projects

  def test_directory_user_is_sent_to_organization_chart
    Employee.create!(user_id: 2, dn: 'uid=jsmith', synced_at: Time.current)
    @request.session[:user_id] = 2
    get :index

    assert_redirected_to '/organization_tree'
  end

  def test_user_outside_directory_sees_redmine_home
    @request.session[:user_id] = 1 # yerel admin
    get :index

    assert_response :success
  end
end
