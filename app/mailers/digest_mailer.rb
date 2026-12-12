# The daily email digest (NT04, D296), with a one-click unsubscribe that works signed out.
class DigestMailer < ApplicationMailer
  helper :care, :maintenance

  def daily(user, date)
    @digest = Notification::Digest.new(user, date)
    @unsubscribe_url = digest_unsubscribe_url(user.generate_token_for(:digest_unsubscribe))
    headers["List-Unsubscribe"] = "<#{@unsubscribe_url}>"
    headers["List-Unsubscribe-Post"] = "List-Unsubscribe=One-Click"
    mail to: user.email_address, subject: subject_for(@digest)
  end

  private
    def subject_for(digest)
      parts = []
      parts << "#{digest.care_tasks.size} care #{'task'.pluralize(digest.care_tasks.size)} due" if digest.care_tasks.any?
      parts << "#{digest.notifications.size} #{'update'.pluralize(digest.notifications.size)}" if digest.notifications.any?
      "Today on VIVUM Plants: #{parts.join(', ')}"
    end
end
