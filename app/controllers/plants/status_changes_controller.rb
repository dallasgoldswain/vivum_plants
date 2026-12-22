# Changing a plant's status with an effective date and reason (PL03). A plant in a business's
# stock changes there: sold, or moved back to the collection (D162).
class Plants::StatusChangesController < ApplicationController
  include PlantScoped

  def create
    attributes = params.expect(plant_status_change: %i[ status effective_on reason ])
    status = attributes[:status].to_s
    return redirect_to(@plant, alert: "Choose a status.") unless Plant::CHOOSABLE_STATUSES.include?(status)
    if (item = @plant.held_stock_item)
      return redirect_to(@plant, alert: "It's in #{item.seller.name}'s stock as #{item.code}. Move it back to your collection there first.")
    end

    @plant.change_status!(status, on: date_param(attributes[:effective_on]), reason: attributes[:reason].to_s.first(200))
    message = @plant.active? ? "Status set to #{status.humanize.downcase}." : "Status set to #{status.humanize.downcase}. It's kept, with its history, under inactive plants."
    redirect_to @plant, notice: message
  end
end
