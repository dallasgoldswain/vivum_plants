require "test_helper"

class PilotReadinessTest < ActionDispatch::IntegrationTest
  SIGN_UP = { password: "a-long-password", password_confirmation: "a-long-password", terms_acceptance: "1" }.freeze

  test "invite-only sign-up refuses strangers and lets in invitees and referred people (D315)" do
    Flipper.enable("account.invite_only")

    get new_registration_path
    assert_select "#invite-only"
    assert_no_difference -> { User.count } do
      post registration_path, params: { user: { email_address: "stranger@example.com", **SIGN_UP } }
    end
    assert_response :unprocessable_entity
    assert_select "[role=alert]", /invite-only during the pilot/
    assert_equal 1, AuditEvent.where(action: "account.signup_refused").count

    Invitation.create!(kind: "seller", role: "owner", email_address: "invited@example.com", business_name: "Moss & Co", invited_by: users(:owner))
    post registration_path, params: { user: { email_address: "Invited@example.com", **SIGN_UP } }
    assert User.exists?(email_address: "invited@example.com")

    delete session_path
    users(:collector).referral_codes.create!(code: "fernfriend")
    get new_registration_path(ref: "fernfriend")
    assert_select "#invite-only", 0
    post registration_path, params: { user: { email_address: "friend@example.com", **SIGN_UP } }
    assert User.exists?(email_address: "friend@example.com")
  end

  test "sign-up is open when invite-only is off" do
    get new_registration_path
    assert_select "#invite-only", 0
  end

  test "the sub-processors page lists every provider, and the privacy notice links it (D314)" do
    get legal_sub_processors_path
    assert_response :success
    %w[ Hetzner Cloudflare Resend ].each { assert_select "#sub-processors th", /#{it}/ }
    get legal_privacy_path
    assert_select "a[href='#{legal_sub_processors_path}']"
    assert_match "European Union", response.body
  end

  test "pilot:enable turns on pilot capabilities for one seller only, never internal switches, and audits it" do
    seller = sellers(:fern_and_frond)
    entries = YAML.safe_load_file(Rails.root.join("config/features.yml"))
    entries["payments.yoco"] = entries["payments.yoco"].merge("implemented" => true)
    Capabilities.registry = Capability::Registry.new(entries)

    assert_equal [ "payments.yoco" ], Pilot.enable!(seller)
    assert Flipper.enabled?("payments.yoco", seller)
    assert_not Flipper.enabled?("payments.yoco", sellers(:aroid_attic))
    assert_not Flipper.enabled?("account.invite_only", seller)
    assert_equal [ "payments.yoco" ], AuditEvent.find_by!(action: "pilot.seller_enabled").details["capabilities"]
    assert_raises(ArgumentError) { Pilot.enable!(seller, keys: [ "made.up" ]) }
  ensure
    Capabilities.reset!
  end

  test "release_core turns on implemented core capabilities for everyone" do
    released, refused = Pilot.release_core!
    assert_includes released, "client.pwa"
    assert_empty refused, "the guard only runs in production"
    assert Flipper.enabled?("client.offline_queue")
    assert_not Flipper.enabled?("account.invite_only"), "pilot switches stay off"
  end
end
