# Notifications (NT01, NT02, NT04, D293–D300): each user's choices (types by channel, digest
# hour, quiet hours), their browsers' push subscriptions, and one delivery row per occurrence
# and channel so a retry never sends twice.
class CreateNotificationDeliveries < ActiveRecord::Migration[8.1]
  def change
    add_column :users, :notification_preferences, :jsonb, null: false, default: {}
    add_column :users, :digest_hour, :integer, null: false, default: 7
    add_column :users, :quiet_start_hour, :integer, null: false, default: 21
    add_column :users, :quiet_end_hour, :integer, null: false, default: 7

    create_table :push_subscriptions do |t|
      t.references :user, null: false, foreign_key: true
      t.string :endpoint, null: false, index: { unique: true }
      t.string :p256dh_key, null: false
      t.string :auth_key, null: false
      t.string :user_agent
      t.datetime :last_sent_at
      t.timestamps
    end

    create_table :notification_deliveries do |t|
      t.references :user, null: false, foreign_key: true
      t.string :channel, null: false
      t.string :key, null: false
      t.string :state, null: false
      t.references :notification, foreign_key: { to_table: :noticed_notifications, on_delete: :nullify }
      t.datetime :deliver_at, null: false
      t.datetime :sent_at
      t.timestamps
      t.index %i[ user_id channel key ], unique: true
      t.index %i[ state deliver_at ]
    end
  end
end
