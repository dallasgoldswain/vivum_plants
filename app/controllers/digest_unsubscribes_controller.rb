# The digest's one-click unsubscribe (D296): works signed out, from the email link (GET shows a
# button) or the mail app's List-Unsubscribe-Post. It turns off email for every type.
class DigestUnsubscribesController < ApplicationController
  allow_unauthenticated_access
  skip_verify_authorized
  skip_forgery_protection only: :create
  layout "public"

  before_action :private_page_headers
  before_action :set_user

  def show
  end

  def create
    @user.unsubscribe_from_digest!
    Audit.record("notification.digest_unsubscribed", actor: @user, target: @user)
    @done = true
    render :show
  end

  private
    def set_user
      @user = User.find_by_token_for(:digest_unsubscribe, params[:token])
      render :invalid, status: :not_found unless @user && !@user.deleted?
    end

    def private_page_headers
      response.headers["X-Robots-Tag"] = "noindex, nofollow"
      response.headers["Referrer-Policy"] = "no-referrer"
      response.headers["Cache-Control"] = "no-store"
    end
end
