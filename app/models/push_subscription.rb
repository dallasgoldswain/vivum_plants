# One browser's web push subscription (D297): the endpoint and keys the browser gave us. VIVUM
# sends with its own VAPID keys from credentials; a browser that reports the subscription gone
# loses it.
class PushSubscription < ApplicationRecord
  belongs_to :user

  validates :endpoint, presence: true, length: { maximum: 1000 }, format: { with: %r{\Ahttps://\S+\z}, message: "must be https" }
  validates :p256dh_key, :auth_key, presence: true, length: { maximum: 200 }
  validates :user_agent, length: { maximum: 250 }

  normalizes :user_agent, with: ->(value) { value.to_s.first(250).presence }

  # Tests swap these for fakes; production reads credentials and sends with the web-push gem.
  cattr_accessor :vapid_keys
  cattr_accessor :sender, default: ->(**message) { WebPush.payload_send(**message) }

  def self.vapid
    keys = vapid_keys || Rails.application.credentials.web_push
    { subject: "mailto:#{keys[:subject] || 'hello@vivumlabs.co.za'}", public_key: keys[:public_key], private_key: keys[:private_key] } if keys&.dig(:public_key) && keys[:private_key]
  end

  def self.public_key = vapid&.dig(:public_key)

  # Sends one payload; false when the browser says this subscription has gone.
  def push(payload)
    sender.call(message: payload.to_json, endpoint: endpoint, p256dh: p256dh_key, auth: auth_key, vapid: self.class.vapid, ttl: 24.hours.to_i, urgency: "normal")
    touch(:last_sent_at)
    true
  rescue WebPush::ExpiredSubscription, WebPush::InvalidSubscription
    destroy!
    false
  end

  def device_label = user_agent.to_s[/(Firefox|Edg|Chrome|Safari)/, 1]&.then { it == "Edg" ? "Edge" : it } || "Browser"
end
