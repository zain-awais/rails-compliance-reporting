class CreateReports < ActiveRecord::Migration[7.1]
  def change
    create_table :reports do |t|
      t.string :title, null: false
      t.string :status, null: false, default: "draft"
      # content handled by ActionText, not stored directly

      t.timestamps
    end

    add_index :reports, :status
    add_index :reports, :created_at
  end
end
