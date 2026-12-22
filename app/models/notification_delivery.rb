# One notification on one channel to one user (NT02, D298). The key names the occurrence, such
# as "digest:2026-12-12" or "offer_accepted:42", and is unique per user and channel, so a
# retried job or a second run sends nothing more. Push held for quiet hours waits as "held".
class NotificationDelivery < ApplicationRecord
  STATES = %w[ queued held sent skipped ].freeze

  belongs_to :user
  belongs_to :notification, class_name: "Noticed::Notification", optional: true

  enum :state, STATES.index_by(&:itself), validate: true
  validates :channel, inclusion: { in: User::NotificationSettings::CHANNELS.keys }

  # The delivery for this occurrence, or nil when it already exists. The savepoint keeps a
  # refused duplicate from aborting the caller's transaction, such as an order's payment.
  def self.claim(user, channel, key, deliver_at: Time.current, notification: nil)
    transaction(requires_new: true) do
      create!(user: user, channel: channel, key: key, notification: notification, deliver_at: deliver_at, state: deliver_at.future? ? "held" : "queued")
    end
  rescue ActiveRecord::RecordNotUnique
    nil
  end

  def self.claimed?(user, channel, key) = exists?(user: user, channel: channel, key: key)

  def self.release_held!
    held.where(deliver_at: ..Time.current).find_each { WebPushJob.perform_later(it) }
  end

  def self.purge_old!(before: 90.days.ago)
    where(created_at: ...before).delete_all
  end

  def finish!(state) = update!(state: state, sent_at: (Time.current if state == "sent"))
end
