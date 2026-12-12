# Plant requests and offers (RQ01, RQ02, D285–D292): a buyer asks a seller for a plant, the
# seller offers one stock item at a price, and accepting the offer reserves it. Stock items
# and requests get an optional form (D286), and each seller a token for its public request
# form (D289).
class CreatePlantRequests < ActiveRecord::Migration[8.1]
  def change
    add_column :stock_items, :form, :string
    add_column :sellers, :request_form_token, :string
    add_index :sellers, :request_form_token, unique: true

    create_table :plant_requests do |t|
      t.references :seller, null: false, foreign_key: true
      t.references :buyer, null: false, foreign_key: true
      t.string :plant_name, null: false
      t.string :form
      t.integer :quantity, null: false, default: 1
      t.integer :budget_cents
      t.string :town
      t.string :province
      t.string :contact_preference, null: false, default: "whatsapp"
      t.string :source, null: false
      t.text :notes
      t.string :status, null: false, default: "open"
      t.string :close_reason
      t.datetime :closes_at, null: false
      t.datetime :closed_at
      t.references :created_by, foreign_key: { to_table: :users }
      t.references :closed_by, foreign_key: { to_table: :users }
      t.timestamps
      t.index %i[ seller_id status ]
      t.check_constraint "quantity > 0", name: "plant_requests_quantity_positive"
      t.check_constraint "budget_cents IS NULL OR budget_cents >= 0", name: "plant_requests_budget_not_negative"
    end

    create_table :plant_offers do |t|
      t.references :plant_request, null: false, foreign_key: true
      t.references :stock_item, null: false, foreign_key: true
      t.integer :price_cents, null: false
      t.integer :quantity, null: false
      t.datetime :expires_at, null: false
      t.integer :hold_hours, null: false
      t.string :token, null: false
      t.string :token_digest, null: false, index: { unique: true }
      t.string :status, null: false, default: "open"
      t.datetime :accepted_at
      t.references :order, foreign_key: true
      t.datetime :withdrawn_at
      t.references :created_by, foreign_key: { to_table: :users }
      t.references :withdrawn_by, foreign_key: { to_table: :users }
      t.timestamps
      t.check_constraint "quantity > 0", name: "plant_offers_quantity_positive"
      t.check_constraint "price_cents >= 0", name: "plant_offers_price_not_negative"
      t.check_constraint "hold_hours > 0", name: "plant_offers_hold_hours_positive"
    end
  end
end
