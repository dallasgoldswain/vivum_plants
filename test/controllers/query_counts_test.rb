require "test_helper"

# Lists load what they show up front: more items never means more queries.
class QueryCountsTest < ActionDispatch::IntegrationTest
  setup do
    Capabilities.registry.select(&:implemented?).each { Flipper.enable(it.key) }
    @seller = sellers(:fern_and_frond)
    @owner = users(:owner)
    @shelf = @seller.stock_locations.create!(name: "Shelf")
    @buyer = @seller.buyers.create!(name: "Sam", phone: "0821234567")
    @session = @seller.sale_sessions.create!(name: "Sunday", channel: "Club", payment_hours: 24, backup_hours: 12, status: "live")
    sign_in_as @owner
  end

  test "stock, listings, orders, requests and Host View don't query per item" do
    order = @seller.orders.create!(buyer: @buyer)
    request = @seller.plant_requests.create!(buyer: @buyer, plant_name: "Hoya", quantity: 1, source: "seller", contact_preference: "whatsapp")
    paths = [ sell_stock_items_path, sell_listings_path, sell_order_path(order), sell_stock_export_path, sell_stock_export_path(kind: "listings"),
              sell_plant_request_path(request), sell_sale_session_path(@session), sell_sale_session_host_path(@session) ]

    add_items(6)
    paths.each do |path|
      queries = capture_sql { get path }.map { it.gsub(/\$?\d+/, "N") }
      assert_response :success
      repeated = queries.grep(/FROM "(stock_|buyer|sale_claim|listings)/).tally.select { |_, times| times >= 6 }
      assert_empty repeated, path
    end
  end

  private
    def add_items(count)
      count.times do |number|
        item = @seller.stock_items.create!(kind: "batch", name: "Hoya #{number}", price_cents: 100)
        Stock::Ledger.new(item, member: @owner).receive!(quantity: 9, location: @shelf)
        Listing.from_item(item).tap(&:save!).activate!
        claim_item = @session.add_claim_item!(stock_item: item, location: @shelf, price_cents: 100)
        claim_item.claim!(member: @owner, holder: { buyer: @buyer }, quantity: 2)
      end
    end
end
