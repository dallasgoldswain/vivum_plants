# Amounts typed by people, as cents. A comma or a dot can mark the cents, since South African
# keyboards offer the comma: "85,50" and "85.50" are both 8550. A comma before exactly three
# digits groups thousands ("1,250" is R1 250), and with both marks the last one is the decimal.
module Rands
  # What a 4-byte integer column holds: a little over R21 million.
  MAX_CENTS = 2_147_483_647
  THOUSANDS = /\A-?[1-9]\d{0,2}(,\d{3})+\z/

  # nil when blank; -1, which every amount's validation refuses, when it isn't a usable amount.
  def self.cents(value)
    text = value.to_s.gsub(/[[:space:]R]/i, "")
    return if text.empty?

    amount = BigDecimal(with_decimal_point(text))
    return -1 unless amount.finite?

    cents = (amount * 100).round.to_i
    cents.abs > MAX_CENTS ? -1 : cents
  rescue ArgumentError
    -1
  end

  def self.with_decimal_point(text)
    if text.include?(",") && text.include?(".")
      text.rindex(",") > text.rindex(".") ? text.delete(".").tr(",", ".") : text.delete(",")
    elsif text.match?(THOUSANDS)
      text.delete(",")
    else
      text.tr(",", ".")
    end
  end
  private_class_method :with_decimal_point
end
