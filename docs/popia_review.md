# POPIA review pack (pilot)

For the external privacy attorney (D26, D314). It describes what VIVUM Plants holds during the
pilot, why, where, for how long and who else processes it. Read it with the draft privacy
notice (`/legal/privacy`), terms of use (`/legal/terms`), seller terms with the operator
agreement (`/legal/seller-terms`) and the sub-processor list (`/legal/sub-processors`).

**Asked of the attorney:** confirm or change the open values in "Retention" and "Questions",
review the three legal texts and the operator agreement, and confirm that the EU hosting
basis in "Cross-border transfers" is sound. The legal texts are draft v0; once reviewed they
ship as a new version and every user accepts them again (D55, D57).

## Who is responsible

- **Responsible party:** VIVUM Labs, which runs VIVUM Plants.
- **Information Officer:** the founder, registered with the Information Regulator (D26).
- **Sellers** are responsible parties for their own buyers' information. VIVUM processes it
  for them as an operator under the operator agreement in the seller terms (PR01, D60).

## The pilot

5–10 invited sellers and the collectors they invite (D25, D315). Sign-up is invite-only:
an invitation or a referral link. Seller features run for invited sellers; payment, WhatsApp,
AI and courier integrations are not live in the pilot (D248), so those providers receive
nothing.

## What we hold, and why

| Group | What | Why (POPIA s11) |
|-------|------|------------------|
| Accounts | Email address, password hash, two-step secrets and hashed backup codes, timezone, sessions (IP address and browser), notification choices, push subscriptions | Run the account and keep it secure (contract; legitimate interest in security) |
| Consents | What was accepted or turned on, version, when, IP address and browser | Prove consent (s11(1)(a), s69) |
| Collection | Plants, care, photos (location data stripped, D83), environments, readings, recipes | The service the collector asked for (contract) |
| Sellers | Business name, legal name, VAT number, members and roles, stock, sales, orders, receipts | The service the seller asked for (contract); tax records (legal obligation) |
| Buyers (seller's data) | Name, WhatsApp number, delivery address, order and payment records, plant requests, buyer consents | Processed for the seller as operator (s20, s21) |
| Notifications | In-app notifications and delivery records | Tell people what they asked to hear about (contract) |
| Security records | Audit log: actor id, action, target, IP, browser; attempted emails only as keyed fingerprints (D53) | Security and accountability (legitimate interest) |
| Errors | Error class, filtered context, short message with emails and numbers masked (D312) | Keep the service working (legitimate interest) |
| Backups | Encrypted copies of all of the above (D311) | Recover from loss (legitimate interest; s19 safeguards) |

No special personal information (s26) is asked for. The draft terms say account holders
must be 18 or older, or have a parent's or guardian's permission; **please confirm this
against s34–s35.**

## Where it's held

- **Hosting:** Hetzner Online GmbH, one server in Germany or Finland, with Hetzner's own
  daily server backups (D309, D310).
- **Backups:** encrypted with age before they leave the server; the key is held offline by
  the founder, so the storage provider (Cloudflare R2, EU jurisdiction) can't read them.
- **Email:** Resend, in the United States.
- **Push:** the browser's own push service, only for people who turn push on; the
  notification text is encrypted in transit.

The full, maintained list is `config/sub_processors.yml`, shown at `/legal/sub-processors`.

## Cross-border transfers (s72)

During the pilot all data is stored in the EU. The proposed basis is s72(1)(a): the GDPR
gives an adequate level of protection, and Hetzner and Cloudflare process under GDPR data
processing agreements. Resend (US) processes email under its data processing agreement with
standard contractual clauses. Hosting moves to a South African server before public launch
(D310), after which only email (and backups, if they stay in the EU) leave the country.
**Please confirm this basis and whether the privacy notice wording is enough.**

## Retention

| What | Kept | Status |
|------|------|--------|
| Accounts | While open; deletion after a 30-day grace leaves an anonymised tombstone (D69, D70) | Built |
| Consent records | 2 years after the account closes, as proof (D70) | Confirm (O13) |
| Audit log | 2 years (D52) | Confirm (O14) |
| Sessions | Until signed out, or 30 days without use (D318) | Built |
| Notifications and delivery records | 90 days (D299) | Built |
| Error records | 90 days after last seen (D312) | Built |
| Backups | Server backups 7 days; offsite daily 14 days, monthly 6 months (D311) | Confirm (O5) |
| Exports | Download link valid 7 days, then deleted (D68) | Built |
| Buyer addresses | Redacted after 12 months unused (`BuyerAddress.redact_unused!`) | Built; confirm (O13) |
| Raw provider payloads | 90 days (not used in the pilot) | Confirm (O13) |
| Orders, tax invoices and receipts | 5 years (D188) | Confirm |
| Data subject requests | Answered within 30 days (D72) | Confirm (O13) |

Deleting an account never deletes a seller's business records (D71). Deleting a buyer
(at the seller's request, or the buyer's own through the seller) wipes their contacts,
addresses, consents and plant requests and leaves an anonymised "Deleted buyer" record.
Orders are the seller's records, kept for 5 years with their own copy of the name and
address (PR07, D188), so open orders must be closed first (D177).

## Data subject rights

- Access and portability: Settings → Account → Export (JSON zip, D68).
- Deletion: Settings → Account → Delete account (D69), public steps at `/account-deletion`.
- Correction, objection and anything else: Settings → Privacy → Make a privacy request,
  logged with a 30-day due date (D72).
- Consents can be withdrawn on Settings → Privacy, taking effect at once (D56).
- Buyers exercise their rights through the seller; sellers have export and erasure tools.

## Security (s19)

TLS everywhere with HSTS; passwords hashed with bcrypt; two-step sign-in required for
sellers' owners and operators (D34); secrets encrypted at rest with Active Record
encryption; every action authorised by policy; append-only audit log (D50); offsite backups
encrypted; the server only open on SSH, HTTP and HTTPS; no third-party analytics or error
tracking. Breaches are notified to the Regulator and to affected people as s22 requires,
led by the Information Officer.

## Questions for the attorney

1. Is s72(1)(a) with GDPR DPAs a sound basis for the pilot's EU hosting and Resend in the US?
2. Confirm the open retention values above (O5, O13, O14).
3. Is the operator agreement in the seller terms enough for sellers' buyer data (s21)?
4. Do buyer consents for WhatsApp messages, recorded by the seller's request form, meet s69
   for direct marketing, or only for service messages?
5. Anything the privacy notice must add before real buyer data goes in.
