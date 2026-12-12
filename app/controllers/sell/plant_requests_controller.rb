# Sell → Requests (RQ01, D285–D290): owners and managers record what buyers are looking for,
# see stock that could fill it, and close or keep open each request. Requests never hold stock.
class Sell::PlantRequestsController < Sell::BaseController
  requires_capability "requests.manual"
  before_action :set_plant_request, only: %i[ show close keep_open ]

  FILTERS = { "open" => %w[ open ], "fulfilled" => %w[ fulfilled ], "closed" => %w[ closed ], "all" => PlantRequest::STATUSES }.freeze

  def index
    authorize! PlantRequest
    @filter = FILTERS.key?(params[:filter]) ? params[:filter] : "open"
    @plant_requests = authorized_scope(PlantRequest.all).where(status: FILTERS[@filter]).includes(:buyer, offers: :stock_item).newest_first.limit(200)
  end

  def show
    @suggestions = capability?("requests.matching") && @plant_request.open? ? @plant_request.suggestions : []
  end

  def new
    authorize! PlantRequest, to: :create?
    @plant_request = Current.seller.plant_requests.new(buyer_id: params[:buyer_id])
    @buyers = Current.seller.buyers.active.by_name
  end

  def create
    authorize! PlantRequest, to: :create?
    @plant_request = Current.seller.plant_requests.new(request_params.merge(source: "seller", created_by: Current.user))
    @plant_request.buyer = Current.seller.buyers.active.find_by(id: params.dig(:plant_request, :buyer_id))
    if @plant_request.save
      Audit.record("plant_request.created", target: @plant_request, details: { source: "seller" })
      redirect_to sell_plant_request_path(@plant_request), notice: "Request saved for #{@plant_request.buyer.name}."
    else
      @buyers = Current.seller.buyers.active.by_name
      render :new, status: :unprocessable_entity
    end
  end

  def close
    @plant_request.close!(member: Current.user, reason: params[:reason].to_s)
    redirect_to sell_plant_request_path(@plant_request), notice: "Request closed."
  rescue ArgumentError => error
    redirect_to sell_plant_request_path(@plant_request), alert: error.message
  end

  def keep_open
    @plant_request.extend!(member: Current.user)
    redirect_to sell_plant_request_path(@plant_request), notice: "Open until #{l(@plant_request.closes_at.to_date, format: :long)}."
  rescue ArgumentError => error
    redirect_to sell_plant_request_path(@plant_request), alert: error.message
  end

  private
    def set_plant_request
      @plant_request = authorized_scope(PlantRequest.all).find(params[:id])
      authorize! @plant_request, to: :update?
    end

    def request_params
      permitted = params.expect(plant_request: %i[ plant_name form quantity budget town province contact_preference notes ])
      capability?("stock.form") ? permitted : permitted.except(:form)
    end
end
