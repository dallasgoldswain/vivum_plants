# A buyer's plant offer (RQ02, D288): opens without signing in from the link the seller sent.
# It shows the plant, price and expiry; Accept reserves it on the buyer's order and then shows
# that order's page. Only the buyer's first name is shown.
class PlantOffersController < ApplicationController
  allow_unauthenticated_access
  skip_verify_authorized
  layout "public"
  rate_limit to: 10, within: 3.minutes, only: :accept, with: -> { redirect_to plant_offer_path(params[:token]), alert: "Try again in a few minutes." }
  before_action :set_offer

  def show
  end

  def accept
    order = @offer.accept!
    return redirect_to(plant_offer_path(params[:token])) unless Capabilities.enabled?("buyer.order_link", seller: @seller)

    redirect_to buyer_order_path(order.buyer_link!(nil).token)
  rescue Order::Reserving::Refused
    redirect_to plant_offer_path(params[:token]), alert: "Sorry, this plant is no longer available, so nothing was reserved."
  end

  private
    def set_offer
      response.headers["X-Robots-Tag"] = "noindex, nofollow"
      response.headers["Referrer-Policy"] = "no-referrer"
      response.headers["Cache-Control"] = "no-store"

      @offer = PlantOffer.find_by_token(params[:token])
      @seller = @offer&.seller
      raise ActiveRecord::RecordNotFound unless @offer && Capabilities.enabled?("requests.offers", seller: @seller)
    end
end
