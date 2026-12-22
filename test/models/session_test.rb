require "test_helper"

class SessionTest < ActiveSupport::TestCase
  test "defaults to the user's only membership" do
    session = users(:packer).sessions.create!
    assert_equal memberships(:fern_packer), session.membership
  end

  test "has no membership by default when the user belongs to several sellers" do
    assert_nil users(:manager).sessions.create!.membership
  end

  test "removing a member revokes access on the next lookup" do
    session = users(:packer).sessions.create!(seller: sellers(:fern_and_frond))
    memberships(:fern_packer).destroy

    assert_nil session.membership
  end

  test "a session ends after 30 days without use, and visits keep it going (D318)" do
    session = users(:packer).sessions.create!

    travel 29.days do
      assert_equal session, Session.resume(session.id)
    end
    travel 58.days do
      assert_equal session, Session.resume(session.id)
    end
    travel 89.days do
      assert_nil Session.resume(session.id)
      Session.purge_idle!
      assert_not Session.exists?(session.id)
    end
  end

  test "a visit is noted at most once a day" do
    session = users(:packer).sessions.create!

    travel(2.hours) { assert_no_changes(-> { session.reload.updated_at }) { Session.resume(session.id) } }
    assert_nil Session.resume(nil)
  end
end
