# A signed-in browser. It ends after 30 days without use (D318), whatever the cookie says.
class Session < ApplicationRecord
  IDLE_LIMIT = 30.days

  belongs_to :user
  belongs_to :seller, optional: true

  scope :live, -> { where(updated_at: IDLE_LIMIT.ago..) }

  # Finds a session still in use from the cookie's id and notes the visit, at most daily.
  def self.resume(id)
    live.find_by(id: id)&.tap { |session| session.touch if session.updated_at < 1.day.ago } if id
  end

  def self.purge_idle! = where(updated_at: ...IDLE_LIMIT.ago).delete_all

  # The membership this session acts under, looked up fresh on each request so
  # removed members lose access immediately. Falls back to the user's only
  # membership when no seller has been chosen.
  def membership
    if seller_id
      user.memberships.find_by(seller_id: seller_id)
    else
      memberships = user.memberships.limit(2).to_a
      memberships.first if memberships.one?
    end
  end
end
