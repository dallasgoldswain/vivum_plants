# VIVUM Plants — Pilot test plan

A hands-on check of everything the pilot uses, done by a person in a browser and on a
phone. The automated suite (`bin/rails test`, `bin/rails test:system`) already covers
the rules underneath; this plan checks that the screens, emails, links and phones work
together the way a seller, a collector and a buyer will meet them.

Run **Part A** on your machine first. Run **Part B** on the production server once it
is set up (`docs/runbook.md`), before the first seller is invited. Part C is the
sign-off.

## How to use this plan

- Tick each box when the result matches **Expect**. If it doesn't, leave the box
  empty, add a row to the [bug log](#bug-log) and carry on.
- Each section names the help topic it covers. If the screen and the help topic
  disagree, that's a bug in one of them: log it.
- Do each section on a **phone-sized window** at least once (browser dev tools, 375 px
  wide), as well as a desktop window. Most sellers will use their phone.
- Unless a step says otherwise, check the page's **?** help link opens the right topic.

| Run | Date | Where | Tester | Commit | Result |
|---|---|---|---|---|---|
| 1 | | Local | | | |
| 2 | | Production | | | |

---

## Part A — Local

### A0. Setup

- [ ] `bin/setup` (or `bin/rails db:prepare`) finishes without errors.
- [ ] `bin/rails db:seed` prints no "Skipping admin user" line, so the operator account
      exists (from `user.admin_email` and `user.admin_password` in the development
      credentials).
- [ ] `bin/dev` starts; http://localhost:3001 shows the home page.
- [ ] Background jobs run inside the web server in development (Solid Queue plugin):
      the log shows `SolidQueue` starting.

**Reading emails locally.** Development catches every email instead of sending it, so
nothing reaches a real inbox. Open http://localhost:3001/letter_opener to read them, newest
first, and click links straight from there. Links point at `localhost:3001`. Use Clear to
empty the list between sections.

**Running scheduled jobs on demand** (instead of waiting for `config/recurring.yml`):

```bash
bin/rails runner 'NotificationDigestJob.perform_now'
```

The same works for `HoldsExpiringJob`, `ExpireStockHoldsJob` and
`PrivacyHousekeepingJob`.

**Browsers.** Use one normal window and one private window (or two browser profiles),
so two people can be signed in at once. Keep a third private window for the buyer, who
has no account.

### A1. Test accounts

Create these as you go; A2 and A3 make them. Use addresses you can tell apart in the
log.

| Who | Email | How it's made | Notes |
|---|---|---|---|
| Operator | from credentials | `db:seed` | Two-step sign-in set up on first sign-in |
| Collector | `collector@test.local` | Sign up | No seller access |
| Owner A | `owner-a@test.local` | Operator invites seller "Fern Test" | Two-step sign-in required |
| Manager A | `manager-a@test.local` | Owner A invites | |
| Packer A | `packer-a@test.local` | Owner A invites as host packer | |
| Owner B | `owner-b@test.local` | Operator invites seller "Moss Test" | Checks one seller can't see another's data |
| Buyer | none | Buyer links only | Uses the private window |

### A2. Accounts and sign-in — B01, B05 (getting-started, two-step-sign-in, privacy)

- [ ] **Sign up** as Collector with a password under the minimum length.
      Expect: the form shows an error and keeps the email.
- [ ] Sign up without ticking the terms. Expect: refused with a clear message.
- [ ] Sign up properly. Expect: signed in, a "verify your email" notice, and a
      verification email in the mailbox.
- [ ] Open the verification link. Expect: email verified, notice gone.
- [ ] Open the same link again. Expect: a polite "already used or expired" message,
      not an error page.
- [ ] Sign up again with the same email. Expect: "already taken" (or equivalent), no
      second account.
- [ ] **Sign out, sign in** with a wrong password. Expect: refused, no hint whether the
      email exists.
- [ ] Sign in correctly. Expect: lands on Today.
- [ ] **Forgotten password:** request a reset. Expect: email in the mailbox; the link sets a
      new password; the old password no longer works.
- [ ] **Two-step sign-in:** turn it on from Account settings with an authenticator app.
      Expect: backup codes shown once.
- [ ] Sign out and in. Expect: asked for a code; a wrong code is refused; the right one
      works.
- [ ] Sign in with a backup code. Expect: works once, then that code is refused.
- [ ] Replace backup codes; turn two-step sign-in off. Expect: both need confirming and
      take effect.
- [ ] **Operator** signs in for the first time. Expect: made to set up two-step sign-in
      before reaching anything else.
- [ ] **Time zone:** change it in Account settings. Expect: Today's dates follow it.
- [ ] **Privacy settings** (`/settings/privacy`): turn an optional consent off and on.
      Expect: the history lists both changes with dates.
- [ ] Send a privacy request ("ask what we hold"). Expect: confirmation on screen; the
      request appears in `/madmin/data_requests`.
- [ ] **Legal pages:** `/legal/terms`, `/legal/privacy`, `/legal/seller-terms` and
      `/legal/sub-processors` all load signed out. The privacy notice links the
      sub-processors page, which lists Hetzner, Cloudflare, Resend and browser push
      services.

### A3. Sellers, invites and members — B02, B06, B07 (accepting-an-invite, members, selling)

- [ ] As Operator, open `/madmin/invitations` and invite `owner-a@test.local` as owner
      of a new seller "Fern Test". Expect: invitation email in the mailbox.
- [ ] In a private window, open the link signed out. Expect: asked to sign up or sign
      in with that email.
- [ ] Sign up as Owner A from the link. Expect: asked to accept the seller terms and set
      up two-step sign-in; then lands on the Sell home for Fern Test.
- [ ] Open the invite link again. Expect: "already used", no second membership.
- [ ] Invite Owner B for "Moss Test" the same way and accept it.
- [ ] As Operator, **resend** and **revoke** a spare invitation. Expect: a revoked link
      no longer works.
- [ ] As Owner A, **Members**: invite Manager A (manager) and Packer A (host packer).
      Expect: both emails in the mailbox; both appear as pending.
- [ ] Accept both. Expect: they appear as members with the right role.
- [ ] Change Packer A's role, then change it back. Remove and re-invite someone.
- [ ] As Manager A, try to open Members. Expect: can't manage members (owners only).
- [ ] As Packer A, check the Sell menu. Expect: only hosting and packing work is offered;
      stock receiving, payments and members are not.
- [ ] As Collector, open `/sell`. Expect: no access (not an error page).
- [ ] **Two sellers:** add Owner A to Moss Test too. Expect: a business switcher
      appears and switching changes everything shown.
- [ ] As Operator, in `/madmin/sellers`, change Fern Test's billing mode between Pilot,
      Comp and Paid. Expect: the Sell home's plan section follows.
- [ ] `/madmin/audit_events` lists the invites, acceptances and role changes.

### A4. Collection — B10, B11 (adding-a-plant, collection, environments, measurements, observations-and-photos, splitting)

Signed in as Collector.

- [ ] **Add a plant** with only a name. Expect: saved with a record number.
- [ ] Add a plant with botanical name, cultivar, nickname, tags and an acquisition
      (where and when bought, price).
- [ ] **Photos:** add three, set a cover, delete one. Expect: the cover shows in the
      list. Try a photo from the phone camera.
- [ ] Add an **observation** with a photo.
- [ ] **Search** by name, nickname, tag and record number. Expect: each finds the plant.
- [ ] Change **status** (for example to dormant, then to lost). Expect: the list filters
      follow.
- [ ] **Environments:** add a shelf and an aquarium. Move two plants into the shelf.
      Expect: each plant shows where it is, and the shelf lists them.
- [ ] Record **measurements** on the shelf (temperature, humidity) and the aquarium (pH,
      hardness). Expect: the right fields for each type.
- [ ] **Archive** an environment that has plants. Expect: asked what to do with them.
- [ ] **Split** a plant into two. Expect: two records, history kept, reminders handled
      as the help topic says.
- [ ] **Delete** a plant. Expect: asked to confirm; gone from the list.
- [ ] As Owner B (no shared data), open Collector's plant URL directly. Expect: not
      found.

### A5. Substrate — B12 (ingredients, recipes)

- [ ] Ingredients lists the built-in ones. Add your own; copy a built-in one and change
      it.
- [ ] Write a **recipe** in parts (2 bark : 1 perlite : 1 coir). Expect: percentages
      shown.
- [ ] Write one in percent that adds to 95%. Expect: refused until it's 100%.
- [ ] **Make a batch** of 5 L. Expect: amounts per ingredient.
- [ ] Edit the recipe. Expect: a new version; the old one still visible.
- [ ] Pot a plant in the recipe. Expect: the plant shows the recipe and version.
- [ ] **Share** the recipe; open the `/r/…` link signed out. Stop sharing. Expect: the
      link stops working.
- [ ] Archive and delete a recipe and an ingredient in use. Expect: sensible refusal or
      warning.

### A6. Care, reminders and Today — B13, B14, B15, B16, B17, B18 (logging-care, reminders, today, environment-maintenance, tissue-culture, guidance-settings, library, library-suggestions)

- [ ] **Water in one tap** from a plant. Expect: logged with the time; shows in history.
- [ ] Log feed (with dose), treat and inspect (with photo). Edit one, delete one.
- [ ] **Log care for several plants at once.** Expect: one entry per plant.
- [ ] **Reminder:** water every 7 days, first due today. Expect: it's on Today.
- [ ] On Today: mark done, skip one, snooze one until tomorrow. Expect: each behaves as
      the help topic says; done adds a care entry, skip doesn't.
- [ ] Change date, edit, pause, resume and end a reminder.
- [ ] Reminder for several plants at once.
- [ ] **Environment maintenance:** log a water change on the aquarium. Expect: shows on
      the plants in it.
- [ ] **Tissue culture:** record a purchase of 10 plantlets. Change stage for all, log a
      check, mark two lost. Accept a suggested reminder.
- [ ] **Guidance settings:** change new-plant defaults. Add a plant. Expect: it uses
      them. An older plant shows "from older defaults"; apply current defaults to it.
- [ ] **Library:** browse the platform library; copy a profile; write your own; link a
      plant. Accept and dismiss suggestions.
- [ ] As Operator, in `/madmin/library_profiles`, draft, submit and publish a version.
      Expect: collectors see it.

### A7. Stock and listings — B19, B20, B24 (stock, stock-holds, listings, sale-cards, stock-import)

Signed in as Owner A.

- [ ] Add **locations** (Greenhouse, Shelf 2).
- [ ] Add a **specimen** item and a **batch** item of 20. Expect: SKUs given
      automatically.
- [ ] Receive, move, mark unavailable, record a loss and **count**. Expect: the ledger
      shows each change and the saleable count is right.
- [ ] **From the collection:** transfer a collection plant to stock; return it.
- [ ] **Hold** 2 for a buyer; release one hold, fulfil another; let a short hold expire
      (run `ExpireStockHoldsJob`). Expect: availability updates each time.
- [ ] **Download** stock as CSV. Expect: opens in a spreadsheet with the right columns.
- [ ] **Import:** download the template, fill 5 rows (one with a bad type, one with an
      existing SKU), upload. Expect: preview flags the bad rows before anything changes.
- [ ] Commit the good rows; reverse the import. Expect: stock goes back.
- [ ] **Listings:** list an item with a price and caption; change availability.
- [ ] **Sale card:** make one. Share (phone), download, copy caption, Send on WhatsApp.
      Expect: WhatsApp opens with the caption and link.
- [ ] Change the price. Expect: the card is marked out of date.
- [ ] As Owner B, open Fern Test's stock item URL. Expect: not found.

### A8. Buyers — B21 (buyers, buyer-verification, buyer-data)

- [ ] Add a buyer with name, phone and address. Add a second address; make it default.
- [ ] Add **aliases** (a WhatsApp name and a group nickname).
- [ ] **Verify the number:** send the link; open `/v/…` in the buyer window; confirm.
      Expect: the buyer shows as verified.
- [ ] Record a **consent** for marketing.
- [ ] Add a duplicate buyer and **merge** them. Expect: orders and aliases combined.
- [ ] **Export** the buyer's data. Expect: a file with their details and orders.
- [ ] **Delete** a buyer with no orders, then one with orders. Expect: the help topic's
      behaviour (orders kept, personal details removed).
- [ ] As Packer A, open Buyers. Expect: only what the help topic's "who sees what"
      allows.

### A9. Orders, payments and returns — B22, B23 (orders, order-payments, order-returns)

- [ ] **Start an order** for the buyer with two items. Reserve it. Expect: stock held.
- [ ] Change a quantity; remove a line; add delivery and a discount. Expect: totals
      right.
- [ ] **Split** the order. **Cancel** a reserved order. Expect: stock released.
- [ ] **Payment:** record a part payment, then the rest. Expect: status part-paid then
      paid; a receipt to download.
- [ ] Set a VAT number in Business details. Expect: a tax invoice is offered.
- [ ] **Void** a payment. Expect: balance back.
- [ ] **Refund** and **return** one item each way: back in stock, damaged, lost. Expect:
      stock follows.
- [ ] Download the order PDFs and check names, totals and business details.

### A10. Live sales — B25, B26, B46 (sale-sessions, quick-claim, paste-claims, closeout)

- [ ] **Session:** create one with a payment deadline and backup window. Add 3 lots.
- [ ] **Host View** as Packer A: open a lot (stock held), pick a winner, pass another.
- [ ] Record a backup bidder. Let the winner miss payment; **offer to backup**. Relist
      and return-to-stock a lot.
- [ ] **Quick Claim:** take claims by alias; a claim beyond stock goes to the
      **waitlist**.
- [ ] **Paste claims:** paste a chunk of WhatsApp group text with names, phone numbers
      and a typo. Expect: matches shown for review; unknown names flagged; nothing saved
      until confirmed.
- [ ] Paste the same text again. Expect: no double claims.
- [ ] **Closeout:** create orders from the session. Expect: unresolved names listed; the
      views (awaiting payment, expiring, backup offers, ready to pack, completed) fill
      as you pay and ship.
- [ ] Two windows: Packer A on Host View, Owner A on the session. Expect: changes show
      in the other window without a reload.

### A11. Packing and shipping — B27 (to-ship)

- [ ] Paid orders show on **To ship**. Print slips for two at once. Expect: one slip per
      page, readable.
- [ ] Mark one packed, then unpack it.
- [ ] Mark one **collected**; ship one with courier and tracking number. Expect: both
      leave To ship and reach Completed.

### A12. Business profile and buyer links — B29, B30, B45 (business-details, logo-and-links, buyer-links, whatsapp-messages)

- [ ] **Business details:** registered name, VAT number (try 9 digits: refused), bank
      details, address.
- [ ] **Logo and links:** upload a logo, add Instagram and Facebook. Expect: they show on
      buyer pages and documents.
- [ ] Open an unpaid order's **buyer link** in the buyer window. Expect: plants, total,
      EFT details with the order number as reference. No sign-in needed.
- [ ] Pay it. Reload. Expect: bank details gone; receipt download offered.
- [ ] Ship it. Reload. Expect: courier and tracking shown.
- [ ] **Turn the buyer link off.** Expect: the link stops working with a polite page.
- [ ] **WhatsApp message:** send Order, Thanks for paying and Shipped. Expect: WhatsApp
      opens pre-filled with the right total, reference and link. Edit your wording with
      `{first_name}` and `{balance}`; check they fill in.

### A13. Requests and the Wanted List — B28 (plant-requests, wanted-list)

- [ ] Record a **request** for a buyer.
- [ ] Open your **request form** (`/ask/…`) in the buyer window; submit a request.
      Expect: it appears for the seller; Owner A and Manager A get a notification.
- [ ] Add matching stock. Expect: the request shows a match.
- [ ] **Make an offer;** open `/offer/…` as the buyer; accept. Expect: an order or hold
      as the help topic says; the seller is notified.
- [ ] Withdraw an offer; close a request; keep one open.
- [ ] **Wanted List:** offer one item to several buyers at once.

### A14. Notifications — B34 (notifications)

- [ ] The **bell** shows a count after the request and offer above. Open one; mark all
      read.
- [ ] **Settings:** untick a kind for the app only. Trigger it again. Expect: no new bell
      item.
- [ ] Set the daily summary hour to the current hour; run `NotificationDigestJob`.
      Expect: one digest email in the mailbox listing care due and business items.
- [ ] Run it again. Expect: no second email the same day.
- [ ] Open the digest's **unsubscribe** link signed out. Expect: unsubscribed after
      confirming.
- [ ] **Push** on desktop Chrome: allow notifications in settings. Trigger a
      notification. Expect: a system notification appears (needs VAPID keys in the
      development credentials; skip and test in B5 otherwise).
- [ ] Set quiet hours covering now. Expect: push held, then sent after (run
      `bin/rails runner 'NotificationDelivery.release_held!'` once outside quiet hours).
- [ ] Packer A gets **no** business notifications (owners and managers only).

### A15. Installable app and offline — B35 (install-app, working-offline)

Desktop Chrome or Edge; localhost counts as a secure site.

- [ ] Today and the Sell home show the **install card**. Install. Expect: opens in its
      own window on Today.
- [ ] Dismiss the card. Expect: it stays dismissed.
- [ ] Dev tools → Network → Offline. Open a plant you viewed before. Expect: it shows.
- [ ] Log water offline. Expect: queued with a "will send" note; sent when back online.
- [ ] As Operator, turn `client.offline_queue` off in `/madmin/flags`. Reload. Expect: offline
      logging refused with a clear message; no "works offline" text.
- [ ] Change any JavaScript file while the app is open. Expect: the update banner
      appears; **Refresh** loads the new version.

### A16. Help, account export and deletion — B08, B09 (using-help, export-and-delete)

- [ ] `/help`: search for "hold". Expect: stock-holds is near the top.
- [ ] Every page you visited had a **?** link to a sensible topic.
- [ ] `/whats-new` shows the latest entries.
- [ ] **Export** Collector's account. Expect: an email with a download link; the file
      has plants, care, notifications.
- [ ] **Delete** Collector's account. Expect: signed out; signing in offers to cancel
      deletion within the grace period. Cancel it. Expect: account back.

### A17. Operator tools — B03, B04, B44

- [ ] `/madmin` and `/madmin/flags` refuse Collector (404) and work for Operator.
- [ ] Flip a flag in `/madmin/flags`. Expect: the change is in `/madmin/audit_events`.
- [ ] `/madmin/error_events` is empty locally (errors are only recorded in production).
- [ ] **Invite-only:** turn `account.invite_only` on in `/madmin/flags`. Sign up as a stranger.
      Expect: refused with the invite-only message; audit entry `account.signup_refused`.
- [ ] With it still on, sign up through a seller invitation link and through a referral
      link (`/registration/new?ref=…`). Expect: both allowed. Turn it off again.
- [ ] `bin/rails pilot:release_core` prints the released capabilities and no refusals.
- [ ] `bin/rails "pilot:enable[Fern Test]"` runs and reports nothing to enable yet.

### A18. Across the app

- [ ] Every page at 375 px: nothing cut off or overlapping; buttons big enough to tap.
- [ ] Keyboard only: tab through sign-in, a plant form and an order. Expect: visible
      focus; everything reachable.
- [ ] Forms keep what you typed after a validation error.
- [ ] Back button after a form submit doesn't re-submit.
- [ ] No page shows a Rails error screen. Check `log/development.log` for `Error` after
      the run.
- [ ] `bin/rails test` and `bin/rails test:system` pass on the commit you tested.

---

## Part B — Production

Run after `docs/runbook.md` "First deploy". Use real email addresses you control and
your own phone. Delete these test sellers and accounts before inviting real sellers,
or keep them clearly named "TEST".

### B1. Deploy and server

- [ ] `docker build .` succeeds locally (checks the PostgreSQL 18 client, `age` and
      `rclone` install).
- [ ] `bin/release` refuses with uncommitted changes, and refuses when HEAD isn't
      `origin/main`.
- [ ] `bin/release` on a green commit deploys. Expect: no downtime warnings.
- [ ] https://plants.vivumlabs.co.za loads with a valid certificate; http redirects to
      https.
- [ ] `/up` returns 200 over http and https.
- [ ] The database port is not reachable from outside (`nc -z <server-ip> 5432`
      fails).
- [ ] `bin/kamal app logs` shows Solid Queue running.
- [ ] Deploy a second time. Expect: the site stays up throughout.

### B2. Email

- [ ] Sign up with a Gmail address. Expect: verification email arrives in the inbox,
      not spam, from the configured sender, within a minute.
- [ ] Same with an Outlook or iCloud address.
- [ ] Links in the email use `https://plants.vivumlabs.co.za`.
- [ ] Resend's dashboard shows SPF and DKIM verified for `vivumlabs.co.za`.

### B3. Pilot switches

- [ ] Operator signs in and sets up two-step sign-in.
- [ ] `account.invite_only` on. A stranger's sign-up is refused.
- [ ] `bin/kamal app exec "bin/rails pilot:release_core"` releases core capabilities.
      Any refusal names a help topic that isn't reviewed: review it and run again.
- [ ] Spot-check: a seller sees Stock, Orders, Sessions, To ship, Requests; a collector
      sees Collection and Today.

### B4. Smoke test the main seller flow

With a TEST seller and a second phone as the buyer:

- [ ] Invite → accept → two-step sign-in → Sell home.
- [ ] Add 3 stock items with photos from the phone camera.
- [ ] Run a short session; paste claims; close out.
- [ ] Send the buyer the WhatsApp order message; open the link on the buyer phone.
- [ ] Record payment; buyer reloads and downloads the receipt.
- [ ] Ship with tracking; buyer sees it.

### B5. Phones

- [ ] **iPhone (Safari):** Share → Add to Home Screen. Opens full-screen on Today with
      the VIVUM icon.
- [ ] iPhone: turn on notifications from the installed app. Trigger a request. Expect:
      a notification on the lock screen.
- [ ] **Android (Chrome):** install from the card or menu; notifications work the same.
- [ ] Airplane mode: open a plant viewed before; log water; reconnect. Expect: sent.
- [ ] Deploy a new version while the app is open. Expect: the update banner; Refresh
      works.

### B6. Backups and restore

- [ ] `bin/kamal backup` finishes. Expect: a `daily/` file in the bucket; an audit entry
      `backup.completed`.
- [ ] The file can't be read without the age private key (download it and try `tar`).
- [ ] Next morning: the nightly backup ran at 01:30 UTC.
- [ ] **Restore drill** on a throwaway server (runbook, "Restore drill"). Expect:
      `bin/restore` asks for `RESTORE`; afterwards a plant's photos and an order's
      receipt open. Note the date and time taken in the build plan's B44 checklist.
      Never run `bin/restore` on the live server.

### B7. Errors and uptime

- [ ] Record a test error:
      `bin/kamal app exec "bin/rails runner 'Rails.error.report(RuntimeError.new(%(Test for sam@example.com)), handled: false)'"`.
      Expect: listed in `/madmin/error_events` with
      emails and numbers masked; operators get one email within 10 minutes.
- [ ] Trigger it again. Expect: the count goes up; no second email within the hour.
- [ ] The uptime check is green. Stop the app (`bin/kamal app stop`); expect an alert
      within the check interval. Start it again.

### B8. Privacy

- [ ] Legal pages load signed out; the privacy notice and sub-processors page match the
      providers actually in use.
- [ ] Export and delete a TEST collector account end to end, with real email.
- [ ] A buyer data export and deletion works for a TEST buyer.

---

## Part C — Sign-off

Invite the first real seller only when all of these are true:

- [ ] Part A done with no open bugs marked **Blocker** or **Major**.
- [ ] Part B done on production.
- [ ] Restore drill done and recorded.
- [ ] Attorney sign-off on `docs/popia_review.md` and the legal texts; reviewed texts
      shipped as a new version.
- [ ] Information Officer registered.
- [ ] TEST sellers and accounts removed or clearly named.

| Signed off by | Date | Commit deployed |
|---|---|---|
| | | |

---

## Bug log

Severity: **Blocker** (data loss, wrong money, privacy leak, can't complete a main
flow), **Major** (main flow works only with a workaround), **Minor** (looks wrong,
confusing wording), **Idea** (not a bug).

| # | Section | What happened | Expected | Severity | Fixed in |
|---|---|---|---|---|---|
| 1 | | | | | |
