# When an offline browser test fails, prints what the page was doing, so a failure that only shows
# up in CI can be traced from its log. It prints page state, script file names and what was tapped.
# It never prints cookies, tokens or what is typed in a field: CI logs of a public repository are
# public.
module OfflineReport
  # Runs before the page's own scripts on each page load. Events are kept in sessionStorage, so a
  # reload shows up in the list instead of wiping it.
  RECORDER = <<~JS
    (() => {
      if (window.top !== window || !location.protocol.startsWith("http") || window.offlineReport) return
      window.offlineReport = true
      const log = (text) => {
        try {
          const events = JSON.parse(sessionStorage.getItem("offline-report") || "[]")
          events.push(`${new Date().toISOString().slice(14, 23)} ${text}`)
          sessionStorage.setItem("offline-report", JSON.stringify(events.slice(-40)))
        } catch {}
      }
      const name = (node) => node?.tagName ? [node.tagName.toLowerCase() + (node.id ? `#${node.id}` : ""), node.matches("button, input[type=submit]") ? `"${(node.value || node.textContent).trim().slice(0, 30)}"` : ""].join(" ").trim() : "page"
      const online = () => navigator.onLine ? "online" : "offline"
      log(`load ${location.pathname}, ${online()}`)
      for (const type of ["mousedown", "click", "submit", "invalid"]) window.addEventListener(type, (event) => log(`${type} on ${name(event.target)}, ${online()}`), true)
      for (const type of ["online", "offline", "pagehide", "offline-queue:changed", "turbo:load", "turbo:visit", "turbo:submit-start", "turbo:fetch-request-error"]) window.addEventListener(type, () => log(`${type}, ${online()}`))
      window.addEventListener("error", (event) => log(event.message ? `error ${event.message}` : `failed to load ${(event.target.src || event.target.href || "").split("/").pop()}`), true)
      window.addEventListener("unhandledrejection", (event) => log(`unhandled ${event.reason}`))
      navigator.serviceWorker?.addEventListener("controllerchange", () => log("service worker took over"))
    })()
  JS

  STATE = <<~JS
    const done = arguments[0]
    const soon = (promise) => Promise.race([promise, new Promise((resolve) => setTimeout(resolve, 1500, "no answer in 1.5 s"))]).catch((error) => `${error}`)
    const script = (worker) => worker ? `${worker.scriptURL.split("/").pop()} ${worker.state}` : null
    const queue = async () => {
      if (!(await indexedDB.databases()).some((db) => db.name === "vivum-offline")) return "none yet"
      return new Promise((resolve, reject) => {
        const open = indexedDB.open("vivum-offline")
        open.onerror = () => reject(open.error)
        open.onsuccess = () => {
          const all = open.result.transaction("queue").objectStore("queue").getAll()
          all.onsuccess = () => { open.result.close(); resolve(all.result.map((item) => `${item.subject} to ${item.url}${item.errors ? ", refused" : ""}`)) }
        }
      })
    }
    const workers = async () => {
      const registration = await navigator.serviceWorker.getRegistration()
      return { controlling: script(navigator.serviceWorker.controller), active: script(registration?.active), waiting: script(registration?.waiting), installing: script(registration?.installing) }
    }
    const forms = [...document.querySelectorAll("form[data-controller~=offline-form]")].map((form) => ({
      action: form.getAttribute("action"),
      connected: !!window.Stimulus?.getControllerForElementAndIdentifier(form, "offline-form"),
      saving: !!form.querySelector("[data-offline-form-target=submit]")?.disabled,
      valid: form.matches(":valid"),
      message: form.querySelector("[data-offline-form-target=status]")?.textContent
    }))
    Promise.all([soon(queue()), soon(workers())]).then(([queue, workers]) => done(JSON.stringify({
      page: location.pathname, ready: document.readyState, online: navigator.onLine,
      offline_setting: document.querySelector("meta[name=vivum-offline]")?.content,
      update_banner: document.getElementById("app-update")?.hidden === false,
      stimulus: window.Stimulus ? window.Stimulus.router.modules.map((module) => module.identifier) : null,
      forms, queue, workers, events: JSON.parse(sessionStorage.getItem("offline-report") || "[]")
    })))
  JS

  # An entry left waiting would show up on the next test's pages and fail that one too.
  CLEAR_QUEUE = <<~JS
    const done = arguments[0]
    setTimeout(done, 1500)
    indexedDB.databases().then((databases) => {
      if (!databases.some((db) => db.name === "vivum-offline")) return done()
      const open = indexedDB.open("vivum-offline")
      open.onerror = () => done()
      open.onsuccess = () => {
        const clear = open.result.transaction("queue", "readwrite")
        clear.objectStore("queue").clear()
        clear.oncomplete = () => { open.result.close(); done() }
      }
    })
  JS

  def before_setup
    super
    page.driver.browser.execute_cdp("Page.addScriptToEvaluateOnNewDocument", source: RECORDER)
  end

  # Rails leaves the page before teardown blocks run, so this has to come first.
  def before_teardown
    report_offline_failure unless passed?
    clear_offline_queue
  ensure
    super
  end

  private
    def report_offline_failure
      state = JSON.parse(page.evaluate_async_script(STATE))
      events = state.delete("events")
      puts "", "Offline report for #{name}:", state.map { |key, value| "  #{key}: #{value.to_json}" }, "  events:", events.map { "    #{it}" }
    rescue Selenium::WebDriver::Error::WebDriverError, JSON::ParserError, TypeError => error
      puts "", "No offline report for #{name}: #{error.class}"
    end

    def clear_offline_queue
      page.evaluate_async_script(CLEAR_QUEUE)
    rescue Selenium::WebDriver::Error::WebDriverError
      # The page is already gone, so there's nothing to clear it from.
    end
end
