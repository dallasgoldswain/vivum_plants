# A pre-filled WhatsApp message from the seller to the order's buyer (B45, D269, D270): the
# seller's template with the order filled in, opened with wa.me so the seller sends it from
# their own WhatsApp. VIVUM never sends anything itself.
class Order::WhatsappMessage
  attr_reader :order, :kind

  # The message that fits where the order is (D270), or nil when none does.
  def self.kind_for(order)
    if order.cancelled? then nil
    elsif order.fulfilled? then "shipped" if order.shipping?
    elsif order.fully_paid? then "paid"
    elsif order.active_lines.any? then "order"
    end
  end

  def initialize(order, kind, link:)
    raise ArgumentError, "unknown message #{kind}" unless Seller::Messages::KINDS.key?(kind)

    @order, @kind, @link = order, kind, link
  end

  def self.sendable?(order) = PhoneNumber.valid?(order.buyer.phone)

  def text
    filled = order.seller.message_template(kind).gsub(/\{(\w+)\}/) { values.fetch($1, "") }
    filled.lines.map { it.squeeze(" ").strip }.join("\n").gsub(/\n{3,}/, "\n\n").strip
  end

  def url = "https://wa.me/#{order.buyer.phone.delete_prefix('+')}?text=#{ERB::Util.url_encode(text)}"

  private
    def values
      {
        "first_name" => order.buyer_first_name,
        "business" => order.seller.name,
        "reference" => order.reference,
        "total" => rands(order.total_cents),
        "balance" => rands(order.balance_cents),
        "link" => @link,
        "courier" => order.courier,
        "tracking" => order.tracking_reference
      }.transform_values(&:to_s)
    end

    def rands(cents) = ActiveSupport::NumberHelper.number_to_currency(cents / 100.0, unit: "R", delimiter: " ", precision: (cents % 100).zero? ? 0 : 2, format: "%u%n")
end
