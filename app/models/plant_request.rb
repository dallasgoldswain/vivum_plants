# A buyer's request for a plant (RQ01, D285–D290): recorded by the seller or sent from the
# seller's public form. It never holds stock; only an accepted offer does. Open requests close
# on their own 90 days after they're made or last extended.
class PlantRequest < ApplicationRecord
  STATUSES = %w[ open fulfilled closed ].freeze
  SOURCES = { "seller" => "Recorded by the seller", "form" => "Request form" }.freeze
  CLOSE_REASONS = { "no_stock" => "Couldn't find one", "bought_elsewhere" => "Bought elsewhere", "no_longer_wanted" => "No longer wanted", "other" => "Other" }.freeze
  OPEN_FOR = 90.days
  MAX_QUANTITY = 999

  belongs_to :seller
  belongs_to :buyer
  belongs_to :created_by, class_name: "User", optional: true
  belongs_to :closed_by, class_name: "User", optional: true
  has_many :offers, -> { order(:id) }, class_name: "PlantOffer", dependent: :destroy, inverse_of: :plant_request

  enum :status, STATUSES.index_by(&:itself), validate: true, default: "open"

  normalizes :plant_name, :town, :form, :province, with: ->(value) { value.squish.presence }
  normalizes :notes, with: ->(value) { value.strip.presence }

  validates :plant_name, presence: true, length: { maximum: 120 }
  validates :form, inclusion: { in: StockItem::FORMS.keys }, allow_nil: true
  validates :quantity, numericality: { only_integer: true, greater_than: 0, less_than_or_equal_to: MAX_QUANTITY }
  validates :budget_cents, numericality: { only_integer: true, greater_than_or_equal_to: 0 }, allow_nil: true
  validates :town, length: { maximum: 80 }
  validates :province, inclusion: { in: BuyerAddress::PROVINCES }, allow_nil: true
  validates :contact_preference, inclusion: { in: Buyer::CONTACT_PREFERENCES.keys }
  validates :source, inclusion: { in: SOURCES.keys }
  validates :notes, length: { maximum: 1000 }
  validate { errors.add(:buyer, "must belong to this business") if buyer && buyer.seller_id != seller_id }
  validate { errors.add(:buyer, "has been deleted") if buyer&.deleted? && new_record? }

  before_validation -> { self.closes_at ||= OPEN_FOR.from_now }, on: :create

  scope :newest_first, -> { order(created_at: :desc, id: :desc) }

  # Rands in the forms; blank is no budget.
  def budget = budget_cents && budget_cents / 100.0
  def budget=(value)
    self.budget_cents = value.to_s.strip.empty? ? nil : Order.cents(value)
  end

  def form_label = StockItem::FORMS[form]
  def label = [ plant_name, form_label&.downcase ].compact.join(", ")
  def live_offer = offers.find(&:live?)
  def offered? = open? && live_offer.present?
  def status_label = offered? ? "Offered" : status.humanize

  # Where the plant is wanted, for the Wanted List: plant name and form (D291).
  def group_key = [ plant_name.downcase.squish, form.to_s ]

  # In-stock items that could fill it (D287): the plant name or cultivar matches; the same
  # form, a price within budget and enough available units rank first.
  def suggestions(limit: 8)
    terms = plant_name.downcase.scan(/[[:alnum:]]{3,}/).uniq.first(5)
    return [] if terms.empty?

    clauses = terms.map { "LOWER(name || ' ' || COALESCE(cultivar, '') || ' ' || COALESCE(botanical_name, '')) LIKE ?" }
    items = seller.stock_items.active.where(clauses.join(" OR "), *terms.map { "%#{StockItem.sanitize_sql_like(it)}%" }).with_positions.to_a
    items.filter_map { |item| (available = item.totals.available).positive? && [ item, available ] }
         .sort_by { |item, available| [ -fit_score(item, available), item.name.downcase ] }
         .first(limit)
  end

  def fit_score(item, available)
    [ form.nil? || item.form == form, budget_cents.nil? || (item.price_cents && item.price_cents <= budget_cents), available >= quantity ].count(true)
  end

  def close!(member:, reason:)
    raise ArgumentError, "Choose why it's closing." unless CLOSE_REASONS.key?(reason)

    transaction do
      lock!
      next self unless open?

      offers.select(&:live?).each { it.withdraw!(member: member) }
      update!(status: "closed", close_reason: reason, closed_at: Time.current, closed_by: member)
      Audit.record("plant_request.closed", actor: member, target: self, details: { reason: reason })
    end
    self
  end

  def extend!(member:)
    raise ArgumentError, "Only open requests can be extended." unless open?

    update!(closes_at: OPEN_FOR.from_now)
    Audit.record("plant_request.extended", actor: member, target: self, details: { closes_at: closes_at.iso8601 })
  end

  # Open requests past their 90 days close, unless an offer is still live.
  def self.close_expired!
    open.where(closes_at: ..Time.current).find_each do |request|
      next if request.offered?

      request.update!(status: "closed", close_reason: "expired", closed_at: Time.current)
      Audit.record("plant_request.closed", target: request, details: { reason: "expired" })
    end
  end

  def close_reason_label = close_reason == "expired" ? "Expired after 90 days" : CLOSE_REASONS[close_reason]
end
