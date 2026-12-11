require "test_helper"

class WhatsappMessagesTest < ActionDispatch::IntegrationTest
  FLAGS = %w[ seller.workspace seller.members seller.profile seller.stock seller.reservations seller.buyers seller.orders payments.manual seller.receipts
              seller.packing shipping.manual buyer.order_link whatsapp.message_links help.manual help.contextual ].freeze

  setup do
    FLAGS.each { Flipper.enable(it) }
    @seller = sellers(:fern_and_frond)
    @buyer = @seller.buyers.create!(name: "Sam Dlamini", phone: "0831234567")
    @item = @seller.stock_items.create!(kind: "batch", name: "Monstera", price_cents: 45000)
    Stock::Ledger.new(@item, member: users(:owner)).receive!(quantity: 2, location: @seller.stock_locations.create!(name: "Greenhouse"))
    @order = @seller.orders.create!(buyer: @buyer, delivery_method: "shipping", shipping_address: { "recipient" => "Sam Dlamini", "street" => "12 Fig Lane", "city" => "Durban" })
    @order.add_line!(item: @item, quantity: 1, member: users(:owner))
    @order.reserve!(expires_at: 2.days.from_now, member: users(:owner))
  end

  test "an unpaid order opens WhatsApp to the buyer with the total, reference and buyer link (D269, D270)" do
    sign_in_as_manager
    get sell_order_path(@order)
    assert_select "#buyer_link form[action='#{sell_order_whatsapp_message_path(@order, kind: "order")}'][target=_blank]"

    post sell_order_whatsapp_message_path(@order, kind: "order")
    text = whatsapp_text
    assert_match %r{\Ahttps://wa\.me/27831234567\?text=}, response.location
    assert_match "Hi Sam, thanks for your order O-0001 from Fern & Frond. The total is R450.", text
    assert_match buyer_order_url(@order.links.active.sole.token), text
    event = AuditEvent.find_by!(action: "order.whatsapp_message_opened")
    assert_equal({ "kind" => "order" }, event.details)
  end

  test "a paid order offers the thanks message; a shipped one the shipped message, also on To ship (D269, D270)" do
    sign_in_as users(:owner)
    @order.record_payment!(amount_cents: 45000, method: "eft", paid_on: Date.current, member: users(:owner))
    get sell_order_path(@order)
    assert_select "#buyer_link button", "Thanks for paying message on WhatsApp"

    @order.reload.fulfil!(member: users(:owner), courier: "The Courier Guy", tracking_reference: "TCG123")
    get sell_order_path(@order)
    assert_select "#buyer_link button", "Shipped message on WhatsApp"
    get sell_to_ship_path
    assert_select "#shipped_today button", "Shipped message on WhatsApp"

    post sell_order_whatsapp_message_path(@order, kind: "shipped")
    assert_match "is on its way.\n\nThe Courier Guy TCG123\n\nYour order: http", whatsapp_text
  end

  test "an owner's template fills its placeholders; an unknown placeholder is refused; reset brings the default back (D271, D272, D274)" do
    sign_in_as users(:owner)
    patch sell_business_details_path, params: { seller: { message_templates: { order: "Hey {first_name}! {reference} is {balance}.\n\n\n{courier}\nPay here {link}" } } }
    assert_redirected_to edit_sell_business_details_path
    assert AuditEvent.exists?(action: "seller.messages_changed")

    post sell_order_whatsapp_message_path(@order, kind: "order")
    assert_match(/\AHey Sam! O-0001 is R450\.\n\nPay here http/, whatsapp_text)

    patch sell_business_details_path, params: { seller: { message_templates: { order: "Hi {name}, {total}" } } }
    assert_response :unprocessable_entity
    assert_match "The Order message uses {name}, which isn&#39;t a placeholder.", response.body

    patch sell_business_details_path, params: { seller: { message_templates: { order: "Changed" } }, reset_message: "order" }
    assert_empty @seller.reload.message_templates
    assert_equal Seller::Messages::DEFAULTS["order"], @seller.message_template("order")
  end

  test "host/packers never see or open messages, and managers can't edit templates (D274, D275)" do
    sign_in_as users(:packer)
    post sell_order_whatsapp_message_path(@order, kind: "order")
    assert_redirected_to root_path
    assert_not AuditEvent.exists?(action: "order.whatsapp_message_opened")

    sign_in_as_manager
    patch sell_business_details_path, params: { seller: { message_templates: { order: "Changed" } } }
    assert_redirected_to root_path
    assert_empty @seller.reload.message_templates
  end

  test "no button without a usable phone number or with the flag off (D273, D276)" do
    sign_in_as users(:owner)
    @buyer.update_columns(phone: "12345")
    get sell_order_path(@order)
    assert_select "form[action*='whatsapp_message']", 0
    post sell_order_whatsapp_message_path(@order, kind: "order")
    assert_redirected_to sell_order_path(@order)

    @buyer.update_columns(phone: "+27831234567")
    Flipper.disable("whatsapp.message_links")
    get sell_order_path(@order)
    assert_select "form[action*='whatsapp_message']", 0
  end

  private
    def sign_in_as_manager
      sign_in_as users(:manager)
      patch current_seller_path, params: { seller_id: @seller.id }
    end

    def whatsapp_text = CGI.unescape(URI(response.location).query.delete_prefix("text="))
end
