# Seller-written WhatsApp messages to buyers (B45, D271): only templates that differ from
# the default are stored, keyed by message.
class AddMessageTemplatesToSellers < ActiveRecord::Migration[8.1]
  def change
    add_column :sellers, :message_templates, :jsonb, default: {}, null: false
  end
end
