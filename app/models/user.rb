class User < ApplicationRecord
  OTP_ISSUER = "VIVUM"
  BACKUP_CODE_COUNT = 10

  include Consentable
  include Deletable
  include NotificationSettings

  has_secure_password
  has_referrals
  has_many :sessions, dependent: :destroy
  has_many :memberships, dependent: :destroy
  has_many :sellers, through: :memberships
  has_many :otp_backup_codes, dependent: :delete_all
  has_many :notifications, as: :recipient, class_name: "Noticed::Notification", dependent: :destroy
  has_many :push_subscriptions, dependent: :delete_all
  has_many :notification_deliveries, dependent: :delete_all
  has_many :plants, dependent: :destroy
  has_many :guidance_revisions, dependent: :delete_all
  has_many :library_profiles, dependent: :destroy
  has_many :library_dismissals, dependent: :delete_all
  has_many :acquisitions, dependent: :destroy
  has_many :care_events, dependent: :destroy
  has_many :photos, dependent: :destroy
  has_many :environments, dependent: :destroy
  has_many :environment_assignments, dependent: :delete_all
  has_many :plant_setups, dependent: :delete_all
  has_many :measurements, dependent: :destroy
  has_many :custom_metrics, dependent: :destroy
  has_many :recipes, dependent: :destroy
  has_many :ingredients, dependent: :destroy
  has_many :care_schedules, dependent: :destroy
  has_many :care_tasks, dependent: :delete_all
  has_many :environment_events, dependent: :destroy

  # The collector's timezone, for due dates (D117); the app's when not set yet.
  def time_zone_or_default = (time_zone.presence && ActiveSupport::TimeZone[time_zone]) || Time.zone_default

  encrypts :otp_secret

  normalizes :email_address, with: ->(e) { e.strip.downcase }
  normalizes :time_zone, with: ->(value) { value.strip.presence }

  validates :email_address, presence: true, uniqueness: true, format: { with: URI::MailTo::EMAIL_REGEXP }
  validates :password, length: { minimum: 12 }, allow_nil: true
  validate { errors.add(:time_zone, "isn't one we know") if time_zone && ActiveSupport::TimeZone[time_zone].nil? }

  # Token is invalidated once the address is verified or changed.
  generates_token_for :email_verification, expires_in: 2.days do
    [ email_address, email_verified_at ]
  end

  # Creates a verified platform operator, or promotes an existing account.
  # Never changes the password of an existing account.
  def self.ensure_platform_operator!(email_address:, password:)
    find_or_initialize_by(email_address: email_address).tap do |user|
      user.password = password if user.new_record?
      user.platform_operator = true
      user.email_verified_at ||= Time.current
      user.save!
    end
  end

  def email_verified?
    email_verified_at.present?
  end

  def verify_email!
    update!(email_verified_at: Time.current) unless email_verified?
  end

  # --- Collection ---------------------------------------------------------------

  # The next plant record number (P-0001, …). Counts up atomically and never reuses a
  # number, even after a plant is deleted (D81).
  def next_plant_number!
    self.class.connection.select_value(
      self.class.sanitize_sql_array([ "UPDATE users SET last_plant_number = last_plant_number + 1 WHERE id = ? RETURNING last_plant_number", id ])
    ).to_i
  end

  # The current guidance defaults: the newest revision, made as revision 1 with both
  # switches off the first time it's needed (D15, D137).
  def guidance_defaults
    @guidance_defaults ||= guidance_revisions.order(:number).last || guidance_revisions.create!(number: 1)
  rescue ActiveRecord::RecordNotUnique
    @guidance_defaults = guidance_revisions.order(:number).last
  end

  # Saves new defaults as the next revision; unchanged values add none (ST03, D137). Plants
  # keep the revision they copied (ST02).
  def save_guidance_defaults!(library:, ai: guidance_defaults.ai)
    current = guidance_defaults
    return current if current.library == library && current.ai == ai

    @guidance_defaults = guidance_revisions.create!(number: current.number + 1, library: library, ai: ai)
  end

  # Tags this collector has used, for suggestions (D85).
  def plant_tags
    plants.pluck(Arel.sql("DISTINCT unnest(tags)")).sort
  end

  # --- Two-step sign-in -------------------------------------------------------

  # Platform operators and seller owners control flags, payments and staff, so
  # they must use a second step. Anyone else may opt in.
  def two_factor_required?
    platform_operator? || memberships.owner.exists?
  end

  def two_factor_enabled?
    otp_enabled_at.present?
  end

  def self.generate_otp_secret
    ROTP::Base32.random
  end

  def self.otp_provisioning_uri(secret, email_address)
    ROTP::TOTP.new(secret, issuer: OTP_ISSUER).provisioning_uri(email_address)
  end

  def self.valid_otp_for_secret?(secret, code)
    ROTP::TOTP.new(secret).verify(code.to_s.gsub(/\s/, ""), drift_behind: 15).present?
  end

  # Turns on two-step sign-in and returns fresh plaintext backup codes, shown once.
  def enable_two_factor!(secret)
    transaction do
      update!(otp_secret: secret, otp_enabled_at: Time.current, otp_last_used_at: nil)
      regenerate_backup_codes!
    end
  end

  def disable_two_factor!
    transaction do
      otp_backup_codes.delete_all
      update!(otp_secret: nil, otp_enabled_at: nil, otp_last_used_at: nil)
    end
  end

  def regenerate_backup_codes!
    otp_backup_codes.delete_all
    Array.new(BACKUP_CODE_COUNT) { SecureRandom.alphanumeric(10).downcase }.each do |code|
      otp_backup_codes.create!(code: code)
    end
  end

  # Accepts a current TOTP code (each time step once only) or an unused backup code.
  # Returns :totp or :backup_code on success, false otherwise.
  def verify_second_factor(code)
    return false unless two_factor_enabled?

    (verify_totp(code) && :totp) || (OtpBackupCode.redeem(self, code) && :backup_code)
  end

  private
    def verify_totp(code)
      with_lock do
        timestamp = ROTP::TOTP.new(otp_secret).verify(
          code.to_s.gsub(/\s/, ""), drift_behind: 15, after: otp_last_used_at
        )
        next false unless timestamp

        update!(otp_last_used_at: Time.at(timestamp))
        true
      end
    end
end
