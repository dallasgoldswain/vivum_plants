# The seller's WhatsApp messages to buyers (B45, D269–D274): one template per message, each
# starting from VIVUM's default. Only templates that differ from the default are stored, so
# Reset to default is removing one. Placeholders come from a fixed list (D272).
module Seller::Messages
  extend ActiveSupport::Concern

  KINDS = { "order" => "Order", "paid" => "Thanks for paying", "shipped" => "Shipped" }.freeze
  PLACEHOLDERS = %w[ first_name business reference total balance link courier tracking ].freeze
  MAX_LENGTH = 1000
  DEFAULTS = {
    "order" => "Hi {first_name}, thanks for your order {reference} from {business}. The total is {total}.\n\n" \
               "Pay by EFT with {reference} as the reference. Your order and our bank details: {link}",
    "paid" => "Hi {first_name}, thank you, your payment for {reference} is in. Your order and receipt: {link}",
    "shipped" => "Hi {first_name}, your order {reference} from {business} is on its way.\n\n" \
                 "{courier} {tracking}\n\nYour order: {link}"
  }.freeze

  included do
    normalizes :message_templates, with: ->(templates) do
      templates.to_h.stringify_keys.slice(*KINDS.keys).transform_values { it.to_s.strip.gsub("\r\n", "\n") }
               .reject { |kind, text| text.empty? || text == DEFAULTS[kind] }
    end

    validate :message_templates_are_valid
  end

  def message_template(kind) = message_templates[kind].presence || DEFAULTS.fetch(kind)

  private
    def message_templates_are_valid
      message_templates.each do |kind, text|
        unknown = text.scan(/\{([^{}]*)\}/).flatten.uniq - PLACEHOLDERS
        errors.add(:base, "The #{KINDS[kind]} message uses #{unknown.map { "{#{it}}" }.to_sentence}, which isn't a placeholder.") if unknown.any?
        errors.add(:base, "The #{KINDS[kind]} message is over #{MAX_LENGTH} characters.") if text.length > MAX_LENGTH
      end
    end
end
