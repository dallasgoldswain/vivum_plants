# Message on WhatsApp (B45, D270, D275): opens wa.me to the buyer with the seller's message
# filled in. VIVUM can't see whether it was sent, so each tap is audited as a message opened.
class Sell::Orders::WhatsappMessagesController < Sell::BaseController
  include OrderScoped
  requires_capability "whatsapp.message_links"

  def create
    kind = params[:kind].to_s
    return back_to_order(alert: "That message isn't available.") unless Seller::Messages::KINDS.key?(kind) && Order::WhatsappMessage.sendable?(@order)

    link = @order.buyer_link!(Current.user)
    message = Order::WhatsappMessage.new(@order, kind, link: (buyer_order_url(link.token) if link.usable?))
    Audit.record("order.whatsapp_message_opened", target: @order, details: { kind: kind })
    redirect_to message.url, allow_other_host: true
  end
end
