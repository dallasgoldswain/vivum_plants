# Sends one notification to the people it's for (D293–D300): an in-app record for each of them
# whose in-app notifications are on, and push to those who want it, after their quiet hours.
# The key names the occurrence, so sending the same thing again does nothing (D298). Email
# goes in the daily digest (Notification::Digest).
class Notification::Dispatch
  def self.call(...) = new(...).call

  def initialize(kind, recipients:, key:, title:, body:, path:, seller: nil, record: nil)
    raise ArgumentError, "unknown notification #{kind}" unless User::NotificationSettings::KINDS.key?(kind)

    @kind, @recipients, @key, @title, @body, @path, @seller, @record = kind, recipients, key, title, body, path, seller, record
  end

  def call
    users = @recipients.uniq.reject(&:deleted?).select { Capabilities.enabled?("notifications.in_app", user: it, seller: @seller) }
    users = users.select { NotificationDelivery.claim(it, "in_app", @key) }
    return [] if users.empty?

    event = VivumNotifier.with(kind: @kind, title: @title, body: @body, path: @path, record: @record).deliver(users)
    notifications = event.notifications.includes(:recipient).index_by(&:recipient)
    NotificationDelivery.where(channel: "in_app", key: @key, user: users).find_each { it.update!(notification: notifications[it.user], state: "sent", sent_at: Time.current) }
    Audit.record("notification.created", target: @record, details: { kind: @kind, key: @key, recipients: users.size })
    users.each { push(it, notifications[it]) }
    notifications.values
  end

  # Owners and managers of a seller (D294); host/packers get no seller notifications.
  def self.seller_team(seller) = User.where(id: seller.memberships.where(role: %w[ owner manager ]).select(:user_id), deleted_at: nil).to_a

  private
    def push(user, notification)
      return unless Capabilities.enabled?("notifications.web_push", user: user, seller: @seller) && user.notify?(@kind, "push") && user.push_subscriptions.exists?

      delivery = NotificationDelivery.claim(user, "push", @key, deliver_at: user.push_time, notification: notification)
      WebPushJob.perform_later(delivery) if delivery&.queued?
    end
end
