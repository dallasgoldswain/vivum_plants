# Every 15 minutes: for each user whose digest hour has come today in their timezone, the care
# summary in the app and by push, and the email digest (D294, D296). Deliveries are claimed by
# date, so later runs that day, or a retry, send nothing more (D298).
class NotificationDigestJob < ApplicationJob
  queue_as :default

  def perform(now = Time.current)
    User.where(deleted_at: nil).find_each do |user|
      local = user.local_time(now)
      next if local.hour < user.digest_hour

      Time.use_zone(user.time_zone_or_default) do
        care_summary(user, local.to_date)
        email(user, local.to_date)
      end
    end
  end

  private
    def care_summary(user, date)
      return unless Capabilities.enabled?("care.reminders", user: user)
      return if NotificationDelivery.claimed?(user, "in_app", "care:#{date}")

      tasks = user.care_tasks.visible_on(date).where(due_on: ..date)
      count, overdue = tasks.count, tasks.where(due_on: ...date).count
      return if count.zero?

      Notification::Dispatch.call("care_due", recipients: [ user ], key: "care:#{date}", title: "#{count} care #{'task'.pluralize(count)} due today",
                                              body: overdue.positive? ? "#{overdue} overdue. Open Today to see them." : "Open Today to see them.", path: Rails.application.routes.url_helpers.root_path)
    end

    def email(user, date)
      return unless Capabilities.enabled?("notifications.email_digest", user: user) && user.email_verified?
      return if NotificationDelivery.claimed?(user, "email", "digest:#{date}")

      digest = Notification::Digest.new(user, date)
      return if digest.empty?

      delivery = NotificationDelivery.claim(user, "email", "digest:#{date}")
      return unless delivery

      DigestMailer.daily(user, date).deliver_later
      delivery.finish!("sent")
    end
end
