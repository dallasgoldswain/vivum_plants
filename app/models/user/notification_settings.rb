# A user's notification choices (NT01, D295): each type on or off per channel (only what's
# turned off is stored), the hour the daily digest goes out, and quiet hours when push waits.
# Hours are in the user's own timezone (D117).
module User::NotificationSettings
  extend ActiveSupport::Concern

  Kind = Data.define(:key, :label, :seller)

  KINDS = [
    Kind.new(key: "care_due", label: "Care due today", seller: false),
    Kind.new(key: "request_received", label: "New request from your form", seller: true),
    Kind.new(key: "offer_accepted", label: "Offer accepted", seller: true),
    Kind.new(key: "order_paid", label: "Order paid in full", seller: true),
    Kind.new(key: "holds_expiring", label: "Holds ending within 24 hours", seller: true)
  ].index_by(&:key).freeze
  CHANNELS = { "in_app" => "In the app", "email" => "Email digest", "push" => "Push" }.freeze
  HOURS = (0..23).to_a.freeze

  included do
    validates :digest_hour, :quiet_start_hour, :quiet_end_hour, inclusion: { in: HOURS }
    validate { errors.add(:notification_preferences, "aren't valid") unless notification_preferences.is_a?(Hash) }

    generates_token_for(:digest_unsubscribe) { email_address }
  end

  def notify?(kind, channel) = notification_preferences.dig(kind.to_s, channel.to_s) != false
  def shown_notification_kinds = KINDS.keys.select { notify?(it, "in_app") }
  def unread_notification_count = notifications.unread.joins(:event).where("noticed_events.params->>'kind' IN (?)", shown_notification_kinds).count

  # The grid from the settings form: every type and channel, ticked or not.
  def notification_choices=(choices)
    choices = choices.to_h
    self.notification_preferences = KINDS.keys.to_h do |kind|
      [ kind, CHANNELS.keys.to_h { [ it, choices.dig(kind, it) == "1" ] }.reject { |_, on| on } ]
    end.compact_blank
  end

  def local_time(time = Time.current) = time.in_time_zone(time_zone_or_default)

  def quiet_at?(time = Time.current)
    hour = local_time(time).hour
    return false if quiet_start_hour == quiet_end_hour

    quiet_start_hour < quiet_end_hour ? hour.between?(quiet_start_hour, quiet_end_hour - 1) : (hour >= quiet_start_hour || hour < quiet_end_hour)
  end

  # When push may go: now, or when quiet hours end (D295).
  def push_time(time = Time.current)
    return time unless quiet_at?(time)

    local = local_time(time)
    ends = local.change(hour: quiet_end_hour)
    ends += 1.day if ends <= local
    ends
  end

  def unsubscribe_from_digest!
    self.notification_preferences = notification_preferences.merge(KINDS.keys.to_h { [ it, notification_preferences.fetch(it, {}).merge("email" => false) ] })
    save!
  end
end
