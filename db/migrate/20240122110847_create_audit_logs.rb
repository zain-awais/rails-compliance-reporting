class CreateAuditLogs < ActiveRecord::Migration[7.1]
  def change
    create_table :audit_logs do |t|
      # Actor information (denormalized for audit immutability)
      t.references :actor, null: false, foreign_key: { to_table: :users }
      t.string :actor_email, null: false

      # Action performed
      t.string :action, null: false

      # What was acted upon (polymorphic)
      t.string :auditable_type, null: false
      t.bigint :auditable_id, null: false

      # Organization this audit belongs to (for compliance scoping)
      t.references :organization, null: false, foreign_key: true

      # Snapshot of relevant data at time of action
      t.jsonb :metadata, null: false, default: {}

      # Immutable timestamp - no updated_at
      t.datetime :created_at, null: false
    end

    add_index :audit_logs, [:auditable_type, :auditable_id]
    add_index :audit_logs, [:organization_id, :created_at]
    add_index :audit_logs, [:actor_id, :created_at]
    add_index :audit_logs, :action
  end
end
