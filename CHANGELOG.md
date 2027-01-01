# Changelog

Technical changes to VIVUM Plants, for developers and operators. The user-facing
release notes for the in-app What's new page live in [WHATS_NEW.md](WHATS_NEW.md).

Format: [Keep a Changelog](https://keepachangelog.com/en/1.1.0/). Versions are dated
releases (`YYYY.MM.DD`) once the app is deployed; until then everything sits under
Unreleased. Reference PRD requirement or decision IDs (e.g. SO02, D35) where they apply.

## [Unreleased]

### Added

- Rails 8.1 application on Ruby 4.1 and PostgreSQL 18, with Solid Queue, Solid Cache and
  Solid Cable each in their own database in development and production; jobs run inside
  Puma in development (D41).
- Authentication from the Rails 8 generator, extended with sign-up, email verification and
  database-stored sessions; passwords of at least 12 characters (D33).
- Two-step sign-in with TOTP (`rotp`) and 10 single-use, hashed backup codes; required for
  platform operators and seller owners. TOTP secrets use Active Record encryption (D34).
- `Seller` and `Membership` models with owner, manager and host_packer roles; sessions
  record the seller they act for and re-check membership on every request (SO01, SO02).
- Action Policy authorisation with user and membership context, `verify_authorized` on
  every controller, and `SellerPolicy` and `MembershipPolicy` (D35, D36).
- Madmin operator area at `/madmin`, restricted to operators with two-step sign-in;
  sessions and notifications read-only, TOTP secrets and backup codes hidden (D37).
- Noticed tables and `user.notifications`; no notifiers yet (D38).
- Refer referral tracking: `?ref=` cookie for 30 days, credited on sign-up, visit
  tracking off (D40).
- Admin seed from `user.admin_email` and `user.admin_password` credentials
  (`User.ensure_platform_operator!`).
- Email delivery through Resend in production; from address from `mailer_from` (D39).
- Tailwind CSS v4 with BasecoatUI 0.3.11 themed to the VIVUM Labs Design System; app shell
  (desktop sidebar, mobile bottom nav) and auth layout; brand fonts and icon (D42, D43).
- Action Text with Lexxy, and Active Storage.
- Gems installed for upcoming work: RubyLLM with `anthropic` and `openai`, caxlsx, roo,
  Redcarpet, Prawn, prawn-table, pdf-reader, docx (D44).
- Checks: ArchSpec architecture rules, Herb HTML+ERB lint and format, alongside RuboCop,
  Brakeman, bundler-audit and importmap audit, in `bin/ci` and GitHub Actions.
- Feature flags (B03): Flipper with the Active Record adapter, a code-owned registry of
  all 103 PRD capabilities in `config/features.yml`, `Capabilities.enabled?` implementing
  FF01's evaluation order, `requires_capability` / `capability?` helpers, the flag console
  at `/madmin/flags` behind `OperatorConstraint`, and `bin/rails capabilities:sync`
  (D46–D48).
- Audit log (B04): append-only `audit_events` with `Audit.record`; Madmin views and changes,
  flag changes (Flipper instrumentation, `FlagConsoleContext`) and account security events;
  PostgreSQL triggers via `fx` block updates and early deletes; `PurgeAuditEventsJob` purges
  after 2 years; read-only Audit Events in Madmin (D49–D52).
- Audit log keeps personal data to a minimum (D53): actor stored as an id only
  (`actor_email` column removed), attempted emails stored as HMAC fingerprints, Madmin
  changes recorded by field name with values only for allowlisted non-personal fields,
  deletes and searches recorded without record contents or search text.
- Consents (B05): append-only `consent_records` (latest record per purpose is current,
  versions code-owned in `ConsentRecord::PURPOSES`, deleted with the account) and
  `User::Consentable`; terms and privacy acceptance required on sign-up with an optional
  marketing opt-in; `require_current_consents` sends anyone without the current versions to
  `/consent_acceptance/new`; draft v0 terms and privacy notice at `/legal/terms` and
  `/legal/privacy`; Settings → Privacy (`/settings/privacy`) with one-action grant and
  withdraw and the full history; `privacy.consents` marked implemented (D54–D57).
- Seller and staff invites (B06): `Invitation` (seller and staff kinds, 14-day expiry,
  signed acceptance tokens voided by resend or revoke, accepted only by the invited verified
  email); operator seller invites in Madmin with resend, revoke and copy-link;
  `InvitationMailer`; invite page and acceptance that create the seller and owner membership
  and record the new `seller_terms` consent (owners must hold the current version); Sell area
  (`/sell`) with Members page for owners to invite, resend, cancel, change roles and remove;
  last-owner guard on `Membership`; `InvitationPolicy`; draft v0 seller terms with the POPIA
  operator agreement at `/legal/seller-terms`; `seller.workspace`, `seller.members` and
  `seller.invites` marked implemented; invitation and membership changes audited (D58–D63).
- Seller billing modes (B07): `plans` table seeded with Starter and Pro (prices, member,
  photo and AI limits, `paid_branding` entitlement column), editable in Madmin; sellers get
  `billing_mode` (pilot, comp, paid — paid blocked until Paystack), `plan` (Pro by default)
  and `free_until`; operator billing changes need `audit_reason`, stored as the audit
  event's reason; `Capabilities.entitled?` checks the seller's plan; staff invites respect
  the plan's member limit (members plus pending invites); Sell home shows the plan, owners
  see limits and an end-of-free-period notice; Madmin scope for ended free periods
  (D64–D67).
- Account export and deletion (B08): `data_requests` log for every data subject request
  (export, deletion, access, correction, objection, other) with a 30-day due date, outcome
  and handler, worked in Madmin with open and overdue scopes (PR05, D72). Settings → Account
  queues `ExportAccountJob`, which zips one JSON file per `AccountExport::SECTIONS` entry
  into private Active Storage and emails a 7-day signed download link (§26, D68). Deletion
  re-checks the password and two-step code, is refused for the last owner of a seller, ends
  every session and starts 30 days' grace; signing in offers "Keep my account"
  (`require_active_account` gate). `PrivacyHousekeepingJob` (daily) purges due accounts to
  an anonymised tombstone (`users.deleted_at`, no email, password or two-step secrets;
  "Deleted user #id" in Madmin), expires exports after 7 days and drops tombstones' consent
  records after the audit retention (PR07, D69–D71). Privacy request form on Settings →
  Privacy, public `/account-deletion` help page, `PrivacyMailer` emails, Madmin can no
  longer destroy users (D73). `rubyzip` added to the Gemfile.
- Help manual and What's new (B09): Markdown topics in `app/help` with front matter
  (audience, capabilities, prerequisites, keywords) loaded by `HelpTopic` and rendered by
  Redcarpet with escaped HTML and heading anchors; public `/help` with in-memory search
  (title, then keywords, then text) and `/help/:id`, listing only topics whose capabilities are
  live for the viewer (HM01, D74, D75). Eight first topics with phone and desktop
  screenshots from headless Chrome system tests (`bin/rails help:screenshots`, not in CI).
  `help_link` beside page headings (D78). Release check (HM02, D76, D77): a test fails when an
  implemented capability not marked `internal` has no topic; `bin/rails "help:review[id]"`
  stamps `reviewed` and a digest of the text; `FlagReleaseGuard` (production only) refuses
  global and percentage enables until the topic is reviewed, shown in the flag console.
  `/whats-new` renders WHATS_NEW.md, with `users.whats_new_seen_at` driving a dot on the link
  (D79). `help.manual` and `help.contextual` marked implemented.
- Plant records (B10): `plants` in a personal collection (D87) with a per-collection record
  number (`P-0001`, from `users.last_plant_number`, never reused, D81), five growing contexts
  (D80), TC origin, quantity, free-text tags (D85) and notes; `acquisitions` with cost in cents
  and its original currency (PL02); `plant_status_changes` history with effective date and
  reason (PL03); the `care_events` timeline with observations first and a unique per-user
  idempotency key (D82); `photos` processed on upload with libvips (upright, 2560 px long
  edge, all metadata including location stripped, JPEG), thumb and large variants, first photo
  as cover, 500-photo collector cap with warnings from 80% (OF03, D83). Collection grid and
  list with search over names, nickname, tags and record number and filters for context,
  status, TC origin and tag (UX01); permanent delete behind a warning with counts (D86).
  Offline (OF02, D84): service worker at `/service-worker.js` caches collection and plant
  pages network-first plus assets and thumbnails; observations queue in IndexedDB when
  offline and sync once via the idempotency key; the sign-in page clears cached pages.
  Plants, observations and photo files added to the account export; `purge!` removes them.
  Four help topics with screenshots; `collection.plants`, `collection.search`,
  `collection.media` and `collection.acquisition` marked implemented. App time zone set to
  Africa/Johannesburg. CI runs the offline system test in headless Chrome.
- Environments (B11): `environments` (seven fixed kinds, no nesting, optional dimensions,
  volume and photos, active or archived; EN01, D88); `environment_assignments` with dated
  stays and one open stay per plant (partial unique index), moves from the plant page or
  several plants from the environment page (EN03, D93); `plant_setups` for container, size and
  watering method from a date (PL05, D89). Moves and setup changes write `movement` and
  `setup` care events, and observations show the environment and setup on their date (D92).
  Moving into a type that implies another growing context offers to change it, once per stay
  (D91). `measurements` and `measurement_values` hold readings with unit, time and source;
  fixed metrics per kind in `Measurement::METRICS`, per-user `custom_metrics`, blanks never
  stored, range checks for typing slips (EN02, D90). Archive needs an empty environment;
  permanent delete only for one that never held a plant (D95). Photos belong to a plant or an
  environment (`photos_one_subject` check). Collection filter by environment; environment
  pages cached offline and readings queued offline through a generic `offline-form`
  controller (IndexedDB store renamed to `queue`, D94). Export sections and purge for all of
  it. Help topics `environments` and `measurements`; `collection.environments` and
  `collection.measurements` marked implemented. Shared `PhotoManaging` controller concern and
  `photos/_section` partial for plant and environment photos.
- Substrates (B12): `ingredients`, either built-in (no user, a `key`, synced from
  `db/seeds/ingredients.yml` by `Ingredient.sync_built_ins!` in `db:seed`, 42 entries,
  removed entries archived) or personal (generic or branded with a manufacturer); category,
  low/medium/high water retention and aeration labelled as guidance, particle size range in mm
  (SU01, D96, D97). Built-ins can't be edited; "Copy to mine" makes a personal copy.
  `recipes` with numbered `recipe_versions` (parts or percent, draft or ready) and
  `recipe_components`; a % version must total 100% to be ready; an unused version is edited
  in place and a change to a version a setup uses saves the next number (SU02, SU04, D98,
  D99). `Recipe::Scale` and `scale_controller.js` round each component to 50 mL (25 mL under
  1 L) and show the rounded total (SU03). `plant_setups.recipe_version_id` (restrict) with a
  picker of the newest ready version of each active recipe; the recipe page lists plants per
  version, current and past (D100). Archive used recipes and ingredients, delete unused ones
  (D101). Public share link at `/r/:token` (revocable, `noindex`, no notes or plants, needs
  the owner's `substrate.share`) on a new `public` layout; recipe search by name and
  ingredient, context and use filters; recipe and ingredient pages cached offline (D102).
  Export sections `ingredients` and `recipes`, setups export their recipe version, `purge!`
  removes them. Help topics `ingredients` and `recipes`; `substrate.ingredients`,
  `substrate.recipes`, `substrate.scaling` and `substrate.share` marked implemented. Browser
  tests for offline scaling and the recipe form in `offline_test.rb`.
- Care events (B13): `care_events` gains watering, feeding, repotting, pruning, treatment,
  inspection and custom kinds, with optional `amount` and `amount_unit` (volume for
  watering, dose for feeding and treatment), `watering_method`, `product`, `strength`,
  `target` and `label`; details that don't belong to the kind are dropped before saving
  (CA01, D104). Products, targets and custom labels are free text suggested from earlier
  entries through `<datalist>`s (D105). A **Log care** card on the plant page: Water saves at
  once, with Undo and "Add details"; other kinds open a native `<dialog>` (invoker commands,
  no JS) where every field is optional (UX02, D103). `Plant::Placement#repot!` writes one
  repotting event and a new setup in one transaction (D106). `CareLogsController`
  (`/care_logs/new`) logs one entry for several plants from an environment or the
  collection's current filters, one event per plant keyed `"<key>:<plant id>"` (D107). Care
  events and observations can be edited and deleted; movement and setup events can't, and a
  repot that made a setup keeps its date and can't be deleted (D108). Last-care summary on the
  plant page, last watering on the collection, a "not watered in N+ days" filter, and a kind
  filter on the timeline (D109). Every kind queues offline through `offline-form`, which no
  longer requires content unless `emptyMessage` is set and now takes `label` and `afterSave`
  values (D110). Export includes the new details. Help topic `logging-care`; `care.logs`
  marked implemented. Browser tests for watering and feeding offline and for Undo.
- Reminders and Today (B14): `care_schedules` (kind or custom label, once or every N days,
  weeks or months, `after_completion` or `fixed`, start date, active, paused or ended) and
  `care_tasks` (due date, snooze, state, hand-moved flag), with a partial unique index for one
  open task per schedule (CA02, CA03, D112, D118). `CareSchedule#next_due_after` keeps fixed
  weekdays and clamps months from the start date; `schedule_preview_controller.js` shows the
  same dates in the form. `care_events.care_task_id` links completed care: Done logs a linked
  event idempotently, logging care completes a matching task due within 2 days, and deleting
  that event reopens the task (D113, D114). Home is Today when `care.reminders` is on, with
  tasks grouped by kind, Done for ticked plants (`TaskCompletionsController`), Done with
  details, Skip and Snooze, and the nav item renamed (CA04, D111, D115, D116). Plant page
  Reminders card with change date, pause, resume, edit and end; duplicate check with keep or
  replace; "Repeat every…" after logging; several-plant reminders from an environment or the
  collection (D112, D120). Inactive statuses pause schedules and restoring resumes from today
  (PL03, D119). `users.time_zone`, saved from the browser's `time_zone` cookie the first time
  and editable under Account; every request runs in it (D117). Today is cached offline and its
  actions queue through `offline-form` (D120). Export section `care_schedules`. Help topics
  `reminders` and `today`; `care.reminders` marked implemented. Browser tests for Today offline
  and the date preview; the offline tests now reset the network after each test.
- Environment maintenance (B15): `environment_events` (fixed kinds plus custom label, optional
  amount with unit and dosing product, photos, idempotency key) with `environment_event_plants`
  linking the plants present on the event's date, relinked when the date changes (EN04,
  D121–D123). Log maintenance card on the environment page with `<dialog>` forms, the type's
  kinds first and the rest under More, Undo, "Add details", "Add a reading" after a water
  change, history with a kind filter, edit and delete (D122, D126). Plant timelines show the
  maintenance they were present for, with an "Environment care" filter (D124).
  `care_schedules` and `care_tasks` now belong to a plant or an environment (check
  constraints); the reminder controllers share `SubjectSchedules` and
  `SubjectSchedulePausing`, and the views moved to `app/views/schedules`. Environment tasks
  show first on Today, Done logs one environment event, logging maintenance completes a due
  environment reminder, and archiving pauses and restoring resumes them (D125). Export
  section `environment_maintenance`; deletion warning counts maintenance and reminders. Help
  topic `environment-maintenance`; `care.shared_maintenance` marked implemented. Browser test
  for a water change saved offline.
- Purchased tissue culture (B16): a TC purchase is an `Acquisition` with `tissue_culture`,
  `name`, `container_condition`, `deflasked_on` and photos (`photos.acquisition_id`, cover);
  `TissueCulture::Purchase` records it with one TC-origin plant per plantlet (up to 50),
  numbered names and the starting stage, at `/purchases` (TC01, D127). `plants.tc_stage` with
  `stage` care events from `Plant#change_stage!`, any order (TC02, D128). TC checks are
  inspections with `new_leaves`, `new_roots`, `damage`, `suspected_contamination` and
  `humidity_setup`; losses are the lost status, and the group shows arrival vs remaining
  (TC03, D129). Group actions change stage, log a check or mark ticked plantlets lost (D130).
  `TissueCulture::Suggestions` offers stage reminders by context after a stage change,
  created with `care_schedules.origin = "tc_stage"` only when ticked (TC04, D131); once
  established, `Plants::TcReviewsController` asks keep, end or replace for each (TC05, D132).
  `Plant#split!` moves part of a record's quantity into linked records (`plants.split_from_id`,
  `splitting` events), copying ticked reminders (PL06, D133). Stage changes queue offline and
  `offline-form` follows a `location` the server returns. Export includes purchase, stage,
  split and check details. Help topics `tissue-culture` and `splitting`;
  `collection.tissue_culture` marked implemented.
