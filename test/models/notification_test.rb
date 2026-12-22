require "test_helper"

class NotificationTest < ActiveSupport::TestCase
  include ActionMailer::TestHelper
  include ActiveJob::TestHelper

  FLAGS = %w[ collection.plants care.logs care.reminders notifications.in_app notifications.email_digest ].freeze

  setup do
    FLAGS.each { Flipper.enable(it) }
    @user = users(:collector)
    @user.update!(time_zone: "Africa/Johannesburg")
    @plant = plants(:monstera_one)
  end


  test "the digest goes once a day at the digest hour, with no notes, and a care summary in the app" do
    due_on = Date.new(2026, 12, 12)
    schedule = @user.care_schedules.create!(plant: @plant, kind: "watering", interval: 7, interval_unit: "day", starts_on: due_on - 1, note: "secret soil mix")
    schedule.start!

    travel_to Time.utc(2026, 12, 12, 4, 0) do # 06:00 in Johannesburg: before 07:00
      assert_no_emails { NotificationDigestJob.perform_now }
    end

    travel_to Time.utc(2026, 12, 12, 5, 15) do # 07:15
      assert_emails(1) { perform_enqueued_jobs { NotificationDigestJob.perform_now } }
      assert_no_emails { perform_enqueued_jobs { NotificationDigestJob.perform_now } }
    end

    mail = ActionMailer::Base.deliveries.last
    assert_equal [ @user.email_address ], mail.to
    assert_match "1 care task due", mail.subject
    assert_match "(overdue)", mail.text_part.body.to_s
    assert_no_match "secret soil mix", mail.text_part.body.to_s
    assert_match %r{/digest/unsubscribe/}, mail.header["List-Unsubscribe"].to_s

    summary = @user.notifications.sole
    assert_equal [ "care_due", "1 care task due today" ], [ summary.kind, summary.title ]
    assert_equal 1, AuditEvent.where(action: "notification.created").count
  end

  test "no email on a day with nothing to say, or with email turned off" do
    travel_to Time.utc(2026, 12, 12, 6, 0) do
      assert_no_emails { perform_enqueued_jobs { NotificationDigestJob.perform_now } }
    end

    @user.care_schedules.create!(plant: @plant, kind: "watering", interval: 7, interval_unit: "day", starts_on: Date.new(2026, 12, 13)).start!
    @user.unsubscribe_from_digest!
    travel_to Time.utc(2026, 12, 13, 6, 0) do
      assert_no_emails { perform_enqueued_jobs { NotificationDigestJob.perform_now } }
      assert_equal 1, @user.notifications.count, "the in-app summary still comes"
    end
  end

  test "a seller event reaches owners and managers once, never host/packers, and respects in-app choices" do
    seller = sellers(:fern_and_frond)
    team = Notification::Dispatch.seller_team(seller)
    assert_includes team, users(:owner)
    assert_not_includes team, users(:packer)

    users(:manager).update!(notification_choices: { "offer_accepted" => { "email" => "1", "push" => "1" } })
    2.times do
      Notification::Dispatch.call("offer_accepted", recipients: team, seller: seller, key: "offer_accepted:1", title: "Offer accepted", body: "Body", path: "/sell")
    end
    assert_equal 1, users(:owner).notifications.count
    assert_equal 1, users(:manager).notifications.count
    assert_equal 0, users(:manager).unread_notification_count, "hidden in the app when in-app is off for that type"
    assert_equal 1, users(:owner).unread_notification_count
  end

  test "push waits out quiet hours, sends once, and drops a subscription the browser says is gone" do
    %w[ client.pwa notifications.web_push ].each { Flipper.enable(it) }
    PushSubscription.vapid_keys = { public_key: "pub", private_key: "priv" }
    begin
      seller = sellers(:fern_and_frond)
      owner = users(:owner)
      owner.update!(time_zone: "Africa/Johannesburg")
      gone = owner.push_subscriptions.create!(endpoint: "https://push.example/gone", p256dh_key: "k", auth_key: "a")
      kept = owner.push_subscriptions.create!(endpoint: "https://push.example/kept", p256dh_key: "k", auth_key: "a")
      sent = []
      send = lambda do |endpoint:, **|
        raise WebPush::ExpiredSubscription.new(Struct.new(:body).new(""), "push.example") if endpoint.end_with?("gone")

        sent << endpoint
      end

      travel_to Time.utc(2026, 12, 12, 20, 0) do # 22:00: quiet
        Notification::Dispatch.call("order_paid", recipients: [ owner ], seller: seller, key: "order_paid:9", title: "Paid", body: "Body", path: "/sell")
        delivery = owner.notification_deliveries.find_by!(channel: "push")
        assert delivery.held?
        assert_equal Time.utc(2026, 12, 13, 5, 0), delivery.deliver_at
        assert_no_enqueued_jobs(only: WebPushJob) { NotificationDelivery.release_held! }
      end

      travel_to Time.utc(2026, 12, 13, 5, 5) do
        PushSubscription.sender = send
        perform_enqueued_jobs { NotificationDelivery.release_held! }
        perform_enqueued_jobs { NotificationDelivery.release_held! }
        WebPushJob.perform_now(owner.notification_deliveries.find_by!(channel: "push"))
      end

      assert_equal [ kept.endpoint ], sent
      assert_not PushSubscription.exists?(gone.id)
      assert owner.notification_deliveries.find_by!(channel: "push").sent?
    ensure
      PushSubscription.vapid_keys = nil
      PushSubscription.sender = ->(**message) { WebPush.payload_send(**message) }
    end
  end

  test "an order paid in full tells the team once, not when part-paid" do
    seller = sellers(:fern_and_frond)
    member = users(:manager)
    item = seller.stock_items.create!(kind: "batch", name: "Pothos", price_cents: 20_000)
    Stock::Ledger.new(item, member: member).receive!(quantity: 5, location: seller.stock_locations.create!(name: "Shelf"))
    order = seller.orders.create!(buyer: seller.buyers.create!(name: "Sam Dlamini", phone: "0821234567")).tap { it.add_line!(item: item, quantity: 2, member: member) }
    pay = ->(cents) { order.record_payment!(amount_cents: cents, method: "eft", paid_on: Date.current, member: member) }

    pay.(20_000)
    assert_equal 0, users(:owner).notifications.count
    pay.(20_000)
    pay.(5_000)
    titles = users(:owner).notifications.map(&:title)
    assert_equal [ "#{order.reference} paid in full" ], titles
    assert_equal 1, users(:manager).notifications.count
    assert_equal 0, users(:packer).notifications.count
  end

  test "settings: unticked choices are stored, quiet hours wrap midnight" do
    @user.update!(notification_choices: { "care_due" => { "in_app" => "1", "email" => "0", "push" => "1" } }, quiet_start_hour: 21, quiet_end_hour: 7)
    assert_equal({ "care_due" => { "email" => false } }, @user.notification_preferences.slice("care_due"))
    assert_not @user.notify?("care_due", "email")
    assert @user.notify?("care_due", "push")
    assert @user.quiet_at?(Time.utc(2026, 12, 12, 21, 30))
    assert_not @user.quiet_at?(Time.utc(2026, 12, 12, 10, 0))
  end

  test "notifications older than 90 days are purged" do
    Notification::Dispatch.call("care_due", recipients: [ @user ], key: "care:old", title: "Old", body: "", path: "/")
    travel 91.days do
      Notification::Retention.purge!
      assert_equal 0, @user.notifications.count
      assert_equal 0, NotificationDelivery.count
    end
  end

  test "one user's error is reported and doesn't stop the digest for the users after them" do
    travel_to Time.utc(2026, 12, 12, 6, 0) do
      users = [ @user, users(:manager) ].sort_by(&:id)
      users.each do |user|
        user.update!(time_zone: "Africa/Johannesburg")
        plant = user.plants.create!(display_name: "Hoya", growing_context: "indoor")
        user.care_schedules.create!(plant: plant, kind: "watering", interval: 7, interval_unit: "day", starts_on: Date.current).start!
      end
      broken = users.first
      job = NotificationDigestJob.new
      job.define_singleton_method(:care_summary) { |user, date| user == broken ? raise("boom") : super(user, date) }

      assert_error_reported(RuntimeError) { job.perform }
      assert_empty broken.notifications
      assert_equal [ "care_due" ], users.last.notifications.map(&:kind)
    end
  end
end
