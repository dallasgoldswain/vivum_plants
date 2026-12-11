# Sell → To ship (PK01, PK02, D240–D243): paid orders waiting to go, oldest payment first.
# Owners and managers tick them packed, print slips and mark them shipped or collected.
class Sell::ToShipController < Sell::BaseController
  requires_capability "seller.orders"
  requires_capability "seller.packing"
  layout "print", only: :slips
  before_action { authorize! Order, to: :index? }
  before_action :set_orders

  def show
  end

  # Print all: a slip for every order on the list.
  def slips
    render "sell/orders/slips/show"
  end

  private
    # Orders shipped today, so the seller can send each buyer the shipped message (D270).
    def shipped_today
      authorized_scope(Order.all).fulfilled.where(delivery_method: "shipping", fulfilled_at: Time.current.all_day).includes(:buyer).order(:fulfilled_at)
    end

    def set_orders
      @orders = authorized_scope(Order.all).to_ship.includes(lines: :stock_item)
      @orders = @orders.where.not(delivery_method: "pickup") unless capability?("shipping.pickup")
      @shipped_today = shipped_today if capability?("whatsapp.message_links")
    end
end
