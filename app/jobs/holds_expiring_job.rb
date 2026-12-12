# Hourly: tells each seller's owners and managers, once a day, how many holds end within the
# next 24 hours (D294). Pinned holds never end on their own, so they're left out.
class HoldsExpiringJob < ApplicationJob
  queue_as :default

  def perform(now = Time.current)
    counts = StockHold.where(state: "active", pinned: false, expires_at: now..(now + 24.hours)).joins(:stock_item).group("stock_items.seller_id").count
    Seller.where(id: counts.keys).find_each do |seller|
      count = counts[seller.id]
      Notification::Dispatch.call("holds_expiring", recipients: Notification::Dispatch.seller_team(seller), seller: seller, key: "holds_expiring:#{seller.id}:#{now.to_date}",
                                                    title: "#{count} #{'hold'.pluralize(count)} ending within 24 hours", body: "#{seller.name}: check payments before they end.", path: Rails.application.routes.url_helpers.sell_orders_path(filter: "reserved"))
    end
  end
end
