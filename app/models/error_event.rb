# One distinct error seen in this app (D312), recorded by ErrorEvent::Subscriber from Rails'
# error reporter: the class and the app line it was raised at make the fingerprint, so a
# repeat only bumps the count and last-seen time. Context is filtered like the logs and the
# audit log, and messages are cut short, so personal data stays out as far as possible.
class ErrorEvent < ApplicationRecord
  KEEP_FOR = 90.days
  EMAIL_EVERY = 1.hour
  MESSAGE_LIMIT = 500

  scope :unnotified, -> { where(notified_at: nil) }

  def self.record(error, context: {}, source: nil, now: Time.current)
    location = app_line(error)
    fingerprint = Digest::SHA256.hexdigest([ error.class.name, location || error.message.to_s.first(100) ].join("|"))
    attributes = { error_class: error.class.name, message: scrub(error.message), location: location, source: source.to_s.first(100).presence,
                   context: filter(context), backtrace: Array(error.backtrace).first(30).join("\n"), last_seen_at: now }
    upsert(attributes.merge(fingerprint: fingerprint, first_seen_at: now, occurrences: 1, created_at: now, updated_at: now),
           unique_by: :fingerprint,
           on_duplicate: Arel.sql("occurrences = error_events.occurrences + 1, last_seen_at = EXCLUDED.last_seen_at, message = EXCLUDED.message, " \
                                  "context = EXCLUDED.context, backtrace = EXCLUDED.backtrace, updated_at = EXCLUDED.updated_at"))
  end

  # Emails operators about errors they haven't been told about, at most once an hour.
  def self.notify_operators!(now: Time.current)
    pending = unnotified.order(:first_seen_at).to_a
    return if pending.empty?
    return if where(notified_at: (now - EMAIL_EVERY)..).exists?

    recipients = User.where(platform_operator: true, deleted_at: nil).pluck(:email_address)
    ErrorMailer.new_errors(pending.map(&:id), recipients).deliver_later if recipients.any?
    where(id: pending.map(&:id)).update_all(notified_at: now)
  end

  def self.purge_old!(before: KEEP_FOR.ago) = where(last_seen_at: ...before).delete_all

  # The first line of our own code it passed through, or else the first line at all.
  def self.app_line(error)
    lines = Array(error.backtrace)
    line = lines.find { it.start_with?(Rails.root.join("app").to_s, Rails.root.join("lib").to_s) } || lines.first
    line&.delete_prefix("#{Rails.root}/")&.sub(/:in .*/, "")
  end

  def self.scrub(message) = message.to_s.gsub(/[\w.+-]+@[\w-]+\.[\w.-]+/, "[email]").gsub(/\+?\d[\d ]{7,}\d/, "[number]").first(MESSAGE_LIMIT)

  def self.filter(context)
    plain = context.to_h.transform_values { it.is_a?(ActiveRecord::Base) ? it : (it.is_a?(String) ? scrub(it) : it) }
    plain = plain.transform_values { it.is_a?(ActiveRecord::Base) ? "#{it.class.name}##{it.id}" : it }
    ActiveSupport::ParameterFilter.new(Rails.application.config.filter_parameters + Audit::SECRET_PATTERNS).filter(plain.deep_stringify_keys)
  rescue StandardError
    {}
  end

  # Subscribed to Rails.error in config/initializers/error_events.rb.
  class Subscriber
    def report(error, handled:, severity:, context:, source: nil)
      return if handled && severity != :error

      ErrorEvent.record(error, context: context, source: source)
    rescue StandardError => failure
      Rails.logger.error("ErrorEvent could not record #{error.class}: #{failure.class}")
    end
  end
end
