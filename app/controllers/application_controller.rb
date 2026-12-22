class ApplicationController < ActionController::Base
  include Authentication
  include CapabilityGating

  # Store ?ref=CODE in a cookie so a later sign-up can be credited (config/initializers/refer.rb).
  set_referral_cookie

  # Only allow modern browsers supporting webp images, web push, badges, import maps, CSS nesting, and CSS :has.
  allow_browser versions: :modern

  # Changes to the importmap will invalidate the etag for HTML responses
  stale_when_importmap_changes

  # Every action must call authorize! (or explicitly opt out with skip_verify_authorized).
  authorize :membership, through: -> { Current.membership }
  verify_authorized

  # Due dates and "today" are the collector's (D117). The browser's timezone is saved the first
  # time it's seen; it can be changed in account settings.
  around_action :use_time_zone

  rescue_from ActionPolicy::Unauthorized do
    respond_to do |format|
      format.html { redirect_back_or_to root_path, alert: "You don't have access to that." }
      format.any { head :forbidden }
    end
  end

  # Two people changed the same records at once and the database undid this one whole.
  rescue_from ActiveRecord::Deadlocked do |error|
    Rails.error.report(error, handled: true)
    respond_to do |format|
      format.html { redirect_back_or_to root_path, alert: "Someone else was changing this at the same moment, so nothing was saved. Try again." }
      format.any { head :service_unavailable }
    end
  end

  private
    def use_time_zone(&action)
      user = Current.user
      if user && user.time_zone.nil? && (detected = cookies[:time_zone].presence) && ActiveSupport::TimeZone[detected]
        user.update_columns(time_zone: detected)
      end
      Time.use_zone(user&.time_zone_or_default || Time.zone_default, &action)
    end

    # A date from a form, or today when it's missing or not a date.
    def date_param(value)
      Date.iso8601(value.to_s)
    rescue Date::Error
      Date.current
    end

    # A date and time from a form, or nil when it's missing or not a real time.
    def datetime_param(value)
      Time.zone.parse(value.to_s)
    rescue ArgumentError
      nil
    end
end
