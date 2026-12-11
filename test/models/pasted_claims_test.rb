require "test_helper"

class PastedClaimsTest < ActiveSupport::TestCase
  setup do
    @seller = sellers(:fern_and_frond)
    @shelf = @seller.stock_locations.create!(name: "Shelf")
    @pothos = @seller.stock_items.create!(kind: "batch", name: "Pothos", code: "S-0012", price_cents: 8_500)
    @monstera = @seller.stock_items.create!(kind: "specimen", name: "Monstera", code: "MON-1", price_cents: 50_000)
    Stock::Ledger.new(@pothos, member: users(:owner)).receive!(quantity: 1, location: @shelf)
    Stock::Ledger.new(@monstera, member: users(:owner)).receive!(quantity: 1, location: @shelf)
    @session = @seller.sale_sessions.create!(name: "Sunday", channel: "Aroid Club", payment_hours: 24, backup_hours: 12, status: "live")
    @pothos_item = @session.add_claim_item!(stock_item: @pothos, location: @shelf, price_cents: 8_500)
    @monstera_item = @session.add_claim_item!(stock_item: @monstera, location: @shelf, price_cents: 50_000)
    @buyer = @seller.buyers.create!(name: "Ana Buyer", phone: "+27821234567")
    @pasted = SaleSession::PastedClaims.new(@session)
  end

  test "reads iPhone and Android copied messages, with continuation lines" do
    text = <<~TEXT
      ‎[2026/12/11, 10:02:15] Sam: S-0012 mine
      [10:03, 11/12/2026] Lee: lovely plant
      still thinking
      11/12/26, 9:05 pm - Kim: #2 claim
    TEXT
    messages = SaleSession::PastedClaims.parse(text)
    assert_equal [ "Sam", "Lee", "Kim" ], messages.map(&:sender)
    assert_equal Time.zone.local(2026, 12, 11, 10, 2, 15), messages.first.sent_at
    assert_equal "lovely plant\nstill thinking", messages.second.text
    assert_equal Time.zone.local(2026, 12, 11, 21, 5), messages.third.sent_at
  end

  test "rows match items by code or number, phone to buyer, and leave bare claims to choose" do
    rows = @pasted.rows(<<~TEXT)
      [10:04, 11/12/2026] +27 82 123 4567: 2 x S-0012
      [10:02, 11/12/2026] Sam: #2 mine
      [10:03, 11/12/2026] Lee: mine!
      [10:05, 11/12/2026] Kim: is S-0012 still there?
      [10:06, 11/12/2026] Jo: lovely
    TEXT

    assert_equal [ "Sam", "Lee", "+27 82 123 4567", "Kim" ], rows.map(&:sender), "oldest message first; chat left out"
    sam, lee, ana, kim = rows
    assert_equal [ @monstera_item, 1, "", "New alias: Sam", true ], [ sam.claim_item, sam.quantity, sam.holder_choice, sam.holder_label, sam.ticked? ]
    assert_nil lee.claim_item
    assert_not lee.ticked?
    assert_equal [ @pothos_item, 2, "buyer:#{@buyer.id}", true ], [ ana.claim_item, ana.quantity, ana.holder_choice, ana.ticked? ]
    assert_not kim.ticked?, "questions aren't ticked"
  end

  test "a name matches an alias in the session's group, never a buyer" do
    alias_in_group = @seller.buyer_aliases.create!(name: "Ana Buyer", group_name: "Aroid Club")
    row = @pasted.rows("[10:02, 11/12/2026] Ana Buyer: S-0012").sole
    assert_equal "alias:#{alias_in_group.id}", row.holder_choice

    alias_in_group.update!(group_name: "Other group")
    assert_equal "", @pasted.rows("[10:02, 11/12/2026] Ana Buyer: S-0012").sole.holder_choice
  end

  test "confirm claims in message time order, sends overflow to the waitlist, and skips repeats" do
    later = { tick: "1", sent_at: Time.zone.local(2026, 12, 11, 10, 5).iso8601, sender: "Lee", claim_item_id: @pothos_item.id.to_s, quantity: "1", holder_choice: "" }
    earlier = later.merge(sent_at: Time.zone.local(2026, 12, 11, 10, 2).iso8601, sender: "Sam")
    unticked = later.merge(tick: "0", sender: "Kim")

    result = @pasted.confirm!([ later, earlier, unticked ], member: users(:owner), waitlist: true)
    assert_equal [ [ "Sam (Aroid Club)", "held" ], [ "Lee (Aroid Club)", "waitlisted" ] ], result.claims.map { [ it.holder_name, it.state ] }
    assert_equal "11 Dec 2026 10:02 · Sam", result.claims.first.message_reference
    assert AuditEvent.where(action: "sale_claim.held").last.details["pasted"]

    again = @pasted.confirm!([ later, earlier ], member: users(:owner), waitlist: true)
    assert_empty again.claims
    assert_equal 2, again.skipped.size
    assert_equal 2, @pothos_item.claims.count
    assert @pasted.rows("[10:02, 11/12/2026] Sam: S-0012 mine").sole.claimed
  end

  test "claim items are numbered within their session" do
    assert_equal [ "#1", "#2" ], [ @pothos_item.label, @monstera_item.label ]
  end
end
