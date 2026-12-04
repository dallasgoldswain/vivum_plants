# Revoke and new link (D266): the buyer's current link stops working and a new one is made.
class Sell::Orders::BuyerLinksController < Sell::BaseController
  include OrderScoped
  requires_capability "buyer.order_link"

  def destroy
    @order.renew_buyer_link!(Current.user)
    back_to_order(notice: "#{@order.reference} has a new buyer link. The old one no longer works.")
  end
end
