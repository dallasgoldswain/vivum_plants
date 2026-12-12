# Every 10 minutes in production: emails operators about new errors, at most hourly (D312).
class ErrorDigestJob < ApplicationJob
  queue_as :default

  def perform = ErrorEvent.notify_operators!
end
