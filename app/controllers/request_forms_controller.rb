# A seller's public request form (RQ01, D289): buyers ask for a plant without an account. The
# WhatsApp number matches one of the seller's buyers or makes a new one, and the buyer agrees
# to be contacted about the request. Rate limited, with a field only bots fill in.
class RequestFormsController < ApplicationController
  allow_unauthenticated_access
  skip_verify_authorized
  layout "public"
  rate_limit to: 5, within: 10.minutes, only: :create, with: -> { redirect_to request_form_path(params[:token]), alert: "Too many requests at once. Try again in a few minutes." }
  before_action :set_seller

  def new
    @sent = flash[:request_sent]
    @plant_request = @seller.plant_requests.new
  end

  def create
    # The website field is hidden from people; anything in it is a bot, which gets the thanks.
    return redirect_to(request_form_path(params[:token]), flash: { request_sent: true }) if params[:website].present?

    @plant_request = @seller.plant_requests.new(request_params.merge(source: "form"))
    @name, @phone = params[:name].to_s.squish, params[:phone].to_s
    errors = []
    errors << "Enter your name." if @name.empty?
    errors << "Tick that #{@seller.name} may contact you about this request." unless params[:consent] == "1"
    buyer = errors.empty? && find_or_build_buyer
    errors.concat(buyer.errors.full_messages) if buyer && buyer.errors.any?

    if errors.empty? && save(buyer)
      notify_team
      redirect_to request_form_path(params[:token]), flash: { request_sent: true }
    else
      @errors = errors + @plant_request.errors.full_messages
      render :new, status: :unprocessable_entity
    end
  end

  private
    def set_seller
      @seller = Seller.find_by(request_form_token: params[:token].to_s) if params[:token].present?
      raise ActiveRecord::RecordNotFound unless @seller && Capabilities.enabled?("requests.form", seller: @seller)

      response.headers["X-Robots-Tag"] = "noindex, nofollow"
      response.headers["Cache-Control"] = "no-store"
    end

    def request_params
      permitted = params.expect(plant_request: %i[ plant_name form quantity budget town province notes ])
      permitted = permitted.except(:form) unless Capabilities.enabled?("stock.form", seller: @seller)
      permitted.merge(contact_preference: "whatsapp")
    end

    # A number the seller already has is that buyer (D289); a new one is a new buyer. Anyone can
    # type a number, so the form never changes an existing buyer's consents (D317).
    def find_or_build_buyer
      phone = PhoneNumber.normalise(@phone)
      buyer = @seller.buyers.active.find_by(phone: phone) || @seller.buyers.new(name: @name, phone: phone)
      buyer.validate if buyer.new_record?
      buyer
    end

    def notify_team
      Notification::Dispatch.call("request_received", recipients: Notification::Dispatch.seller_team(@seller), seller: @seller, record: @plant_request, key: "request_received:#{@plant_request.id}",
                                                      title: "New request: #{@plant_request.plant_name}", body: "From #{@plant_request.buyer.name}, through your request form.", path: sell_plant_request_path(@plant_request))
    end

    def save(buyer)
      PlantRequest.transaction do
        new_buyer = buyer.new_record?
        buyer.save!
        @plant_request.buyer = buyer
        @plant_request.save!
        buyer.record_consent!("whatsapp_messages", granted: true, source: "buyer", method: "Request form") if new_buyer
        Audit.record("buyer.created", target: buyer, details: { source: "request_form" }) if new_buyer
        Audit.record("plant_request.created", target: @plant_request, details: { source: "form" })
      end
      true
    rescue ActiveRecord::RecordInvalid
      false
    end
end
