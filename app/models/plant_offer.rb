# One stock item offered to a request's buyer at a price, until a time (RQ02, D288). The buyer
# opens it from a link the seller sends on WhatsApp; Accept reserves it on the buyer's unpaid
# request order, so an expired or withdrawn offer, or stock sold elsewhere, can't be taken.
# The token is kept encrypted, with a digest to look it up, so the seller can send it again.
class PlantOffer < ApplicationRecord
  STATUSES = %w[ open accepted withdrawn ].freeze
  DEFAULT_HOURS = 48
  MAX_HOURS = 720

  belongs_to :plant_request, inverse_of: :offers
  belongs_to :stock_item
  belongs_to :order, optional: true
  belongs_to :created_by, class_name: "User", optional: true
  belongs_to :withdrawn_by, class_name: "User", optional: true

  enum :status, STATUSES.index_by(&:itself), validate: true, default: "open"

  encrypts :token

  validates :price_cents, numericality: { only_integer: true, greater_than_or_equal_to: 0 }
  validates :quantity, numericality: { only_integer: true, greater_than: 0, less_than_or_equal_to: PlantRequest::MAX_QUANTITY }
  validates :hold_hours, numericality: { only_integer: true, greater_than: 0, less_than_or_equal_to: MAX_HOURS }
  validate { errors.add(:stock_item, "belongs to another business") if stock_item && stock_item.seller_id != plant_request&.seller_id }
  validate { errors.add(:quantity, "must be 1 for a specimen") if stock_item&.specimen? && quantity != 1 }
  validate { errors.add(:base, "That request isn't open.") if new_record? && plant_request && !plant_request.open? }

  delegate :seller, :buyer, to: :plant_request

  # Makes an offer with its link (D288); offering again replaces a live one.
  def self.make!(request, stock_item:, price_cents:, quantity:, expires_in_hours:, hold_hours:, member:)
    hours = expires_in_hours.to_i
    raise ArgumentError, "The offer must last between 1 and #{MAX_HOURS} hours." unless hours.between?(1, MAX_HOURS)
    price_cents ||= stock_item.price_cents
    raise ArgumentError, "Enter a price; #{stock_item.code} has none yet." if price_cents.nil?

    transaction do
      request.lock!
      request.offers.select(&:live?).each { it.withdraw!(member: member) }
      token = SecureRandom.urlsafe_base64(32)
      offer = request.offers.create!(stock_item: stock_item, price_cents: price_cents, quantity: quantity, expires_at: hours.hours.from_now, hold_hours: hold_hours,
                                     token: token, token_digest: OrderLink.digest(token), created_by: member)
      Audit.record("plant_offer.made", actor: member, target: request, details: { offer_id: offer.id, stock_item: stock_item.code, price_cents: price_cents, quantity: offer.quantity, expires_at: offer.expires_at.iso8601 })
      offer
    end
  end

  def self.find_by_token(token) = find_by(token_digest: OrderLink.digest(token.to_s))

  def expired? = open? && expires_at.past?
  def live? = open? && !expires_at.past? && plant_request.open?
  def total_cents = price_cents * quantity

  def status_label
    if live? then "Open until #{I18n.l(expires_at, format: :short)}"
    elsif expired? || (open? && !plant_request.open?) then "Expired"
    else status.humanize
    end
  end

  def withdraw!(member:)
    with_lock do
      next self unless open?

      update!(status: "withdrawn", withdrawn_at: Time.current, withdrawn_by: member)
      Audit.record("plant_offer.withdrawn", actor: member, target: plant_request, details: { offer_id: id })
    end
    self
  end

  # The buyer accepts: the item joins their unpaid request order and is held for hold_hours.
  # The stock rules decide; if it's gone, nothing changes.
  def accept!
    transaction do
      plant_request.lock!
      lock!
      return order if accepted?
      raise Order::Reserving::Refused, "This offer has ended." unless live?

      held_until = hold_hours.hours.from_now
      order = request_order
      order.add_line!(item: stock_item, quantity: quantity, member: nil, price_cents: price_cents)
      order.reserve!(expires_at: [ order.hold_expires_at, held_until ].compact.select(&:future?).max || held_until, member: nil)
      update!(status: "accepted", accepted_at: Time.current, order: order)
      plant_request.update!(status: "fulfilled")
      Audit.record("plant_offer.accepted", target: plant_request, details: { offer_id: id, order: order.reference })
      order
    end
  end

  # The message the seller sends from their own WhatsApp (D288); VIVUM sends nothing itself.
  def whatsapp_url(link)
    text = [ "Hi #{buyer.name.split.first}, #{seller.name} has found #{stock_item.label} for you: #{quantity} × #{rands(price_cents)}.",
             "It's yours if you accept by #{I18n.l(expires_at, format: :short)}:", link ].join("\n")
    "https://wa.me/#{buyer.phone.delete_prefix('+')}?text=#{ERB::Util.url_encode(text)}"
  end

  private
    # The buyer's unpaid order from requests, before a receipt fixes its lines, or a new one.
    def request_order
      existing = seller.orders.open.where(buyer: buyer, source: "request", payment_state: "unpaid").order(:id).reject(&:receipted?).last
      existing || seller.orders.create!(buyer: buyer, source: "request", created_by: created_by)
    end

    def rands(cents) = ActiveSupport::NumberHelper.number_to_currency(cents / 100.0, unit: "R", delimiter: " ", precision: (cents % 100).zero? ? 0 : 2, format: "%u%n")
end
