require "test_helper"

class BuyerLinksTest < ActionDispatch::IntegrationTest
  FLAGS = %w[ seller.workspace seller.members seller.profile seller.social_links seller.stock seller.reservations seller.buyers seller.orders payments.manual
              seller.receipts seller.packing shipping.manual buyer.order_link buyer.tracking_link buyer.receipt_link help.manual help.contextual ].freeze

  setup do
    FLAGS.each { Flipper.enable(it) }
    @seller = sellers(:fern_and_frond)
    @seller.update!(bank_name: "FNB", bank_account_holder: "Fern & Frond", bank_account_number: "6200 1234 567", bank_branch_code: "250655", bank_account_type: "cheque", whatsapp_number: "0821234567")
    buyer = @seller.buyers.create!(name: "Sam Dlamini", phone: "0831234567")
    item = @seller.stock_items.create!(kind: "batch", name: "Monstera", price_cents: 45000)
    Stock::Ledger.new(item, member: users(:owner)).receive!(quantity: 2, location: @seller.stock_locations.create!(name: "Greenhouse"))
    @order = @seller.orders.create!(buyer: buyer, delivery_method: "shipping", notes: "Leave at the gate",
                                    shipping_address: { "recipient" => "Sam Dlamini", "street" => "12 Fig Lane", "city" => "Durban", "postal_code" => "4001" })
    @order.add_line!(item: item, quantity: 1, member: users(:owner))
    @order.reserve!(expires_at: 2.days.from_now, member: users(:owner))
  end

  test "an unpaid order's link shows the total, bank details and reference, and nothing private (D260, D264)" do
    get buyer_order_path(link.token)
    assert_response :success
    assert_select "#total", "R450"
    assert_select "#bank", /FNB/
    assert_select "#bank", /62001234567/
    assert_select "#bank", /O-0001/
    assert_select "#status", "Waiting for payment"
    assert_select "a[href^='https://wa.me/27821234567']", "Send proof on WhatsApp"
    assert_match "For Sam", response.body
    assert_match "Delivery to Durban", response.body
    [ "Dlamini", "12 Fig Lane", "0831234567", "083 123 4567", "Leave at the gate", "4001" ].each { assert_no_match it, response.body }
    assert_equal "noindex, nofollow", response.headers["X-Robots-Tag"]
    assert_equal "no-store", response.headers["Cache-Control"]
  end

  test "once paid the bank details go and the receipt downloads; shipped shows tracking (D259)" do
    @order.record_payment!(amount_cents: 45000, method: "eft", paid_on: Date.current, member: users(:owner))
    @order.reload.fulfil!(member: users(:owner), courier: "The Courier Guy", tracking_reference: "TCG123")

    get buyer_order_path(link.token)
    assert_select "#bank", 0
    assert_select "#status", "Shipped"
    assert_select "#tracking", /The Courier Guy · tracking TCG123/
    assert_select "#receipt a", "Download receipt"

    get buyer_order_receipt_path(link.token)
    assert_equal "application/pdf", response.media_type
  end

  test "copying gives the same link; a new link ends the old one (D262, D266)" do
    sign_in_as users(:owner)
    get sell_order_path(@order)
    first = css_select("#buyer_link [data-copy-text-value]").first["data-copy-text-value"]
    get sell_order_path(@order)
    assert_equal first, css_select("#buyer_link [data-copy-text-value]").first["data-copy-text-value"]

    delete sell_order_buyer_link_path(@order)
    get first
    assert_response :gone
    assert_match "no longer available", response.body
    get buyer_order_path(@order.links.active.sole.token)
    assert_response :success
    assert_equal %w[ order.buyer_link_created order.buyer_link_revoked order.buyer_link_created ], AuditEvent.where("action LIKE ?", "order.buyer_link%").order(:id).pluck(:action)
  end

  test "a link stops working 90 days after the order is done (D261)" do
    token = link.token
    @order.record_payment!(amount_cents: 45000, method: "eft", paid_on: Date.current, member: users(:owner))
    @order.reload.fulfil!(member: users(:owner))
    travel 89.days
    get buyer_order_path(token)
    assert_response :success
    travel 2.days
    get buyer_order_path(token)
    assert_response :gone
  end

  test "a link opens only its own order, and an unknown token is not found (WB01)" do
    other = @seller.orders.create!(buyer: @order.buyer)
    get buyer_order_path(other.buyer_link!(users(:owner)).token)
    assert_select "h1", /O-0002/
    get buyer_order_path("not-a-token")
    assert_response :not_found
    get buyer_order_receipt_path(link.token)
    assert_response :not_found
  end

  test "host/packers can't copy or revoke links (D266)" do
    sign_in_as users(:packer)
    delete sell_order_buyer_link_path(@order)
    assert_redirected_to root_path
    assert_empty @order.links
  end

  test "without bank details the link says to ask the seller; bank details are checked" do
    @seller.update!(bank_name: nil, bank_account_holder: nil, bank_account_number: nil, bank_branch_code: nil, bank_account_type: nil)
    get buyer_order_path(link.token)
    assert_select "#bank", "Ask Fern & Frond how to pay."

    @seller.assign_attributes(bank_name: "FNB", bank_account_number: "12ab", bank_branch_code: "123")
    assert_not @seller.valid?
    assert_equal [ "must be 5 to 16 digits" ], @seller.errors[:bank_account_number]
    assert_equal [ "must be 6 digits" ], @seller.errors[:bank_branch_code]
  end

  private
    def link = @link ||= @order.buyer_link!(users(:owner))
end
