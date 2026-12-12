# Settings → Notifications (NT01, D295): which types come in the app, by email and by push, the
# digest hour and quiet hours, and this account's browsers that get push.
class Settings::NotificationsController < ApplicationController
  requires_capability "notifications.in_app"
  skip_verify_authorized # acts only on Current.user

  def show
    @kinds = shown_kinds
    @channels = User::NotificationSettings::CHANNELS.select { channel_available?(it) }
    @subscriptions = Current.user.push_subscriptions.order(:created_at)
  end

  def update
    user = Current.user
    user.notification_choices = params.fetch(:choices, {}).permit!.to_h.slice(*User::NotificationSettings::KINDS.keys)
    user.assign_attributes(params.permit(:digest_hour, :quiet_start_hour, :quiet_end_hour))
    if user.save
      redirect_to settings_notifications_path, notice: "Notification settings saved."
    else
      redirect_to settings_notifications_path, alert: user.errors.full_messages.to_sentence
    end
  end

  private
    # Seller types only for owners and managers (D294).
    def shown_kinds
      seller = Current.user.memberships.any?(&:manager_or_owner?)
      User::NotificationSettings::KINDS.values.select { seller || !it.seller }
    end

    def channel_available?(channel)
      case channel
      when "email" then capability?("notifications.email_digest")
      when "push" then capability?("notifications.web_push")
      else true
      end
    end
end
