# The Wanted List (WL01, D291): the seller's open requests grouped by plant and form, with how
# many people want it, their budgets and provinces. A group opens to its requests, where the
# seller ticks some and offers one stock item to each; every buyer gets their own offer.
class Sell::WantedListController < Sell::BaseController
  requires_capability "requests.wanted_list"
  before_action { authorize! PlantRequest, to: :index? }
  before_action :set_group, only: :show

  Group = Data.define(:key, :requests) do
    def plant_name = requests.first.plant_name
    def form_label = requests.first.form_label
    def quantity = requests.sum(&:quantity)
    def budgets = requests.filter_map(&:budget_cents).minmax.uniq.compact
    def provinces = requests.filter_map(&:province).uniq.sort
  end

  def show
    @groups = open_requests.group_by(&:group_key).map { |key, requests| Group.new(key:, requests:) }.sort_by { [ -it.requests.size, it.plant_name.downcase ] }
  end

  def offer
    requests = open_requests.select { params[:request_ids]&.include?(it.id.to_s) }
    return redirect_back_or_to(sell_wanted_list_path, alert: "Tick the requests to offer to.") if requests.empty?
    return redirect_back_or_to(sell_wanted_list_path, alert: "Choose a plant to offer.") unless capability?("requests.offers")

    item = Current.seller.stock_items.active.find(params[:stock_item_id])
    made, refused = 0, []
    requests.each do |request|
      PlantOffer.make!(request, stock_item: item, price_cents: (Order.cents(params[:price]) if params[:price].present?), quantity: item.specimen? ? 1 : request.quantity,
                                expires_in_hours: params[:expires_in_hours], hold_hours: params[:hold_hours], member: Current.user)
      made += 1
    rescue ArgumentError, ActiveRecord::RecordInvalid => error
      refused << "#{request.buyer.name}: #{error.respond_to?(:record) ? error.record.errors.full_messages.to_sentence : error.message}"
    end
    redirect_back_or_to sell_wanted_list_path, notice: "#{pluralize(made, 'offer')} ready to send on WhatsApp.", alert: refused.to_sentence.presence
  end

  private
    def open_requests = @open_requests ||= authorized_scope(PlantRequest.all).open.includes(:buyer, offers: :stock_item).order(:created_at).to_a

    def set_group
      return unless params[:plant]

      @group = open_requests.select { it.group_key == [ params[:plant].to_s, params[:form].to_s ] }
      return redirect_to(sell_wanted_list_path, notice: "Nobody is waiting for that any more.") if @group.empty?

      @suggestions = capability?("requests.offers") ? @group.first.suggestions : []
    end

    def pluralize(count, word) = ActionController::Base.helpers.pluralize(count, word)
end
