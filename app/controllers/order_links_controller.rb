# The buyer's page for their order (WB01, D259–D267): opens without signing in, read only,
# from the seller's link. It shows the buyer's first name and delivery town but never their
# phone, street address, notes, costs or holds.
class OrderLinksController < ApplicationController
  allow_unauthenticated_access
  skip_verify_authorized
  layout "public"
  before_action :set_link

  def show
  end

  def receipt
    raise ActiveRecord::RecordNotFound unless capability_for_seller?("buyer.receipt_link") && @order.receipt

    send_data OrderDocument::Pdf.new(@order.receipt).render, filename: "#{@order.receipt.reference}.pdf", type: "application/pdf", disposition: "attachment"
  end

  private
    def set_link
      response.headers["X-Robots-Tag"] = "noindex, nofollow"
      response.headers["Referrer-Policy"] = "no-referrer"
      response.headers["Cache-Control"] = "no-store"

      @link = OrderLink.find_by_token(params[:token])
      @order = @link&.order
      @seller = @order&.seller
      raise ActiveRecord::RecordNotFound unless @link && capability_for_seller?("buyer.order_link")

      render :gone, status: :gone unless @link.usable?
    end

    def capability_for_seller?(key) = Capabilities.enabled?(key, seller: @seller)
    helper_method :capability_for_seller?
end
