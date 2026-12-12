class RegistrationsController < ApplicationController
  layout "auth"
  allow_unauthenticated_access
  skip_verify_authorized
  rate_limit to: 10, within: 3.minutes, only: :create, with: -> { redirect_to new_registration_path, alert: "Try again later." }

  def new
    @user = User.new
    @invite_only = invite_only? && !referred?
  end

  def create
    @user = User.new(params.expect(user: %i[ email_address password password_confirmation terms_acceptance marketing_email_opt_in ]))
    return refuse_uninvited unless let_in?(@user.email_address)

    # :create keeps has_secure_password's checks; :registration requires accepting the terms.
    if @user.save(context: %i[ create registration ])
      refer @user
      EmailVerificationMailer.verify(@user).deliver_later
      start_new_session_for @user
      Audit.record("account.created", target: @user)
      redirect_to new_email_verification_path
    else
      render :new, status: :unprocessable_entity
    end
  end

  private
    # While the pilot is invite-only (D315), an account needs a pending invitation for the
    # email address or a referral link followed in the last 30 days.
    def invite_only? = Capabilities.enabled?("account.invite_only")
    def let_in?(email) = !invite_only? || referred? || Invitation.pending.for_email(email).exists?
    def referred? = (code = cookies[Refer.cookie_name]).present? && Refer::ReferralCode.exists?(code: code)

    def refuse_uninvited
      @invite_only = true
      @user.errors.add(:base, "VIVUM Plants is invite-only during the pilot. Use the email address your invitation was sent to, or a friend's referral link.")
      Audit.record("account.signup_refused", actor: nil, details: { email_fingerprint: Audit.email_fingerprint(@user.email_address) })
      render :new, status: :unprocessable_entity
    end
end
