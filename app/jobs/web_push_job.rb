# Sends one push delivery to each of the user's browsers (D297, D298). A delivery already sent
# or skipped does nothing, so a retry never pushes twice.
class WebPushJob < ApplicationJob
  queue_as :default

  def perform(delivery)
    delivery.with_lock do
      next unless delivery.queued? || (delivery.held? && !delivery.deliver_at.future?)

      notification = delivery.notification
      subscriptions = delivery.user.push_subscriptions.to_a
      next delivery.finish!("skipped") if notification.nil? || subscriptions.empty? || PushSubscription.vapid.nil?

      payload = { title: notification.title, body: notification.body, path: Rails.application.routes.url_helpers.notification_path(notification) }
      sent = subscriptions.map { it.push(payload) }
      delivery.finish!(sent.any? ? "sent" : "skipped")
    end
  end
end
