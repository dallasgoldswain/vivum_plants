require "test_helper"

class RandsTest < ActiveSupport::TestCase
  test "a comma or a dot marks the cents" do
    { "85,50" => 8550, "85.50" => 8550, "85,5" => 8550, "R 85" => 8500, "0,99" => 99 }.each { |typed, cents| assert_equal cents, Rands.cents(typed), typed }
  end

  test "thousands may be grouped with spaces, commas or dots" do
    { "1 250,00" => 125_000, "R1\u00a0250.00" => 125_000, "1,250" => 125_000, "1,250.75" => 125_075, "1.250,75" => 125_075, "1,250,000" => 125_000_000 }.each { |typed, cents| assert_equal cents, Rands.cents(typed), typed }
  end

  test "blank is nil; nonsense and amounts too big to store are -1" do
    assert_nil Rands.cents(" ")
    assert_nil Rands.cents(nil)
    [ "abc", "NaN", "Infinity", "1,2,3", "99999999999" ].each { assert_equal(-1, Rands.cents(it), it) }
  end

  test "every amount field reads a comma the same way" do
    assert_equal [ 1250, 0 ], [ Order.cents("12,50"), Order.cents("") ]
    assert_equal [ 1250, 1250 ], StockItem.new(price: "12,50", cost: "12,50").then { [ it.price_cents, it.cost_cents ] }
    assert_equal 1250, Listing.new(price: "12,50").price_cents
    assert_equal 1250, Acquisition.new(cost: "12,50").cost_cents
    assert_not Listing.new(price: "NaN").tap(&:validate).errors[:price_cents].empty?
  end
end
