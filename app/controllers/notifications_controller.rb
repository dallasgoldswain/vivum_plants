# The bell's list (D299): the latest 50 notifications of the kinds the user shows in the app.
# Opening one marks it read and goes to its record.
class NotificationsController < ApplicationController
  requires_capability "notifications.in_app"
  skip_verify_authorized # acts only on Current.user's notifications

  def index
    @notifications = shown.includes(:event).newest_first.limit(50)
  end

  def show
    notification = Current.user.notifications.find(params[:id])
    notification.mark_as_read! unless notification.read?
    redirect_to(in_app?(notification.path) ? notification.path : root_path)
  end

  def read_all
    shown.unread.mark_as_read
    redirect_to notifications_path, notice: "All read."
  end

  private
    # Only a path inside VIVUM, never another site.
    def in_app?(path) = path.to_s.start_with?("/") && !path.start_with?("//")

    def shown = Current.user.notifications.joins(:event).where("noticed_events.params->>'kind' IN (?)", Current.user.shown_notification_kinds)
end
