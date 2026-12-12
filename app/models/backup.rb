# The nightly offsite backup (D311): a custom-format pg_dump of each production database and a
# tar of the storage volume (photos, exports, sale cards), packed into one tar, encrypted to
# the age public key in credentials, and uploaded with rclone to the S3-compatible bucket.
# Daily copies are kept 14 days; the copy made on the 1st is also kept as a monthly for 6
# months. Hetzner's own server backups run as well. Restore with bin/restore (docs/runbook.md).
#
# Credentials (backup:): age_recipient, bucket, endpoint, access_key_id, secret_access_key,
# provider (rclone's S3 provider name, e.g. Cloudflare or Backblaze).
class Backup
  class Failed < StandardError; end

  DAILY_DAYS = 14
  MONTHLY_DAYS = 186

  def self.run!(date: Date.current) = new(date).run!

  def self.configured? = settings.values_at(:age_recipient, :bucket, :endpoint, :access_key_id, :secret_access_key).all?(&:present?)
  def self.settings = Rails.application.credentials.backup || {}

  def initialize(date)
    @date = date
  end

  def run!
    raise Failed, "backup credentials are missing" unless self.class.configured?

    Dir.mktmpdir("vivum-backup") do |dir|
      parts = File.join(dir, "parts")
      FileUtils.mkdir_p(parts)
      dump_databases(parts)
      archive_storage(parts)
      encrypted = File.join(dir, "vivum-#{@date.iso8601}.tar.age")
      encrypt(parts, encrypted)
      upload(encrypted, "daily/#{File.basename(encrypted)}")
      upload(encrypted, "monthly/vivum-#{@date.strftime('%Y-%m')}.tar.age") if @date.day == 1
      prune
      Audit.record("backup.completed", actor: nil, details: { date: @date.iso8601, bytes: File.size(encrypted) })
      File.size(encrypted)
    end
  end

  private
    def dump_databases(dir)
      ActiveRecord::Base.configurations.configs_for(env_name: Rails.env).each do |config|
        db = config.configuration_hash
        run({ "PGPASSWORD" => db[:password].to_s }, "pg_dump", "--format=custom", "--no-owner", "--host", db[:host].to_s.presence || "localhost",
            "--username", db[:username].to_s, "--file", File.join(dir, "#{config.name}.dump"), db[:database].to_s)
      end
    end

    def archive_storage(dir)
      run({}, "tar", "--create", "--file", File.join(dir, "storage.tar"), "--directory", Rails.root.join("storage").to_s, "--exclude", "./tmp", ".")
    end

    def encrypt(dir, path)
      statuses = Open3.pipeline([ "tar", "--create", "--directory", dir, "." ], [ "age", "--recipient", self.class.settings[:age_recipient], "--output", path ])
      raise Failed, "encrypting the backup failed" unless statuses.all?(&:success?)
    end

    def upload(path, key) = run(rclone_env, "rclone", "copyto", "--s3-no-check-bucket", path, "offsite:#{bucket}/#{key}")

    def prune
      run(rclone_env, "rclone", "delete", "--min-age", "#{DAILY_DAYS}d", "offsite:#{bucket}/daily")
      run(rclone_env, "rclone", "delete", "--min-age", "#{MONTHLY_DAYS}d", "offsite:#{bucket}/monthly")
    end

    def bucket = self.class.settings[:bucket]

    def rclone_env
      settings = self.class.settings
      { "RCLONE_CONFIG_OFFSITE_TYPE" => "s3", "RCLONE_CONFIG_OFFSITE_PROVIDER" => settings[:provider].presence || "Other",
        "RCLONE_CONFIG_OFFSITE_ENDPOINT" => settings[:endpoint], "RCLONE_CONFIG_OFFSITE_ACCESS_KEY_ID" => settings[:access_key_id],
        "RCLONE_CONFIG_OFFSITE_SECRET_ACCESS_KEY" => settings[:secret_access_key] }
    end

    # Runs a command without a shell; its error output goes into the failure, never secrets.
    def run(env, *command)
      _output, error, status = Open3.capture3(env, *command)
      raise Failed, "#{command.first} failed: #{error.lines.last(3).join.strip}" unless status.success?
    end
end
