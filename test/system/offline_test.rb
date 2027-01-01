require "application_system_test_case"
require "test_helpers/offline_report"

# OF02, D84, D94, D102, AT12: observations and readings saved offline are queued, shown as
# waiting, and sent once when the connection returns. Run in headless Chrome (bin/ci).
class OfflineTest < ApplicationSystemTestCase
  include OfflineReport

  setup do
    %w[ collection.plants collection.media collection.environments collection.measurements substrate.ingredients substrate.recipes substrate.scaling care.logs care.reminders care.shared_maintenance client.pwa client.offline_queue ].each { Flipper.enable(it) }
    users(:collector).update!(whats_new_seen_at: Time.current)
  end

  # A failed test must not leave the browser offline for the next one.
  teardown do
    page.driver.browser.network_conditions = { offline: false, latency: 0, throughput: 0 }
  end

  test "an observation saved offline is sent once when back online" do
    sign_in

    visit plant_path(plants(:anubias))
    assert_text "Add an observation"

    page.driver.browser.network_conditions = { offline: true, latency: 0, throughput: 0 }
    fill_in "Note", with: "Pearling under the new light"
    click_on "Save observation"
    assert_text "Saved on this device"
    assert_text "Waiting to send"
    assert_equal 0, CareEvent.count

    page.driver.browser.network_conditions = { offline: false, latency: 0, throughput: 0 }
    page.execute_script("window.dispatchEvent(new Event('online'))")
    assert_text "Pearling under the new light", wait: 10
    assert_no_text "Waiting to send"

    page.execute_script("window.dispatchEvent(new Event('online'))")
    sleep 1
    assert_equal 1, CareEvent.where(note: "Pearling under the new light").count
  end

  test "a watering tapped offline and a feeding saved offline are sent once (D103, D110)" do
    sign_in
    visit plant_path(plants(:anubias))
    assert_text "Log care"

    page.driver.browser.network_conditions = { offline: true, latency: 0, throughput: 0 }
    click_on "Water"
    assert_text "Saved on this device"
    within("#care") { click_on "Feed" }
    within("#care-feeding") do
      fill_in "Fertiliser", with: "Seaweed feed"
      click_on "Save"
    end
    assert_no_selector "#care-feeding[open]"
    assert_text "Fed · Seaweed feed"
    assert_equal 0, CareEvent.count

    page.driver.browser.network_conditions = { offline: false, latency: 0, throughput: 0 }
    page.execute_script("window.dispatchEvent(new Event('online'))")
    assert_no_text "Waiting to send", wait: 10
    page.execute_script("window.dispatchEvent(new Event('online'))")
    sleep 1
    assert_equal [ "feeding", "watering" ], CareEvent.order(:kind).pluck(:kind)
    assert_equal "Seaweed feed", CareEvent.feeding.sole.product
  end

  test "an entry the server refuses is marked, and the entries after it are still sent" do
    sign_in
    visit plant_path(plants(:anubias))
    assert_text "Add an observation"

    page.driver.browser.network_conditions = { offline: true, latency: 0, throughput: 0 }
    fill_in "Note", with: "Still sent"
    click_on "Save observation"
    assert_text "Saved on this device"
    # An entry for a plant that's since been deleted; its key puts it first in the queue.
    page.evaluate_async_script(<<~JS, plants(:anubias).id)
      const [plant, done] = arguments
      const open = indexedDB.open("vivum-offline", 2)
      open.onsuccess = () => {
        const store = open.result.transaction("queue", "readwrite").objectStore("queue")
        store.put({ key: "0", userId: document.body.dataset.offlineSyncUserIdValue, subject: `plant:${plant}`, url: "/plants/0/care_events", summary: "Doomed", fields: [["care_event[note]", "Doomed"]], files: [] }).onsuccess = () => done(true)
      }
    JS

    page.driver.browser.network_conditions = { offline: false, latency: 0, throughput: 0 }
    page.execute_script("window.dispatchEvent(new Event('online'))")
    assert_text "What this belongs to is no longer there.", wait: 10
    # Sending an entry redraws the page, which moves Discard. A tap during that misses it, so wait
    # for the sent entry on the timeline and for both lists of waiting entries.
    assert_css "#timeline", text: "Still sent", wait: 10
    assert_button "Discard", count: 2
    assert_equal [ "Still sent" ], CareEvent.pluck(:note)

    click_on "Discard", match: :first
    assert_no_text "Doomed"
  end

  test "Water saves at once online, and Undo removes it" do
    sign_in
    visit plant_path(plants(:anubias))
    click_on "Water"
    assert_text "Add details"
    assert_equal 1, CareEvent.watering.count
    click_on "Undo"
    assert_text "Entry deleted."
    assert_equal 0, CareEvent.count
  end

  test "Done on Today saved offline is sent once, logging care for each ticked plant (D120)" do
    user = users(:collector)
    tasks = [ plants(:anubias), plants(:monstera_one) ].map do |plant|
      user.care_schedules.create!(plant: plant, kind: "watering", interval: 7, interval_unit: "day", starts_on: Date.current).tap(&:start!).open_task
    end
    sign_in
    visit root_path
    assert_text "Water · 2 plants"

    page.driver.browser.network_conditions = { offline: true, latency: 0, throughput: 0 }
    uncheck "task_due_#{tasks.last.id}"
    click_on "Done for ticked plants"
    assert_text "Saved on this device"
    assert_text "Water done"
    assert_equal 0, CareEvent.count

    page.driver.browser.network_conditions = { offline: false, latency: 0, throughput: 0 }
    page.execute_script("window.dispatchEvent(new Event('online'))")
    assert_no_text "Waiting to send", wait: 10
    page.execute_script("window.dispatchEvent(new Event('online'))")
    sleep 1
    assert_equal [ plants(:anubias) ], CareEvent.watering.map(&:plant)
    assert tasks.first.reload.completed?
    assert tasks.last.reload.open?
  end

  test "the reminder form previews the next dates as you choose" do
    sign_in
    visit new_plant_care_schedule_path(plants(:anubias))
    fill_in "First date", with: Date.new(2027, 1, 31)
    find_field("care_schedule_interval").fill_in(with: "1")
    find("select[name='care_schedule[interval_unit]']").select("months")
    choose "Fixed dates (every Monday, or the 1st of the month)"
    assert_text "Sun 31 Jan · Sun 28 Feb · Wed 31 Mar · Fri 30 Apr · Mon 31 May"
    choose "Once"
    assert_text "Sun 31 Jan"
    assert_no_text "28 Feb"
  end

  test "a water change saved offline is sent once and linked to the plants in the tank (D126)" do
    plants(:anubias).move_to!(environments(:tank))
    sign_in
    visit environment_path(environments(:tank))
    assert_text "Maintenance"

    page.driver.browser.network_conditions = { offline: true, latency: 0, throughput: 0 }
    within("#maintenance") { click_on "Water change" }
    within("#maintenance-water_change") do
      fill_in "How much", with: "25"
      click_on "Save"
    end
    assert_text "Water change · 25"
    assert_equal 0, EnvironmentEvent.count

    page.driver.browser.network_conditions = { offline: false, latency: 0, throughput: 0 }
    page.execute_script("window.dispatchEvent(new Event('online'))")
    assert_no_text "Waiting to send", wait: 10
    page.execute_script("window.dispatchEvent(new Event('online'))")
    sleep 1
    event = EnvironmentEvent.sole
    assert_equal [ 25, "%" ], [ event.amount, event.amount_unit ]
    assert_equal [ plants(:anubias) ], event.plants.to_a
  end

  test "a reading saved offline is sent once when back online" do
    sign_in
    visit environment_path(environments(:tank))
    assert_text "Conditions"

    page.driver.browser.network_conditions = { offline: true, latency: 0, throughput: 0 }
    fill_in "pH", with: "6.8"
    click_on "Save reading"
    assert_text "Saved on this device"
    assert_text "Waiting to send"
    assert_text "pH 6.8"
    assert_equal 0, Measurement.count

    page.driver.browser.network_conditions = { offline: false, latency: 0, throughput: 0 }
    page.execute_script("window.dispatchEvent(new Event('online'))")
    assert_no_text "Waiting to send", wait: 10
    assert_selector "#conditions dd", text: "6.8"

    page.execute_script("window.dispatchEvent(new Event('online'))")
    sleep 1
    assert_equal 1, Measurement.count
    assert_equal BigDecimal("6.8"), MeasurementValue.sole.value
  end

  # Chrome's offline emulation doesn't reach service worker fetches, so this checks what the
  # worker saved for offline reading, and that signing out clears it.
  test "opened collection pages are saved for offline reading and cleared at sign-out" do
    sign_in

    visit plants_path
    wait_for_worker offline: "on"
    visit plants_path
    visit plant_path(plants(:anubias))
    visit environment_path(environments(:shelf))
    visit recipe_path(recipes(:aroid_mix))
    visit ingredient_path(ingredients(:bark))
    visit new_plant_path
    assert_text "Add a plant"

    cached = page.evaluate_async_script(<<~JS)
      caches.open("vivum-pages-v2").then((cache) => cache.keys()).then((requests) => arguments[0](requests.map((r) => new URL(r.url).pathname)))
    JS
    assert_includes cached, "/plants"
    assert_includes cached, "/plants/#{plants(:anubias).id}"
    assert_includes cached, "/environments/#{environments(:shelf).id}"
    assert_includes cached, "/recipes/#{recipes(:aroid_mix).id}"
    assert_includes cached, "/ingredients/#{ingredients(:bark).id}"
    assert_not_includes cached, "/plants/new"

    click_on "Sign out", match: :first
    assert_text "Sign in"
    sleep 0.5
    assert_not page.evaluate_async_script("caches.has('vivum-pages-v2').then(arguments[0])")
  end

  test "with offline switched off nothing is cached and a form without a connection isn't queued (D307)" do
    Flipper.disable("client.offline_queue")
    sign_in

    visit plants_path
    wait_for_worker offline: "off"
    visit plants_path
    visit plant_path(plants(:anubias))
    assert_not page.evaluate_async_script("caches.has('vivum-pages-v2').then(arguments[0])")
    assert_no_text "Works offline"

    page.driver.browser.network_conditions = { offline: true, latency: 0, throughput: 0 }
    fill_in "Note", with: "Offline note"
    click_on "Save observation"
    assert_text "You're offline. Try again when you're back online."
    assert_no_text "Saved on this device"
    assert_equal "Offline note", find_field("Note").value, "what was typed is kept"
  end

  # A takeover reloads the page. From sign-in it could land on the next page and cancel wherever
  # the person was going, so the new version waits for the banner on the page after it.
  test "a new version found on the sign-in page waits, and is offered after signing in (D306)" do
    sign_in
    visit plants_path
    wait_for_worker offline: "on"
    click_on "Sign out", match: :first
    assert_text "Sign in"
    Flipper.disable("client.offline_queue")

    sign_in
    assert_css "#app-update", wait: 10
    assert worker_is?(offline: "on"), "the new version took over without being asked"

    wait_for_worker offline: "off"
  end

  test "scaling a recipe works offline" do
    sign_in
    visit recipe_path(recipes(:aroid_mix))
    assert_text "Make a batch"

    page.driver.browser.network_conditions = { offline: true, latency: 0, throughput: 0 }
    fill_in "Total", with: "4"
    within("#scale") do
      assert_equal [ "2 L", "1 L", "1 L" ], all("[data-scale-target=volume]").map(&:text)
      assert_text "Total after rounding 4 L"
    end

    select "mL", from: "Unit"
    fill_in "Total", with: "500"
    within("#scale") { assert_equal [ "250 mL", "125 mL", "125 mL" ], all("[data-scale-target=volume]").map(&:text) }
  ensure
    page.driver.browser.network_conditions = { offline: false, latency: 0, throughput: 0 }
  end

  test "the recipe form adds ingredient rows and shows the running total" do
    sign_in
    visit new_recipe_path
    fill_in "Name", with: "Gritty mix"
    choose "Percent"
    select "Perlite", from: "version_components_0_ingredient_id"
    fill_in "version_components_0_quantity", with: "60"
    assert_text "Total: 60% (needs to be 100% to mark ready)"

    click_on "Add an ingredient"
    assert_selector "[data-recipe-rows-row]", count: 4
    rows = all("[data-recipe-rows-row]")
    rows.last.find("select").select("Orchid bark, medium")
    rows.last.find("input").fill_in(with: "40")
    assert_text "Total: 100%"

    click_on "Save, ready to use"
    assert_text "Gritty mix saved."
    assert_equal [ 60, 40 ], Recipe.find_by!(name: "Gritty mix").current_version.components.map { it.quantity.to_i }
  end

  private
    # A worker left over from an earlier test with the other offline setting hands over through
    # the update banner (D306). The new one is downloaded first, so on a slow machine the banner
    # comes late. After Refresh, Chrome can hold the page for a second or more while the new worker
    # starts.
    def wait_for_worker(offline:)
      deadline = 20.seconds.from_now
      until worker_is?(offline:)
        flunk "the worker with offline=#{offline} never took over" if deadline.past?
        next unless page.has_css?("#app-update", wait: 1)
        click_on "Refresh"
        assert_no_css "#app-update", wait: 10
      end
    end

    def worker_is?(offline:)
      page.evaluate_async_script("const [query, done] = arguments; navigator.serviceWorker.ready.then((r) => done(r.active.scriptURL.endsWith(query)))", "offline=#{offline}")
    end

    def sign_in
      visit new_session_path
      fill_in "Email", with: users(:collector).email_address
      fill_in "Password", with: "password-long-enough"
      click_on "Sign in"
      assert_text "Signed in as"
    end
end
