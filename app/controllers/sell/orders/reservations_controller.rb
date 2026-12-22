# Reserves an order's lines until one seller-chosen time (D180, D14), or moves that time.
class Sell::Orders::ReservationsController < Sell::BaseController
  include OrderScoped
  requires_capability "seller.reservations"

  def create
    expires_at = datetime_param(params[:expires_at])
    change_order("Reserved until #{expires_at ? l(expires_at, format: :short) : '—'}.") do
      @order.reserve!(expires_at: expires_at, member: Current.user)
    end
  end
end
