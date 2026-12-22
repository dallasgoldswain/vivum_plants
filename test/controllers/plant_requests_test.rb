require "test_helper"

class PlantRequestsTest < ActionDispatch::IntegrationTest
  FLAGS = %w[ seller.workspace seller.members seller.stock seller.reservations seller.buyers seller.orders buyer.order_link stock.form
              requests.manual requests.form requests.matching requests.offers requests.wanted_list help.manual help.contextual notifications.in_app ].freeze

  setup do
    FLAGS.each { Flipper.enable(it) }
    @seller = sellers(:fern_and_frond)
    shelf = @seller.stock_locations.create!(name: "Shelf")
    @buyer = @seller.buyers.create!(name: "Sam Dlamini", phone: "0831234567")
    @item = @seller.stock_items.create!(kind: "batch", name: "Hoya carnosa", form: "rooted_cutting", code: "HOY-1", price_cents: 15_000)
    Stock::Ledger.new(@item, member: users(:owner)).receive!(quantity: 1, location: shelf)
  end

  test "a manager records a request, sees matching stock, offers it, and the buyer accepts" do
    sign_in_as_manager
    get new_sell_plant_request_path(buyer_id: @buyer.id)
    assert_response :success
    post sell_plant_requests_path, params: { plant_request: { buyer_id: @buyer.id, plant_name: "Hoya carnosa", form: "rooted_cutting", quantity: 1, budget: "200", province: "Gauteng", contact_preference: "whatsapp" } }
    request = @seller.plant_requests.sole
    assert_redirected_to sell_plant_request_path(request)
    assert_equal [ "seller", 20_000 ], [ request.source, request.budget_cents ]

    get sell_plant_request_path(request)
    assert_select "#offer_stock_item_id optgroup[label=Suggested] option[value=?]", @item.id.to_s
    post sell_plant_request_offers_path(request), params: { stock_item_id: @item.id, price: "", quantity: 1, expires_in_hours: 48, hold_hours: 24 }
    offer = request.offers.sole
    assert_equal 15_000, offer.price_cents, "blank price is the plant's price"
    get sell_plant_request_path(request)
    assert_select "##{ActionView::RecordIdentifier.dom_id(offer)} a[href^='https://wa.me/27831234567?text=']"
    assert_equal 0, StockHold.count, "an offer holds nothing"

    delete session_path
    get plant_offer_path(offer.token)
    assert_select "#offer h2", /Hoya carnosa/
    assert_no_match "0831234567", response.body
    post accept_plant_offer_path(offer.token)
    order = offer.reload.order
    assert_equal [ "Offer accepted: #{@item.label}" ], users(:owner).notifications.map(&:title), "the team hears about it (D294)"
    assert_equal 0, users(:packer).notifications.count
    assert_redirected_to buyer_order_path(order.links.active.sole.token)
    assert order.lines.sole.held?
    assert request.reload.fulfilled?
  end

  test "the public form matches a number to a buyer or makes one, needs consent and ignores bots" do
    token = @seller.request_form_token!
    get request_form_path(token)
    assert_response :success

    post request_form_path(token), params: { name: "Sam", phone: "083 123 4567", plant_request: { plant_name: "Hoya", quantity: 1 } }
    assert_response :unprocessable_entity
    assert_select "[role=alert]", /may contact you/

    post request_form_path(token), params: { name: "Sam", phone: "083 123 4567", consent: "1", plant_request: { plant_name: "Hoya", form: "cutting", quantity: 2 } }
    assert_redirected_to request_form_path(token)
    assert_equal [ @buyer, "form", "cutting" ], [ @seller.plant_requests.last.buyer, @seller.plant_requests.last.source, @seller.plant_requests.last.form ]
    assert_empty @buyer.reload.consents, "anyone can type a buyer's number, so their consents stay as they are (D317)"
    assert_equal "New request: Hoya", users(:manager).notifications.sole.title

    assert_difference -> { @seller.buyers.count } => 1, -> { @seller.plant_requests.count } => 1 do
      post request_form_path(token), params: { name: "Lee New", phone: "0821112222", consent: "1", plant_request: { plant_name: "Monstera", quantity: 1 } }
    end
    assert @seller.buyers.find_by!(name: "Lee New").consent?("whatsapp_messages")
    assert_no_difference -> { @seller.plant_requests.count } do
      post request_form_path(token), params: { website: "spam", name: "Bot", phone: "0820000000", consent: "1", plant_request: { plant_name: "x" } }
    end

    Flipper.disable("requests.form")
    get request_form_path(token)
    assert_response :not_found
  end

  test "the Wanted List groups by plant and form and offers one item to several requests" do
    lee = @seller.buyers.create!(name: "Lee", phone: "0821112222")
    kim = @seller.buyers.create!(name: "Kim", phone: "0821113333")
    [ @buyer, lee ].each { @seller.plant_requests.create!(buyer: it, plant_name: "Hoya carnosa", form: "rooted_cutting", province: "Gauteng", source: "seller") }
    @seller.plant_requests.create!(buyer: kim, plant_name: "hoya  carnosa", form: "cutting", source: "seller")
    @seller.plant_requests.create!(buyer: kim, plant_name: "Hoya carnosa", form: "rooted_cutting", source: "seller").close!(member: users(:owner), reason: "other")

    sign_in_as_manager
    get sell_wanted_list_path
    assert_select "#wanted li", 2
    assert_select "#wanted li", text: /Hoya carnosa, rooted cutting.*2 requests/m

    get sell_wanted_list_path(plant: "hoya carnosa", form: "rooted_cutting")
    assert_select "#wanted_group tbody tr", 2
    ids = @seller.plant_requests.open.where(form: "rooted_cutting").ids
    post offer_sell_wanted_list_path, params: { request_ids: ids.map(&:to_s), stock_item_id: @item.id, price: "150", expires_in_hours: 24, hold_hours: 24 }
    assert_match "2 offers ready", flash[:notice]
    offers = PlantOffer.where(plant_request_id: ids)
    assert_equal 2, offers.map(&:token_digest).uniq.size, "each buyer gets their own link"

    offers.first.accept!
    assert_raises(Order::Reserving::Refused) { offers.last.accept! }
  end

  test "host/packers and other sellers see no requests" do
    request = @seller.plant_requests.create!(buyer: @buyer, plant_name: "Hoya", source: "seller")
    sign_in_as users(:packer)
    get sell_plant_requests_path
    assert_redirected_to root_path
    get sell_plant_request_path(request)
    assert_response :not_found
    get sell_wanted_list_path
    assert_redirected_to root_path

    sign_in_as users(:manager)
    patch current_seller_path, params: { seller_id: sellers(:aroid_attic).id }
    get sell_plant_request_path(request)
    assert_response :not_found
  end

  private
    def sign_in_as_manager
      sign_in_as users(:manager)
      patch current_seller_path, params: { seller_id: @seller.id }
    end
end
