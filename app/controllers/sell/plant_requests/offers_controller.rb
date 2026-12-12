# Offers on a request (RQ02, D288): one stock item at a price, open for a number of hours,
# then held for the buyer for hold_hours once they accept. Withdrawing ends it at once.
class Sell::PlantRequests::OffersController < Sell::BaseController
  requires_capability "requests.offers"
  before_action :set_plant_request

  def create
    item = Current.seller.stock_items.active.find(params[:stock_item_id])
    PlantOffer.make!(@plant_request, stock_item: item, price_cents: (Order.cents(params[:price]) if params[:price].present?), quantity: params[:quantity].presence || @plant_request.quantity,
                                     expires_in_hours: params[:expires_in_hours], hold_hours: params[:hold_hours], member: Current.user)
    redirect_to sell_plant_request_path(@plant_request), notice: "Offer ready. Send it to #{@plant_request.buyer.name} on WhatsApp."
  rescue ArgumentError, ActiveRecord::RecordInvalid => error
    redirect_to sell_plant_request_path(@plant_request), alert: error.respond_to?(:record) ? error.record.errors.full_messages.to_sentence : error.message
  end

  def withdraw
    @plant_request.offers.find(params[:id]).withdraw!(member: Current.user)
    redirect_to sell_plant_request_path(@plant_request), notice: "Offer withdrawn; its link no longer works."
  end

  private
    def set_plant_request
      @plant_request = authorized_scope(PlantRequest.all).find(params[:plant_request_id])
      authorize! @plant_request, to: :update?
    end
end