- Guidance settings (B17): `guidance_revisions` (append-only, numbered per user) hold the
  account's defaults; `User#guidance_defaults` is the newest, made as revision 1 with both
  off when first needed, and `#save_guidance_defaults!` adds a revision only when a value
  changes (ST02, ST03, D137). `plants.guidance_library`, `guidance_ai` and
  `guidance_revision_id` (backfilled to revision 1); `Plant::Guidance` copies the defaults
  on create, `guidance_status` gives matches, older or changed, and
  `apply_guidance_defaults!` changes only the switches (ST01, ST04, D138–D140). Splits copy
  the source's switches. Settings → Guidance (`/settings/guidance`) with the ST03 warning
  dialog and revision list; a Guidance section on the plant page with a comparison dialog;
  `GuidanceApplicationsController` applies defaults to plants chosen from the collection.
  The AI switch stays hidden until `care.ai_guidance` (D135). Export section
  `guidance_defaults` and plant guidance; help topic `guidance-settings`; new flag
  `care.guidance_settings` marked implemented.
- Library profiles (B18): `library_profiles` belong to the platform (no owner), a user, or
  (from B31) a seller (check constraint); names, synonyms, common names, family, per-context
  notes and suggested reminders (`content` jsonb) and references, shared with
  `library_profile_versions` through `LibraryProfile::Contents` (GU01, D143). Platform
  profiles publish through versions (draft, in review, published, retired; one published,
  published read-only); `#publish!` retires the previous one and mirrors the content onto
  the profile row (D141). Operators edit them at `/madmin/library_profiles`, every step
  audited (`library.*`). Collectors copy published profiles into their own library
  (independent copies) or start blank ones at `/library` (D149, D150, D153).
  `plants.library_profile_id` links to the owner's profiles only, with a name or synonym
  match offer and a picker (D151). `LibraryProfile::PlantSuggestions` gives care notes and
  pending reminders for the plant's context; accepting creates a `CareSchedule` with
  `origin: "library"`, `library_profile_id` and `library_synced_at`, replacing a reminder
  of the same kind after a comparison; `library_dismissals` hide one until the profile is
  next edited; editing a profile (`content_edited_at`) flags plants with older accepted
  reminders (D145, D152). Today asks once whether to use library suggestions
  (`users.library_choice_at`) and lists plants with suggestions to review (D146). Sample
  platform profiles seeded in development only. Export sections `library_profiles` and
  `library_dismissals`; help topics `library` and `library-suggestions`;
  `library.profiles` and `care.library_guidance` marked implemented.
