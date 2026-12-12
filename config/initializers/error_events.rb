# Production errors go to the error_events table (D312), listed in Madmin and emailed hourly.
# Tests subscribe explicitly; development shows errors on the page instead.
Rails.application.config.after_initialize do
  Rails.error.subscribe(ErrorEvent::Subscriber.new) if Rails.env.production?
end
