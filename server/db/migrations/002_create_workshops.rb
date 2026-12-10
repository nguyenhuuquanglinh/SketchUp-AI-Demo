# frozen_string_literal: true

require 'json'
require_relative '../../lib/ai_furniture/core'
require_relative '../../../extension/ai_cabinet/core/production_defaults'

Sequel.migration do
  up do
    defaults = AICabinet::Core::ProductionDefaults
    sample = defaults.material

    create_table(:workshops) do
      primary_key :id
      String :name, null: false
      column :materials, :jsonb, null: false
      Float :back_thickness, null: false
      Float :door_gap, null: false
      Float :drawer_slide_gap, null: false
      Float :drawer_slide_length, null: false
      String :edge_banding, null: false
      TrueClass :is_active, null: false, default: false
      DateTime :created_at, null: false, default: Sequel::CURRENT_TIMESTAMP
      DateTime :updated_at, null: false, default: Sequel::CURRENT_TIMESTAMP
      index :name, unique: true
      index :is_active, unique: true, where: { is_active: true }, name: :workshops_one_active
    end

    materials = defaults::MATERIALS.map do |m|
      m.reject { |k, _| k == 'default' }.merge('is_default' => m['default'] ? true : false)
    end
    prod = defaults::PRODUCTION
    workshop_id = from(:workshops).insert(
      name: 'Xưởng mặc định', materials: Sequel.cast(JSON.generate(materials), :jsonb),
      back_thickness: defaults::BACK_THICKNESS, door_gap: prod['door_gap'],
      drawer_slide_gap: prod['drawer_slide_gap'], drawer_slide_length: prod['drawer_slide_length'],
      edge_banding: prod['edge_banding'], is_active: true
    )

    alter_table(:designs) { add_column :workshop_id, Integer }
    from(:designs).update(workshop_id: workshop_id)

    # Thiết kế cũ không đổi kích thước: chép phần xưởng còn thiếu vào spec, không ghi đè khoá đã có.
    prod_json = Sequel.cast(JSON.generate(prod), :jsonb)
    sheet_json = Sequel.cast(JSON.generate('sheet_length' => sample['sheet_length'], 'sheet_width' => sample['sheet_width']), :jsonb)
    %i[designs design_revisions].each do |table|
      from(table).where(Sequel.lit("COALESCE(jsonb_typeof(spec->'production'), 'object') = 'object'"))
                 .update(spec: Sequel.lit(
                   "jsonb_set(spec, '{production}', ? || COALESCE(spec->'production', '{}'::jsonb))", prod_json
                 ))
      from(table).where(Sequel.lit("jsonb_typeof(spec->'material') = 'object'"))
                 .update(spec: Sequel.lit(
                   "jsonb_set(spec, '{material}', ? || (spec->'material'))", sheet_json
                 ))
    end

    alter_table(:designs) do
      set_column_not_null :workshop_id
      add_foreign_key [:workshop_id], :workshops, on_delete: :restrict
      add_index :workshop_id
    end
  end

  down do
    alter_table(:designs) { drop_column :workshop_id }
    drop_table(:workshops)
  end
end
