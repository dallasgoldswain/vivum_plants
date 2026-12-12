require "test_helper"

class ErrorEventTest < ActiveSupport::TestCase
  include ActionMailer::TestHelper

  def boom(message = "Broke for sam@example.com on 082 123 4567")
    raise ArgumentError, message
  rescue => error
    error
  end

  test "the same error is counted on one row, with emails, numbers and secrets kept out (D312)" do
    subscriber = ErrorEvent::Subscriber.new
    2.times { subscriber.report(boom, handled: false, severity: :error, context: { user: users(:collector), password: "hunter2", note: "call 0821234567" }, source: "application.action_dispatch") }

    event = ErrorEvent.sole
    assert_equal [ "ArgumentError", 2 ], [ event.error_class, event.occurrences ]
    assert_equal "Broke for [email] on [number]", event.message
    assert_equal "test/models/error_event_test.rb", event.location.split(":").first
    assert_equal "[FILTERED]", event.context["password"]
    assert_equal "User##{users(:collector).id}", event.context["user"]
    assert_equal "call [number]", event.context["note"]

    subscriber.report(boom, handled: true, severity: :warning, context: {})
    assert_equal 2, event.reload.occurrences, "handled warnings are not recorded"
  end

  test "operators get at most one email an hour, listing new errors" do
    users(:owner).update!(platform_operator: true)
    ErrorEvent.record(boom)
    travel_to Time.current do
      assert_enqueued_emails(1) { ErrorEvent.notify_operators! }
      ErrorEvent.record(RuntimeError.new("Another"))
      assert_no_enqueued_emails { ErrorEvent.notify_operators! }
      travel 61.minutes
      assert_enqueued_emails(1) { ErrorEvent.notify_operators! }
    end
    assert_empty ErrorEvent.unnotified
  end

  test "errors not seen for 90 days are purged" do
    ErrorEvent.record(boom, now: 91.days.ago)
    ErrorEvent.record(RuntimeError.new("Recent"))
    ErrorEvent.purge_old!
    assert_equal [ "RuntimeError" ], ErrorEvent.pluck(:error_class)
  end

  test "a backup without credentials refuses to run" do
    assert_not Backup.configured?
    assert_raises(Backup::Failed) { Backup.run! }
  end
end
