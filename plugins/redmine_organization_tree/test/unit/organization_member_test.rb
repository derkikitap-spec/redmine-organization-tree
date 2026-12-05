# frozen_string_literal: true

require_relative '../test_helper'

class OrganizationMemberTest < ActiveSupport::TestCase
  fixtures :users

  def test_links_user_to_manager
    relation = build_relation(user: User.find(3), manager: User.find(2))

    assert relation.save
    assert_equal User.find(2), relation.reload.manager
  end

  def test_top_of_the_tree_has_no_manager
    assert build_relation(user: User.find(2), manager: nil).save
  end

  def test_user_can_have_only_one_relation
    build_relation(user: User.find(3)).save!
    duplicate = build_relation(user: User.find(3))

    assert_not duplicate.valid?
    assert duplicate.errors.added?(:user_id, :taken, value: 3)
  end

  def test_dn_is_required
    relation = build_relation(user: User.find(3), dn: nil)

    assert_not relation.valid?
    assert relation.errors.added?(:dn, :blank)
  end

  private

  def build_relation(user:, manager: nil, dn: 'uid=test,ou=people,dc=kurum,dc=gov,dc=tr')
    OrganizationMember.new(user: user, manager: manager, dn: dn, synced_at: Time.current)
  end
end
