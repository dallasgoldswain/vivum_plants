# Errors seen in production (D312): one row per distinct error (class and where it was raised),
# counted, with filtered context, listed in Madmin and emailed to operators at most hourly.
class CreateErrorEvents < ActiveRecord::Migration[8.1]
  def change
    create_table :error_events do |t|
      t.string :fingerprint, null: false, index: { unique: true }
      t.string :error_class, null: false
      t.text :message
      t.string :location
      t.string :source
      t.jsonb :context, null: false, default: {}
      t.text :backtrace
      t.integer :occurrences, null: false, default: 1
      t.datetime :first_seen_at, null: false
      t.datetime :last_seen_at, null: false, index: true
      t.datetime :notified_at
      t.timestamps
    end
  end
end
