require "test_helper"

class ClaimPastesTest < ActionDispatch::IntegrationTest
  FLAGS = %w[ seller.workspace seller.members seller.stock seller.reservations seller.buyers sales.sessions sales.quick_claim sales.waitlist sales.paste_claims help.manual help.contextual ].freeze

  setup do
    FLAGS.each { Flipper.enable(it) }
    @seller = sellers(:fern_and_frond)
    shelf = @seller.stock_locations.create!(name: "Shelf")
    pothos = @seller.stock_items.create!(kind: "batch", name: "Pothos", code: "S-0012", price_cents: 8_500)
    Stock::Ledger.new(pothos, member: users(:owner)).receive!(quantity: 1, location: shelf)
    @session = @seller.sale_sessions.create!(name: "Sunday", channel: "Aroid Club", payment_hours: 24, backup_hours: 12, status: "live", host_member: users(:packer))
    @claim_item = @session.add_claim_item!(stock_item: pothos, location: shelf, price_cents: 8_500)
    @text = "[10:05, 11/12/2026] Lee: S-0012 mine\n[10:02, 11/12/2026] Sam: #1 mine\n[10:03, 11/12/2026] Kim: hello"
  end

  test "the host pastes, reviews, and confirms; nothing is claimed before Confirm" do
    sign_in_as users(:packer)
    get sell_sale_session_host_path(@session)
    assert_select "a[href=?]", new_sell_sale_session_claim_paste_path(@session)
    assert_select "#quick_claim h3", /#1 · Pothos/

    get new_sell_sale_session_claim_paste_path(@session)
    assert_response :success
    post sell_sale_session_claim_paste_path(@session), params: { pasted: @text }
    assert_response :success
    assert_select "#pasted_claims tbody tr", 2
    assert_select "#pasted_row_0", /Sam/
    assert_select "#row_0_tick[checked]"
    assert_equal 0, @claim_item.claims.count

    rows = css_select("#pasted_claims tbody tr").each_with_index.to_h do |row, index|
      fields = row.css("input[name^='rows'], select").to_h { [ it["name"][/\[(\w+)\]\z/, 1], it.name == "select" ? it.at_css("option[selected]")&.[]("value") : it["value"] ] }
      [ index.to_s, fields.merge("tick" => "1") ]
    end
    post confirm_sell_sale_session_claim_paste_path(@session), params: { rows: rows }
    assert_redirected_to sell_sale_session_host_path(@session)
    assert_equal "Pasted claims: 1 held, 1 on the waitlist.", flash[:notice]
    assert_equal [ [ "Sam (Aroid Club)", "held" ], [ "Lee (Aroid Club)", "waitlisted" ] ], @claim_item.claims.map { [ it.holder_name, it.state ] }

    post confirm_sell_sale_session_claim_paste_path(@session), params: { rows: rows }
    assert_equal "Pasted claims: 0 held, 2 already claimed.", flash[:notice]
  end

  test "an empty paste says so" do
    sign_in_as users(:owner)
    post sell_sale_session_claim_paste_path(@session), params: { pasted: "hello" }
    assert_response :unprocessable_entity
    assert_select ".alert, [role=alert]", /No claims found/
  end

  test "only the session's host, owners and managers, while live and flagged" do
    @session.update!(host_member: users(:manager))
    sign_in_as users(:packer)
    get new_sell_sale_session_claim_paste_path(@session)
    assert_response :not_found

    sign_in_as users(:owner)
    Flipper.disable("sales.paste_claims")
    get new_sell_sale_session_claim_paste_path(@session)
    assert_response :not_found
    Flipper.enable("sales.paste_claims")

    @session.update!(status: "paused")
    get new_sell_sale_session_claim_paste_path(@session)
    assert_redirected_to sell_sale_session_host_path(@session)
  end
end
