# One stock item on an order (D179): its quantity and the price agreed when it was added,
# kept even when the item's or listing's price changes later (AT21). A reserved line holds
# its stock through a stock hold.
class OrderLine < ApplicationRecord
  STATES = %w[ active cancelled ].freeze

  belongs_to :order, inverse_of: :lines
  belongs_to :stock_item
  belongs_to :listing, optional: true
  belongs_to :stock_hold, optional: true
  belongs_to :sale_lot, optional: true
  belongs_to :sale_claim, optional: true
  has_many :returns, class_name: "OrderReturn", dependent: :restrict_with_error

  enum :state, STATES.index_by(&:itself), validate: true, default: "active"

  normalizes :description, :price_reason, :cancel_reason, with: ->(value) { value.squish.presence }

  validates :description, presence: true, length: { maximum: 160 }
  validates :quantity, numericality: { only_integer: true, greater_than: 0 }
  validates :quantity, numericality: { equal_to: 1, message: "of a specimen is 1" }, if: -> { stock_item&.specimen? }
  validates :agreed_price_cents, :unit_price_cents, numericality: { only_integer: true, greater_than_or_equal_to: 0 }
  validates :price_reason, :cancel_reason, length: { maximum: 200 }

  # The active line that holds a won lot's or claim's stock, if it's on an order yet.
  def self.holding(stock_hold_id) = (active.find_by(stock_hold_id: stock_hold_id) if stock_hold_id)

  def total_cents = quantity * unit_price_cents
  def price_changed? = unit_price_cents != agreed_price_cents
  def returned_quantity = returns.sum(&:quantity)
  def returnable_quantity = active? ? quantity - returned_quantity : 0
  def held? = stock_hold&.current? || false
  # The won lot or held claim this line came from in Closeout (D219).
  def sale_source = sale_lot || sale_claim
end
