class CreateReportOwnerships < ActiveRecord::Migration[7.1]
  def change
    create_table :report_ownerships do |t|
      t.references :report, null: false, foreign_key: true
      t.references :organization, null: false, foreign_key: true

      t.timestamps
    end

    # A report can only be owned once per organization
    add_index :report_ownerships, [:report_id, :organization_id], unique: true

    # Common query: "all reports for this organization"
    add_index :report_ownerships, [:organization_id, :created_at]
  end
end
