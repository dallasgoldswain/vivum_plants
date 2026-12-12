require "test_helper"

class PlantRequestTest < ActiveSupport::TestCase
  setup do
    @seller = sellers(:fern_and_frond)
    @shelf = @seller.stock_locations.create!(name: "Shelf")
    @buyer = @seller.buyers.create!(name: "Sam Dlamini", phone: "0831234567")
    @rooted = item("Monstera Thai", form: "rooted_cutting", price_cents: 40_000, quantity: 2)
    @cutting = item("Monstera Thai", form: "cutting", price_cents: 20_000, quantity: 1)
    @request = @seller.plant_requests.create!(buyer: @buyer, plant_name: "monstera thai", form: "rooted_cutting", quantity: 2, budget: "450", source: "seller")
  end

  test "suggestions rank the same form, a price in budget and enough units first; requests hold nothing" do
    sold_out = item("Monstera Thai Constellation", form: "rooted_cutting", price_cents: 1)
    assert_equal [ @rooted, @cutting ], @request.suggestions.map(&:first)
    assert_not_includes @request.suggestions.map(&:first), sold_out
    assert_equal 0, StockHold.count
    assert_equal 90.days.from_now.to_date, @request.closes_at.to_date
  end

  test "accepting holds the stock on the buyer's unpaid request order, once" do
    offer = make_offer(@rooted)
    order = offer.accept!
    assert_equal [ "request", "reserved", 2, 45_000 ], [ order.source, order.state, order.lines.sole.quantity, order.lines.sole.unit_price_cents ]
    assert order.lines.sole.held?
    assert_in_delta 24.hours.from_now, order.hold_expires_at, 5
    assert @request.reload.fulfilled?
    assert_equal order, offer.accept!, "a second tap changes nothing"
    assert_equal 1, order.lines.count

    other = @seller.plant_requests.create!(buyer: @buyer, plant_name: "Monstera", form: "cutting", source: "seller")
    assert_equal order, make_offer(@cutting, request: other, quantity: 1).accept!, "joins the same unpaid order"
    assert_equal 2, order.reload.lines.count
  end

  test "expired, withdrawn or sold-out offers can't be accepted" do
    expired = make_offer(@rooted)
    travel 49.hours do
      assert_raises(Order::Reserving::Refused) { expired.accept! }
    end

    withdrawn = make_offer(@rooted)
    assert expired.reload.withdrawn?, "a new offer replaces the open one"
    withdrawn.withdraw!(member: users(:owner))
    assert_raises(Order::Reserving::Refused) { withdrawn.accept! }

    sold = make_offer(@rooted)
    Stock::Ledger.new(@rooted, member: users(:owner)).hold!(quantity: 2, location: @shelf, expires_at: 1.day.from_now, held_for: "Someone else")
    assert_raises(Order::Reserving::Refused) { sold.accept! }
    assert sold.reload.open?
    assert @request.reload.open?
    assert_equal 0, @seller.orders.count, "nothing left behind"
  end

  test "open requests close after 90 days unless extended or offered" do
    kept = @seller.plant_requests.create!(buyer: @buyer, plant_name: "Hoya", source: "form")
    offered = @seller.plant_requests.create!(buyer: @buyer, plant_name: "Pothos", source: "form")
    travel 89.days do
      kept.extend!(member: users(:owner))
      make_offer(@cutting, request: offered, quantity: 1, hours: 720)
    end
    travel 91.days do
      PlantRequest.close_expired!
      assert_equal [ "closed", "expired" ], [ @request.reload.status, @request.close_reason ]
      assert kept.reload.open?
      assert offered.reload.open?
    end
  end

  test "closing withdraws the live offer" do
    offer = make_offer(@rooted)
    @request.close!(member: users(:owner), reason: "bought_elsewhere")
    assert offer.reload.withdrawn?
    assert_equal "Bought elsewhere", @request.close_reason_label
  end

  test "requests follow a buyer merge, are in their export, and go when the buyer is deleted" do
    other = @seller.buyers.create!(name: "Sam again", phone: "0821112222")
    moved = @seller.plant_requests.create!(buyer: other, plant_name: "Hoya", source: "form")
    @buyer.merge!(other)
    assert_equal @buyer, moved.reload.buyer
    assert_equal [ "monstera thai", "Hoya" ], @buyer.export_data[:plant_requests].map { it[:plant] }

    @buyer.erase!
    assert_equal 0, PlantRequest.where(buyer: @buyer).count
  end

  private
    def item(name, form:, price_cents:, quantity: 0)
      item = @seller.stock_items.create!(kind: "batch", name: name, form: form, price_cents: price_cents)
      Stock::Ledger.new(item, member: users(:owner)).receive!(quantity: quantity, location: @shelf) if quantity.positive?
      item
    end

    def make_offer(item, request: @request, quantity: 2, hours: 48)
      PlantOffer.make!(request, stock_item: item, price_cents: 45_000, quantity: quantity, expires_in_hours: hours, hold_hours: 24, member: users(:owner))
    end
end