- Seller stock (B19): `stock_items` (specimen or batch; per-seller `S-0001` codes from
  `sellers.last_stock_number`, or the seller's own; price and private cost in cents),
  `stock_locations`, append-only `stock_movements` (read-only once saved), `stock_balances`
  per item and location (saleable and unavailable, never negative by check constraint) and
  `stock_holds` with a required expiry (SE01, SE02, D155–D159). `Stock::Ledger` makes every
  change in one transaction that locks the item then its balances, refusing negatives,
  saleable below held, more than one specimen, and a second hold on a specimen; it records
  receipts, moves, unavailable and available again, losses, counts (adjustments), holds,
  releases, expiries and fulfilments (D160). `ExpireStockHoldsJob` runs every 5 minutes.
  `StockItemPolicy`: owners and managers manage; host/packers move, mark and record losses
  and never see prices or costs (D161). `Stock::Transfer.from_plant!` moves a plant to stock
  as a linked specimen (new plant status `moved_to_stock`); fulfilling it marks the plant
  sold, and the moving member can take it back (SE04, D162). Item photos count against the
  seller's plan (`Photo.quota_for_seller`); CSV downloads of stock and movements (D163).
  Sell → Stock and Locations pages; help topics `stock` and `stock-holds`; `seller.stock`
  and `seller.reservations` marked implemented.
- Listings and sale cards (B20): `listings` (per-seller `L-0001` references from
  `sellers.last_listing_number`, own title and price, optional shown-quantity cap, chosen
  item photos, details and caption; draft, active, paused, ended; one live listing per
  item by partial unique index). A listing never holds stock: it shows the item's
  available stock, reads as sold out at 0, and ends when its specimen is fulfilled (SE03,
  SE04, D164, D165). `sellers.listing_details` defaults collection and delivery details;
  captions follow a template until written (D168). `SaleCard::Renderer` draws square and
  Status cards with libvips (photo, name sized or shortened so the price always shows,
  price, size and business name); `sale_cards` store the title, price and photo shown,
  so `#stale_reason` flags changes (SE07, D166, D167). `share_controller.js` uses the Web
  Share API with the card file, with Download, Copy caption and a wa.me link (SE08, D169).
  Cards count against the seller's photo limit and `DeleteOldSaleCardsJob` removes them
  after 90 days (D170). The Docker image installs `fonts-dejavu-core` for card text. Help
  topics `listings` and `sale-cards`; `seller.listings`, `seller.sale_cards` and
  `whatsapp.share` marked implemented. On macOS, forked test workers draw a stand-in for
  card text, since CoreText crashes after fork; CI on Linux renders real text. Views
  added in B17–B19 are now formatted with `herb format`.
- Buyers, aliases and phone verification (B21): `buyers` (seller-scoped, phone in E.164
  unique per seller with local 0… numbers normalised to +27, optional email, contact
  preference, verification); `buyer_addresses` (SA structured, one default);
  `buyer_aliases` linked to a buyer only by hand; `buyer_verifications` (single-use,
  7-day links stored as a SHA-256 digest, revoked when the number changes); append-only
  `buyer_consents` for WhatsApp messages and marketing (BY01–BY03, D171–D175). Sell →
  Buyers with search by name, alias or phone, CSV download, merge (D178) and owner-only
  JSON export and deletion that anonymises the buyer and their hold text (PR05, D177).
  "Send verification link" redirects to wa.me; the public `/v/:token` page masks the
  number, names the seller as responsible party and records the buyer's consents.
  `stock_holds` gain `buyer_id` and `buyer_alias_id`; holds pick a buyer or alias.
  Host/packers see names and add aliases only (D176). `seller.buyers`,
  `buyer.phone_verification` and `privacy.buyer_dsr` marked implemented; help topics
  `buyers`, `buyer-verification` and `buyer-data`.
- Orders, holds and cancellations (B22): `orders` (seller and buyer, O-0001 numbers from
  a per-seller counter, source, state separate from payment state, one hold expiry,
  pickup or shipping with a JSON copy of the buyer's address, shipping fee, discount with
  reason, buyer name snapshot) and `order_lines` (stock item, optional listing, quantity,
  agreed and current unit price, price reason, cancel reason, stock hold) (SE05, SE06,
  D179–D186). `Order::Reserving` locks the order and its items in id order and drives
  `Stock::Ledger`: reserving is all or nothing, updating the hold moves current holds
  and re-holds expired lines, a repeated cancel is a no-op, and fulfilling an unpaid order
  needs confirmation. `Stock::Ledger#hold!` takes a `reference`, and gains `extend!` and
  `let_go!`; an order's holds can't be released or fulfilled from the stock page. Sell →
  Orders with state filters, search by number, buyer or item, orders and lines CSV; buyer
  pages list orders and the buyer export includes them (D187). Deleting a buyer needs
  their open orders closed and leaves orders unchanged; `PrivacyHousekeepingJob` deletes
  buyer addresses unused on an order and unedited for 12 months (`last_used_at`, D188).
  Owners and managers only (D185). `seller.orders` marked implemented; help topic
  `orders`, and `buyer-data` updated.
- Manual payments, returns, receipts and VAT invoices (B23): `sellers` gain legal name,
  VAT number (10 digits starting with 4), address, phone and contact email, set by owners
  on Sell → Business details (D193). `order_payments` (payments and refunds, never edited,
  voided with a reason) drive `orders.payment_state` (unpaid, part paid, paid, overpaid);
  refunds can't exceed what's paid, and after a receipt a refund also lowers what's due
  (PY03, D189, D194, D197). `order_documents` hold receipts, tax invoices (15% VAT,
  rate stored) and credit notes as frozen JSON copies, numbered from one gap-free
  per-seller counter (R-, INV-, CN-), shown as a page and a Prawn PDF; a receipt is issued
  once on full payment and then locks the order's lines and prices; VAT sellers' refunds
  after a tax invoice issue a credit note (RC01, D08, D191, D192, D195). `stock_holds.pinned`
  keeps holds on orders with a payment from expiring; such orders and overpaid ones show
  under Needs review (D190). `order_returns` and a `return` ledger movement put returned
  units back as saleable or unavailable, or record them lost (SE06, D196). Cancelling needs
  payments refunded first. Payments, documents and returns CSVs; buyer export includes
  payments and documents. `payments.manual`, `seller.receipts` and `seller.vat_invoices`
  marked implemented; help topics `order-payments`, `order-returns` and `business-details`.
- CSV stock import with preview (B24): `stock_imports` (I-0001 per seller from
  `sellers.last_import_number`) read a UTF-8 CSV or .xlsx (roo), at most 2 MB and 2,000
  rows, into rows with per-row errors and warnings; the file itself isn't stored, only its
  SHA-256 checksum (IM01, D202–D204, D207). Unknown locations, repeated SKUs, invalid
  amounts, specimens with a quantity other than 1, and existing SKUs without "Add to
  existing" are errors; with it, existing rows only receive quantity (D199–D201).
  `StockImport#commit!` rechecks every row and creates items and `receipt` movements
  through `Stock::Ledger` in one transaction, once; a file already imported needs
  confirmation (IM02, D205). `#reverse!` writes `loss` movements and archives emptied
  created items, all or nothing, while every imported unit is still available (D206).
  Previews expire after 24 hours (`StockImport.expire_stale!`, hourly). Owners and
  managers only; `seller.csv_import` marked implemented; help topic `stock-import`.
- Live sale sessions (B25, LS01–LS04, D209–D218): `sale_sessions` (draft, live, paused,
  closed) need a payment deadline and backup window in hours before going live, prefilled
  from the seller's last session (D14, D210). `sale_lots` open with a pinned
  `StockHold` (`Stock::Ledger#hold!` gains `pinned:`); `SaleLot#win!` swaps it for the
  winner's hold, which lasts to the deadline plus the backup window, in one transaction,
  and `#pass!` releases once (D211, D212). After a missed payment `#transfer_to_backup!`,
  `#relist!` or `#return_to_stock!`; `ExpireStockHoldsJob` marks lots and claims whose
  hold ran out as returned (D213). Quick Claim: `sale_claim_items` at a fixed price and
  `sale_claims`, held in order or numbered on a waitlist, offered by hand (D214, D215).
  Host View at `/sell/sessions/:id/host` for owners, managers and the session's
  host/packer (`SaleSessionPolicy`, D217). Names typed by the host become aliases in the
  session's group. Results CSV, audit events, buyer merge, data export and deletion
  cover lots and claims. `sales.*` flags marked implemented; help topics
  `sale-sessions` and `quick-claim`.
- Sale Closeout (B26, SC01, SC02, D219–D228): `orders.sale_session_id`,
  `order_lines.sale_lot_id` and `sale_claim_id`, and the `live_sale` order source.
  `SaleSession::Closeout` groups pending won lots and held claims by buyer; Create orders
  (`/sell/sessions/:id/closeout`) adds them to the buyer's unpaid order for the session or a
  new reserved one, each line taking over the result's hold (the unique
  `order_lines.stock_hold_id` stops duplicates). Unlinked aliases wait in Unresolved;
  `Sell::BuyersController#create` takes `alias_id` to add and link a buyer. Views for
  awaiting payment, expiring (24 hours), backup offers, ready to pack and completed, with a
  CSV of each. `SaleLot#transfer_to_backup!` cancels an ordered winner's line and adds the
  backup's to their session order (D223). `Order#split!` and line cancellations record the
  previous and new totals; live sale orders with payments refuse both (D224, D225).
  Cancelling a live sale line returns its lot or claim. A paid result no longer shows as a
  missed payment. A lot of several plants needs a bid that splits evenly into cents.
  `OrderScoped` now redirects back to the referring page. `seller.closeout` marked
  implemented; help topic `closeout`.
