require "test_helper"

class NotificationsTest < ActionDispatch::IntegrationTest
  setup do
    %w[ notifications.in_app notifications.email_digest help.manual help.contextual ].each { Flipper.enable(it) }
    @user = users(:collector)
  end

  teardown { Capabilities.reset! }

  test "the bell counts unread, opening one marks it read and goes to its page, and Mark all read clears the rest" do
    first, = Notification::Dispatch.call("care_due", recipients: [ @user ], key: "care:1", title: "2 care tasks due today", body: "Open Today.", path: "/plants")
    Notification::Dispatch.call("care_due", recipients: [ @user ], key: "care:2", title: "1 care task due today", body: "Open Today.", path: "//evil.example")
    sign_in_as @user

    get notifications_path
    assert_select "#notifications-link .badge", /2/
    assert_select "#notifications li", 2

    get notification_path(first)
    assert_redirected_to "/plants"
    assert first.reload.read?

    get notification_path(@user.notifications.unread.sole)
    assert_redirected_to root_path, "never leaves the app"

    Notification::Dispatch.call("care_due", recipients: [ @user ], key: "care:3", title: "Again", body: "", path: "/")
    post read_all_notifications_path
    assert_equal 0, @user.reload.unread_notification_count
  end

  test "someone else's notification is not found" do
    other, = Notification::Dispatch.call("care_due", recipients: [ users(:owner) ], key: "care:1", title: "Theirs", body: "", path: "/")
    sign_in_as @user
    get notification_path(other)
    assert_response :not_found
  end

  test "settings save the grid and hours; seller types show only for owners and managers" do
    sign_in_as @user
    get settings_notifications_path
    assert_select "#choice_care_due_email"
    assert_select "#choice_offer_accepted_in_app", 0
    assert_select "#push", 0, "push waits for the installable app"

    patch settings_notifications_path, params: { choices: { care_due: { in_app: "1", email: "0" } }, digest_hour: "6", quiet_start_hour: "22", quiet_end_hour: "6" }
    assert_redirected_to settings_notifications_path
    @user.reload
    assert_not @user.notify?("care_due", "email")
    assert_equal [ 6, 22, 6 ], [ @user.digest_hour, @user.quiet_start_hour, @user.quiet_end_hour ]

    patch settings_notifications_path, params: { digest_hour: "25" }
    assert_equal 6, @user.reload.digest_hour

    sign_in_as users(:owner)
    get settings_notifications_path
    assert_select "#choice_offer_accepted_in_app"
  end

  test "the digest unsubscribe link works signed out, once per account, and a bad token does nothing" do
    token = @user.generate_token_for(:digest_unsubscribe)
    get digest_unsubscribe_path(token)
    assert_response :success
    assert_equal "noindex, nofollow", response.headers["X-Robots-Tag"]
    assert @user.reload.notify?("care_due", "email")

    post digest_unsubscribe_path(token)
    assert_select "h1", "You're unsubscribed"
    assert_not @user.reload.notify?("order_paid", "email")
    assert_equal 1, AuditEvent.where(action: "notification.digest_unsubscribed").count

    get digest_unsubscribe_path("nonsense")
    assert_response :not_found
  end

  test "push subscriptions are saved for the signed-in user only when web push is on" do
    sign_in_as @user
    post settings_push_subscriptions_path, params: { endpoint: "https://push.example/1", keys: { p256dh: "k", auth: "a" } }, as: :json
    assert_response :not_found

    entries = YAML.safe_load_file(Rails.root.join("config/features.yml"))
    entries["client.pwa"] = entries["client.pwa"].merge("implemented" => true)
    Capabilities.registry = Capability::Registry.new(entries)
    %w[ client.pwa notifications.web_push ].each { Flipper.enable(it) }

    post settings_push_subscriptions_path, params: { endpoint: "https://push.example/1", keys: { p256dh: "k", auth: "a" } }, as: :json
    assert_response :created
    post settings_push_subscriptions_path, params: { endpoint: "http://insecure.example/1", keys: { p256dh: "k", auth: "a" } }, as: :json
    assert_response :unprocessable_entity
    subscription = @user.push_subscriptions.sole

    get settings_notifications_path
    assert_select "#push-subscriptions li", 1
    delete settings_push_subscription_path(subscription)
    assert_equal 0, @user.push_subscriptions.count
  end
end
