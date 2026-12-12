# Production runbook (pilot)

How VIVUM Plants runs in production for the pilot (B44, D309–D316). One Hetzner server runs
the app (Puma with Solid Queue inside) and PostgreSQL 18, deployed with Kamal. Images are
stored in GitHub Container Registry.

## What only the founder can do

These need accounts, money or legal sign-off, so they're not in code:

1. **Server.** Create a Hetzner Cloud server (Ubuntu 24.04, about 4 vCPU and 8 GB, for
   example CPX31 in Falkenstein or Helsinki). Turn on **Backups** for it (daily, kept 7
   days). Add your SSH key. Allow inbound 22, 80 and 443 only.
2. **DNS.** Point `plants.vivumlabs.co.za` (an A record) at the server's IP.
3. **Registry token.** Create a GitHub token with `write:packages`.
4. **Backup bucket.** Create a Cloudflare R2 bucket (EU jurisdiction) and an API token that
   can read and write only that bucket. If you use Backblaze B2 instead, change
   `config/sub_processors.yml` and the privacy notice to say so.
5. **Backup key.** Run `age-keygen -o vivum-backup.key` on your own machine. Keep the file
   offline, with a second copy somewhere safe: without it no backup can be restored. Only
   the public key (`age1…`) goes into credentials.
6. **Uptime check.** Add a free check (for example UptimeRobot or Better Stack) on
   `https://plants.vivumlabs.co.za/up` every 5 minutes, alerting your email.
7. **Attorney.** Send `docs/popia_review.md` with the privacy notice, terms and seller terms.
   No real buyer data goes in until the attorney has signed off (D26, D314).
8. **Information Officer.** Register with the Information Regulator (D26).

## Credentials

`bin/rails credentials:edit` (production uses `config/master.key`). Add:

```yaml
user:                # the platform operator account made by db:seed
  admin_email: ...
  admin_password: ...
db:
  password: <the database password>
resend:
  api_key: re_...
mailer_from: "VIVUM Plants <hello@vivumlabs.co.za>"
web_push:            # from: bin/rails runner 'k = WebPush.generate_key; puts k.public_key, k.private_key'
  public_key: ...
  private_key: ...
  subject: hello@vivumlabs.co.za
backup:
  age_recipient: age1...
  provider: Cloudflare
  endpoint: https://<account id>.eu.r2.cloudflarestorage.com
  bucket: vivum-backups
  access_key_id: ...
  secret_access_key: ...
```

## Machine that deploys

```bash
export VIVUM_SERVER_IP=<server ip>
export KAMAL_REGISTRY_PASSWORD=<github token>
export VIVUM_PLANTS_DATABASE_PASSWORD=<same as db.password in credentials>
```

`.kamal/secrets` reads these and `config/master.key`. Never commit values.

## First deploy

1. `bin/kamal setup` installs Docker, starts the database accessory, builds and pushes the
   image, and boots the app. `db:prepare` runs on boot and creates the four databases.
2. Seed the platform data once (the plans, the library and the operator account):
   `bin/kamal app exec "bin/rails db:seed"`.
3. Sync the flags: `bin/kamal app exec "bin/rails capabilities:sync"`.
4. Turn on invite-only sign-up first: in `/madmin/flags`, enable `account.invite_only`
   for everyone.
5. Release the core features: `bin/kamal app exec "bin/rails pilot:release_core"`. It lists
   any it refused because their help topic isn't reviewed. This includes `client.pwa` and
   `client.offline_queue`; without them offline reading and the installable app stay off.
6. Run the first backup by hand: `bin/kamal backup`. Then do the restore drill.
7. Check `https://plants.vivumlabs.co.za/up`, sign in as the operator, and open
   `/madmin/error_events`.

## Every deploy

Push to main, wait for CI, then run `bin/release`. It refuses if there are local changes,
if HEAD isn't `origin/main`, or if CI on that commit hasn't passed. Migrations run on boot.

## Pilot sellers

1. Invite the seller from `/madmin/invitations` (seller invitation).
2. Once they've created their workspace, turn on the pilot features for them:
   `bin/kamal app exec 'bin/rails "pilot:enable[Seller name]"'`. Today this does nothing,
   because no pilot-stage feature is built yet; later, `KEYS="payments.yoco"` limits it.
3. Collectors join through an invitation or a seller's or collector's referral link
   (`?ref=CODE`) while invite-only is on.

## Backups

- Hetzner backs up the whole server daily.
- `BackupJob` runs at 01:30 (server time, UTC) and uploads
  `daily/vivum-YYYY-MM-DD.tar.age`, plus `monthly/vivum-YYYY-MM.tar.age` on the 1st. Dailies
  older than 14 days and monthlies older than 186 days are deleted. A failure shows in
  `/madmin/error_events` and the error email. Each success writes a `backup.completed`
  audit event.
- Run one now: `bin/kamal backup`.

### Restore drill (do it once before the pilot, then every quarter)

1. Create a throwaway Hetzner server and deploy to it with `VIVUM_SERVER_IP` set to it
   (and a different `proxy.host`, or none).
2. Download the latest daily from the bucket and copy it and `vivum-backup.key` to the
   server.
3. `bin/kamal app exec --interactive "bin/restore /path/vivum-YYYY-MM-DD.tar.age /path/vivum-backup.key"`
   and type `RESTORE`.
4. Sign in, open a plant with photos and an order with a receipt. Note the date and how long
   it took in the build plan.
5. Delete the throwaway server and the copied key.

## Errors and uptime

- Errors are recorded in `error_events` (one row per distinct error, counted) and listed at
  `/madmin/error_events`. Operators get at most one email an hour about new ones. Rows are
  deleted 90 days after they were last seen.
- The uptime check calls `/up`, which answers 200 when the app has booted. A database outage
  shows up as errors on every other page.

## Moving to South Africa (before public launch)

Create the SA server, deploy to it with `bin/kamal setup`, stop the app on Hetzner, take a
backup, restore it on the SA server, switch DNS, then update `config/sub_processors.yml`, the
privacy notice (new version) and `docs/popia_review.md`.
