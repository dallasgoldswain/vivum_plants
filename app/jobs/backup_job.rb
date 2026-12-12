# Nightly at 01:30 in production (D311). A failure raises, so it reaches the error log and the
# operator email (D312), and the job is not retried automatically: run bin/backup by hand.
class BackupJob < ApplicationJob
  queue_as :default

  def perform
    Backup.run!
  end
end