- To ship and order slips (B27, PK01, PK02, D239–D244): `orders.packed_at` and
  `packed_by_id`; `Order::Packing` with the `to_ship` scope (reserved, paid or overpaid,
  oldest first payment first) and audited `pack!`/`unpack!`. Sell → To ship
  (`/sell/to-ship`) for owners and managers, with packed, slip and shipped/collected
  actions; slips at `/sell/orders/:id/slip` and Print all at `/sell/to-ship/slips` use a
  bare `print` layout and show no prices. Pickup orders are listed with `shipping.pickup`,
  and courier and tracking fields need `shipping.manual`. `seller.packing`,
  `shipping.pickup` and `shipping.manual` marked implemented; help topic `to-ship`.
- Business profile, logo and links (B29, BR01, D250–D258): `Seller::Identity` with a
  logo (`has_one_attached :logo, dependent: false`, fitted into 800 px and stored as PNG)
  and Instagram, Facebook, YouTube and WhatsApp links, each with a show toggle and stored
  as a clean URL or +27 number; `sellers.card_link` picks the one link on sale cards.
  Business details is now Business profile (owners only, audited). Sale cards draw the logo
  beside the name and card link and store `business_label` and `logo_blob_id`, so a change
  flags them stale. Receipt snapshots keep the logo blob and shown links; the PDF draws
  them. Slips show the logo. `seller.profile`, `seller.logo` and `seller.social_links`
  marked implemented; help topic `logo-and-links`.
