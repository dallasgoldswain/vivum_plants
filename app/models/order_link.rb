# The buyer's link to their order (WB01, D259–D262): a random token kept encrypted, with a
# digest to look it up, so the seller can copy the same link again until it's revoked. It
# opens only that order's page and receipt, and works while the order is open and for 90
# days after it's shipped, collected or cancelled.
class OrderLink < ApplicationRecord
  KEEP_FOR = 90.days

  belongs_to :order
  belongs_to :created_by, class_name: "User", optional: true
  belongs_to :revoked_by, class_name: "User", optional: true

  encrypts :token

  scope :active, -> { where(revoked_at: nil) }

  def self.issue!(order, by:)
    token = SecureRandom.urlsafe_base64(32)
    link = create!(order: order, token: token, token_digest: digest(token), created_by: by)
    Audit.record("order.buyer_link_created", actor: by, target: order)
    link
  end

  def self.find_by_token(token) = find_by(token_digest: digest(token.to_s))
  def self.digest(token) = OpenSSL::Digest::SHA256.hexdigest(token)

  def revoked? = revoked_at.present?

  def usable?
    return false if revoked?

    ended_at = order.fulfilled_at || order.cancelled_at
    order.open? || (ended_at.present? && ended_at > KEEP_FOR.ago)
  end

  def revoke!(by:)
    update!(revoked_at: Time.current, revoked_by: by)
    Audit.record("order.buyer_link_revoked", actor: by, target: order)
  end
end
