# Tells operators about new errors (D312), at most once an hour (ErrorEvent.notify_operators!).
class ErrorMailer < ApplicationMailer
  def new_errors(ids, recipients)
    @errors = ErrorEvent.where(id: ids).order(:first_seen_at)
    mail to: recipients, subject: "VIVUM Plants: #{@errors.size} new #{'error'.pluralize(@errors.size)}"
  end
end
