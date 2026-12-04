class CreateOrderLinks < ActiveRecord::Migration[8.1]
  def change
    create_table :order_links do |t|
      t.references :order, null: false, foreign_key: { on_delete: :cascade }
      t.string :token, null: false
      t.string :token_digest, null: false, index: { unique: true }
      t.references :created_by, foreign_key: { to_table: :users, on_delete: :nullify }
      t.datetime :revoked_at
      t.references :revoked_by, foreign_key: { to_table: :users, on_delete: :nullify }
      t.timestamps
    end
    add_index :order_links, :order_id, unique: true, where: "revoked_at IS NULL", name: "index_order_links_one_active_per_order"

    change_table :sellers, bulk: true do |t|
      t.string :bank_name
      t.string :bank_account_holder
      t.string :bank_account_number
      t.string :bank_branch_code
      t.string :bank_account_type
    end
  end
end
