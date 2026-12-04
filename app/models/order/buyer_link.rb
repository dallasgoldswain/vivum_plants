# The order's one active buyer link (D262, D266), made the first time a member copies it.
module Order::BuyerLink
  extend ActiveSupport::Concern

  included do
    has_many :links, class_name: "OrderLink", dependent: :delete_all
  end

  def buyer_link!(member)
    links.active.first || OrderLink.issue!(self, by: member)
  rescue ActiveRecord::RecordNotUnique
    links.active.first!
  end

  # Revoke and new link: the old link stops working at once.
  def renew_buyer_link!(member)
    transaction do
      lock!
      links.active.each { it.revoke!(by: member) }
      OrderLink.issue!(self, by: member)
    end
  end

  def buyer_first_name = buyer_name.to_s.split.first

  # Pickup, or only the delivery town (D264).
  def delivery_town = shipping_address&.dig("city").presence || shipping_address&.dig("suburb").presence
end
