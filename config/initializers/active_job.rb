# Emails queued inside a transaction wait for it to commit, as ApplicationJob's jobs do. Rails
# has no app-wide setting for this, and mail jobs don't inherit from ApplicationJob.
ActiveSupport.on_load(:action_mailer) do
  ActionMailer::MailDeliveryJob.enqueue_after_transaction_commit = true
end
