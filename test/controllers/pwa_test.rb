require "test_helper"

class PwaTest < ActionDispatch::IntegrationTest
  setup do
    %w[ collection.plants care.logs care.reminders ].each { Flipper.enable(it) }
    @user = users(:collector)
  end

  test "the manifest names the app, uses brand colours, opens on Today and has shortcuts (D303, D304)" do
    get pwa_manifest_path(format: :json)
    assert_response :success
    manifest = response.parsed_body
    assert_equal [ "VIVUM Plants", "VIVUM", "/", "standalone", "#1A3324", "#F5F3EE" ],
                 manifest.values_at("name", "short_name", "start_url", "display", "theme_color", "background_color")
    assert_equal %w[ /sell /plants /notifications ], manifest["shortcuts"].map { it["url"] }
    assert(manifest["icons"].any? { it["purpose"] == "maskable" })
    manifest["icons"].each { assert Rails.public_path.join(it["src"].delete_prefix("/")).exist?, it["src"] }
  end

  test "with client.pwa off there's no manifest link, no install card, no update banner, and offline is off" do
    sign_in_as @user
    get root_path
    assert_select "link[rel=manifest]", 0
    assert_select "#install-card", 0
    assert_select "#app-update", 0
    assert_select "meta[name=vivum-offline][content=off]"
  end

  test "with client.pwa on the head links the manifest and the cards are ready; offline follows its own flag (D307, D308)" do
    Flipper.enable("client.pwa")
    sign_in_as @user
    get root_path
    assert_select "link[rel=manifest][href='/manifest.json']"
    assert_select "#install-card[hidden]"
    assert_select "#app-update[hidden]"
    assert_select "meta[name=vivum-offline][content=off]"

    Flipper.enable("client.offline_queue")
    get root_path
    assert_select "meta[name=vivum-offline][content=on]"
  end

  test "the service worker caches only when told offline is on" do
    get pwa_service_worker_path(format: :js)
    assert_response :success
    assert_includes response.body, %(searchParams.get("offline") !== "off")
    assert_includes response.body, %(event.data === "skip-waiting")
    assert_no_match(/addEventListener\("install", \(\) => self.skipWaiting\(\)\)/, response.body)
  end
end
