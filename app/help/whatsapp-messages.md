---
id: whatsapp-messages
title: WhatsApp messages to buyers
summary: Open WhatsApp to a buyer with the order, a thank-you or the tracking already written.
audience: seller
capabilities: [whatsapp.message_links, buyer.order_link, seller.orders]
prerequisites: [buyer-links, business-details]
keywords: [whatsapp, message, wa.me, send, buyer, template, order message, payment, thank you, shipped, tracking, courier]
reviewed: 2026-12-11
reviewed_digest: 9ad462503513005a0b91cac933332770d19a201c8a6db82b17f58ba46f892538
---

An order has a button that opens WhatsApp to the buyer with a message already written.
Check it, change anything you like, and send it from your own WhatsApp. VIVUM never sends
messages for you.

The button gives the message that fits the order:

- **Order:** while it's waiting for payment, the total, the order number to use as the EFT
  reference and the buyer link.
- **Thanks for paying:** once it's paid in full, a thank-you with the buyer link, where
  the receipt is.
- **Shipped:** once it's shipped, the courier, tracking number and buyer link.

After you mark orders shipped on **To ship**, they're listed under **Shipped today** with
a button to send each buyer the shipped message.

The button only appears when the buyer has a phone number. Owners and managers can use
it; host/packers can't. VIVUM can't tell whether you sent the message, so it records that
you opened it.

## Your wording

Owners can change each message in **Sell → Orders → Business profile**, under
**WhatsApp messages**. Use these placeholders, and VIVUM fills them in for each order:

- `{first_name}`: the buyer's first name
- `{business}`: your business name
- `{reference}`: the order number, like O-0012
- `{total}` and `{balance}`: the order total and what's still to pay
- `{link}`: the buyer link
- `{courier}` and `{tracking}`: the courier and tracking number

Anything else in curly brackets is refused when you save. Empty a message, or choose
**Reset to default**, to go back to VIVUM's wording.
