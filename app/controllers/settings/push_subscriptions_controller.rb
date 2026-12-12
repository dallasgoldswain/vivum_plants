# Turns push on or off for one browser (D297). The browser sends the subscription it made with
# VIVUM's public VAPID key; signing out of push removes it.
class Settings::PushSubscriptionsController < ApplicationController
  requires_capability "notifications.web_push"
  skip_verify_authorized # acts only on Current.user's subscriptions

  def create
    subscription = PushSubscription.find_or_initialize_by(endpoint: params.require(:endpoint))
    subscription.assign_attributes(user: Current.user, p256dh_key: params.dig(:keys, :p256dh), auth_key: params.dig(:keys, :auth), user_agent: request.user_agent)
    if subscription.save
      head :created
    else
      render json: { errors: subscription.errors.full_messages }, status: :unprocessable_entity
    end
  end

  def destroy
    Current.user.push_subscriptions.find(params[:id]).destroy!
    redirect_to settings_notifications_path, notice: "Push turned off for that browser."
  end
end
