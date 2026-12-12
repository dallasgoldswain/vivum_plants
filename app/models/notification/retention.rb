# Notifications and their deliveries are kept for 90 days (D299).
module Notification::Retention
  KEEP_FOR = 90.days

  def self.purge!(before: KEEP_FOR.ago)
    NotificationDelivery.purge_old!(before: before)
    Noticed::Notification.where(created_at: ...before).delete_all
    Noticed::Event.where.missing(:notifications).where(created_at: ...before).delete_all
  end
end