- Buyer links (B30, WB01, D259–D268): `order_links` with an encrypted random token and a
  SHA-256 lookup digest, one active link per order (partial unique index). `/o/:token`
  shows the order to the buyer without signing in: items and total, EFT bank details and
  the reference while unpaid, status, courier and tracking once shipped, and the receipt
  PDF at `/o/:token/receipt`. Only the first name and delivery town are shown; pages are
  noindex, no-store and no-referrer. A link works while the order is open and for 90 days
  after it ships, is collected or is cancelled. Copy buyer link on the order, To ship and
  Closeout; New buyer link revokes the old one; both audited. Bank details on Business
  profile, with the account number encrypted. `buyer.order_link`, `buyer.receipt_link` and
  `buyer.tracking_link` (now depending on `shipping.manual`) marked implemented; help topic
  `buyer-links`.
- WhatsApp message links (B45, D269–D276): `Order::WhatsappMessage` fills the seller's
  order, thanks-for-paying or shipped template and opens `wa.me` to the buyer's number.
  The order page offers the message that fits the order's state; To ship lists orders
  shipped today with the shipped message. `Sell::Orders::WhatsappMessagesController`
  audits each tap as `order.whatsapp_message_opened` and redirects to WhatsApp (Brakeman
  redirect warning ignored in `config/brakeman.ignore`). `Seller::Messages` stores only
  changed templates in `sellers.message_templates` (jsonb), refuses unknown placeholders
  and is edited by owners on Business profile (audited `seller.messages_changed`). New
  `whatsapp.message_links` flag, depending on `buyer.order_link`; help topic
  `whatsapp-messages`.
