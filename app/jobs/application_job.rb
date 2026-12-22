class ApplicationJob < ActiveJob::Base
  # A job queued inside a transaction waits for it to commit, so it never runs before its
  # records can be seen, or for a change that was rolled back. Emails do the same
  # (config/initializers/active_job.rb).
  self.enqueue_after_transaction_commit = true

  # The database rolled the whole transaction back, so running it again is safe.
  retry_on ActiveRecord::Deadlocked

  # Most jobs are safe to ignore if the underlying records are no longer available
  # discard_on ActiveJob::DeserializationError
end
