# frozen_string_literal: true

Sequel.migration do
  change do
    create_table(:designs) do
      primary_key :id
      String :name, null: false
      String :furniture_type, null: false
      column :spec, :jsonb, null: false
      TrueClass :is_template, null: false, default: false
      DateTime :created_at, null: false, default: Sequel::CURRENT_TIMESTAMP
      DateTime :updated_at, null: false, default: Sequel::CURRENT_TIMESTAMP
      index :updated_at
    end

    create_table(:design_revisions) do
      primary_key :id
      foreign_key :design_id, :designs, null: false, on_delete: :cascade
      String :source, null: false # 'ai' | 'manual'
      String :prompt, text: true
      column :spec, :jsonb, null: false
      String :model
      Integer :input_tokens
      Integer :output_tokens
      DateTime :created_at, null: false, default: Sequel::CURRENT_TIMESTAMP
      index :design_id
    end
  end
end
