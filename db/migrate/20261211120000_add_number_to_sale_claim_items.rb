# Claim items get a number within their session (D279), so a group comment such as "#3 mine"
# picks the item when the host pastes comments.
class AddNumberToSaleClaimItems < ActiveRecord::Migration[8.1]
  def up
    add_column :sale_claim_items, :number, :integer
    execute <<~SQL
      UPDATE sale_claim_items SET number = numbered.number
      FROM (SELECT id, ROW_NUMBER() OVER (PARTITION BY sale_session_id ORDER BY id) AS number FROM sale_claim_items) AS numbered
      WHERE sale_claim_items.id = numbered.id
    SQL
    change_column_null :sale_claim_items, :number, false
    add_index :sale_claim_items, %i[ sale_session_id number ], unique: true
  end

  def down
    remove_index :sale_claim_items, %i[ sale_session_id number ]
    remove_column :sale_claim_items, :number
  end
end