- Paste-to-claims (B46, D277–D284): `SaleSession::PastedClaims` reads messages copied from
  a WhatsApp group (iPhone, Android and older Android copy formats), finds a claim item by
  stock code or its session number (new `sale_claim_items.number`, shown as `#3`) with an
  optional `x2` quantity, and matches the sender by phone to a buyer or by name to an alias
  in the session's group, otherwise a new alias on Confirm. `Sell::SaleSessions::ClaimPastesController`
  renders a review table (nothing written) and Confirm claims the ticked rows in message
  time order through `SaleClaimItem#claim!`, audited with `pasted: true`. The message time
  and sender become the claim's `message_reference`, so a repeated message is skipped. The
  pasted text isn't stored, and the `pasted` parameter is filtered from logs. New
  `sales.paste_claims` flag, depending on `sales.quick_claim`; help topic `paste-claims`.
- Plant requests, offers and Wanted List (B28, D285–D292): `PlantRequest` (open, fulfilled,
  closed; closes 90 days after it's made or kept open, via the daily
  `PlantRequest.close_expired!` recurring command) and `PlantOffer` (one stock item, price,
  quantity, expiry and hold hours; encrypted token with a SHA-256 digest). Owners and
  managers record requests under Sell → Requests; `PlantRequest#suggestions` ranks in-stock
  items by same form, price within budget and enough units. `PlantOffer#accept!` adds the
  item to the buyer's unpaid `request` order (or a new one) and reserves it through
  `Order::Reserving`, so expired, withdrawn or sold-out offers reserve nothing. Public
  `RequestFormsController` (`/ask/:token`, rate limited, honeypot, consent recorded as a
  `whatsapp_messages` buyer consent) matches the number to a buyer or creates one;
  `PlantOffersController` (`/offer/:token`) shows and accepts an offer. The Wanted List
  (`Sell::WantedListController`) groups open requests by plant and form and makes one offer
  per ticked request. New `stock_items.form` and `sellers.request_form_token`; buyer merge,
  export and deletion include requests. The `requests.*` flags are implemented, plus a new
  `stock.form` flag; Brakeman's `link_to` warning on the `wa.me` offer link is ignored with a
  note. Help topics `plant-requests` and `wanted-list`.
