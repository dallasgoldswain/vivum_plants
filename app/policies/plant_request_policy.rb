# Plant requests, offers and the Wanted List (D292): owners and managers only; host/packers
# and other sellers see none of it.
class PlantRequestPolicy < ApplicationPolicy
  def index? = manager_or_owner?
  def create? = manager_or_owner?
  def show? = current_seller_record? && manager_or_owner?
  def update? = show?

  relation_scope { |relation| manager_or_owner? ? relation.where(seller_id: membership.seller_id) : relation.none }
end