- Notifications (B34, D293–D300): `Notification::Dispatch` creates one Noticed
  `VivumNotifier` event per occurrence, claims a `NotificationDelivery` per user, channel
  and key (unique, so retries and repeat runs send nothing more), audits
  `notification.created`, and queues `WebPushJob` for users who want push, held until their
  quiet hours end. Seller notifications (request from the form, offer accepted, order paid in
  full, holds ending within 24 hours via the hourly `HoldsExpiringJob`) go to owners and
  managers only. `NotificationDigestJob` runs every 15 minutes and, at each user's digest
  hour in their timezone, adds the in-app care summary and sends `DigestMailer.daily` (due
  and overdue tasks by plant and task name, unread seller notifications, no notes; skipped
  when empty) with a `List-Unsubscribe` one-click link (`/digest/unsubscribe/:token`,
  `generates_token_for` bound to the email address). Users gain `notification_preferences`
  (only switched-off choices stored), `digest_hour`, `quiet_start_hour` and
  `quiet_end_hour`; Settings → Notifications edits them. `PushSubscription` stores each
  browser's endpoint and keys; web push is sent with VAPID keys from the `web_push`
  credentials (`web-push` gem) and a subscription the browser reports gone is removed. The
  service worker shows pushes and opens their page. Notifications and deliveries are purged
  after 90 days. New `notifications.in_app` flag; `notifications.email_digest` and
  `notifications.web_push` (which also needs `client.pwa`) are implemented. Account export
  includes notification settings, push devices and notifications. Help topic
  `notifications`.
- Installable app (B35, D301–D308): a real web app manifest at `/manifest.json` (VIVUM
  Plants / VIVUM, forest green and cream, standalone, start on Today, shortcuts to Sell,
  Collection and Notifications) with 192, 512, maskable and Apple touch icons rendered from
  `icon.svg` into `public/icons/`, linked only while `client.pwa` is on. `lib/app_updates`
  registers the service worker as `/service-worker.js?offline=on|off` from the
  `vivum-offline` meta tag; with `client.offline_queue` off the worker caches nothing and
  clears its caches, and `offline_form_controller` says the device is offline instead of
  queueing, while already-queued entries still sync. New versions no longer `skipWaiting` on
  install: a "new version is ready" banner (`#app-update`) hands over on Refresh, and pages
  without it leave it waiting. The install card (`install_card_controller`, on Today and the
  Sell home) uses the browser's `beforeinstallprompt`, shows Add to Home Screen steps on iOS,
  hides for 30 days on Not now, and inside the installed app becomes a one-time push card;
  push subscribing moved to `lib/push.js`. Cache names move to v2. `client.pwa` and
  `client.offline_queue` are implemented. Help topic `install-app`; `working-offline` now
  also needs `client.offline_queue`.
- Pilot readiness (B44, D309–D316): `config/deploy.yml` for one Hetzner server (app with
  Solid Queue in Puma, PostgreSQL 18 accessory, kamal-proxy SSL, images on ghcr.io, `/up`
  excluded from the SSL redirect); `.kamal/secrets` reads only from the environment and
  `config/master.key`. `bin/release` deploys only when the tree is clean, HEAD is
  `origin/main` and CI on that commit passed. The image installs the PostgreSQL 18 client
  from the PGDG repository, `age` and `rclone`. `Backup` (nightly `BackupJob`, `bin/backup`,
  `bin/kamal backup`) dumps the four databases and tars storage, encrypts with age to the
  credentials' public key and uploads to an S3-compatible bucket with 14-day daily and
  6-month monthly pruning; `bin/restore` restores one. `ErrorEvent` records exceptions from
  Rails' error reporter in production (fingerprinted, counted, emails and numbers masked,
  context filtered), lists them in Madmin, emails operators at most hourly
  (`ErrorDigestJob`) and purges them after 90 days. New internal `account.invite_only`
  flag: sign-up then needs a pending invitation for the email or a referral cookie, and
  refusals are audited. `Pilot.release_core!` and `Pilot.enable!` with `pilot:release_core`
  and `pilot:enable[seller]` tasks. Public `/legal/sub-processors` page from
  `config/sub_processors.yml`; the privacy notice names EU hosting and the s72 basis.
  `docs/runbook.md` and `docs/popia_review.md`.
- Git `pre-push` hook (`.githooks/pre-push`, installed by `bin/setup`) running Brakeman,
  bundler-audit with `--update`, and importmap audit before each push.
- Docs: PRD v1.3 and the decision log (D01–D44).

### Fixed

- Photos, sale cards and logos failed with `uninitialized constant Vips`: image_processing
  2.x no longer depends on ruby-vips, so `ruby-vips` is now in the Gemfile.
- System tests failed in teardown on Chrome 158 (`* is not a valid URL`): Capybara 3.40's
  reset now clears the app server's origin instead of `*`.
- Editing a plant or an environment was refused ("You don't have access to that"): Action
  Policy has no default `edit?` rule. `PlantPolicy` (and so `EnvironmentPolicy` and
  `RecipePolicy`) now aliases `edit?` to `update?`, with tests for both edit pages.

- Layout `<body>` offline-sync attributes rewritten for the Herb rule against ERB output in
  attribute position.
- A new version found on the sign-in page took over at once and reloaded whatever page was open
  by then, which could cancel the next page someone opened after signing in. It now waits, and
  the "new version is ready" banner offers it after signing in, also on pages opened through
  Turbo (D306). This was behind the offline browser test that failed now and then in CI.
- An offline browser test tapped Discard while the page was still redrawing, missed it, and left an
  entry waiting that failed the next test too. It now waits for the redraw, and every offline test
  clears its waiting entries. When an offline test fails, it prints what the page was doing
  (`test/test_helpers/offline_report.rb`), without cookies, tokens or field contents.
- Security advisories: bootsnap 1.27.2, nokogiri 1.20.0 and pdf-reader 2.19.0.
- Ruby 4.1.0 everywhere: `mise.toml` said "latest" while CI and production used 4.0.10. The
  production image now leaves out the test gems too (`BUNDLE_WITHOUT`): one of them, rubydex, has no
  build for Ruby 4.1 yet and would need Rust in the image.

### Configuration

- Production domain `plants.vivumlabs.co.za`: host allowlist (except `/up`), `assume_ssl`,
  `force_ssl`, mailer link host, and Kamal proxy with Let's Encrypt (D32).
- Development runs on port 3001; `bin/dev` starts web and the Tailwind watcher via
  `Procfile.dev`.
- Development catches emails with `letter_opener_web` and shows them at `/letter_opener`
  (mounted in development only) instead of failing silently against SMTP on localhost.
- Production database password from `VIVUM_PLANTS_DATABASE_PASSWORD` or `db.password` in
  credentials.
- Fixed, non-secret Active Record encryption keys for development and test only; production
  keys must be added to credentials.
- `code` added to filtered log parameters.

### Not done yet

- Kamal server address and image registry are placeholders; production database not set up.
- Operator audit log for Madmin changes (O14).
- Production Active Record encryption keys in credentials.
