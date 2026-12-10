# frozen_string_literal: true

require_relative 'db_test_helper'
require 'sequel/extensions/migration'

# Migration 002 chạy lùi về 1 rồi tiến lên 2 bên trong transaction rollback của db_test_helper.
class Migration002Test < Minitest::Test
  include DBTestHelpers

  DIR = File.expand_path('../db/migrations', __dir__)
  Factory = AICabinet::Core::FurnitureFactory

  def db
    AIFurniture::DB.connection
  end

  def migrate_to(version)
    Sequel::Migrator.run(db, DIR, target: version, use_transactions: false)
  end

  # Spec dạng trước giai đoạn 2: không có `production`, không có sheet_* trong material.
  def legacy_spec(type, thickness: nil)
    spec = valid_spec(type)
    spec.delete('production')
    spec['material'].delete('sheet_length')
    spec['material'].delete('sheet_width')
    if thickness
      spec['material'].merge!('name' => 'MDF trắng', 'thickness' => thickness, 'door_thickness' => thickness)
    end
    spec
  end

  def insert_legacy(name, spec)
    id = db[:designs].insert(name: name, furniture_type: spec['type'], spec: Sequel.pg_jsonb(spec))
    db[:design_revisions].insert(design_id: id, source: 'manual', spec: Sequel.pg_jsonb(spec))
    id
  end

  def plain(value)
    JSON.parse(JSON.generate(value))
  end

  def panels(spec)
    Factory.build(spec).panels.map(&:to_h)
  end

  def test_backfills_workshop_and_keeps_old_panels
    migrate_to(1)
    old1 = legacy_spec('wardrobe', thickness: 18)
    old2 = legacy_spec('bed')
    id1 = insert_legacy('Tủ cũ', old1)
    id2 = insert_legacy('Giường cũ', old2)
    migrate_to(2)

    workshops = db[:workshops].all
    assert_equal 1, workshops.size
    w = workshops.first
    assert_equal 'Xưởng mặc định', w[:name]
    assert w[:is_active]
    assert_equal [6.0, 3.0, 13.0, 350.0, 'exposed'],
                 w.values_at(:back_thickness, :door_gap, :drawer_slide_gap, :drawer_slide_length, :edge_banding)
    mats = plain(w[:materials])
    assert_equal ['MDF thường', 'MDF lõi xanh'], mats.map { |m| m['name'] }
    assert_equal [true, false], mats.map { |m| m['is_default'] }
    assert_equal ['', 'chống ẩm'], mats.map { |m| m['note'] }
    assert_equal [17, 17], mats.map { |m| m['thickness'] }
    assert_equal [2440, 2440], mats.map { |m| m['sheet_length'] }
    assert_equal [1220, 1220], mats.map { |m| m['sheet_width'] }

    { id1 => old1, id2 => old2 }.each do |id, old|
      row = db[:designs][id: id]
      assert_equal w[:id], row[:workshop_id]
      [plain(row[:spec]), plain(db[:design_revisions][design_id: id][:spec])].each do |spec|
        assert_equal({ 'door_gap' => 3, 'drawer_slide_gap' => 13, 'drawer_slide_length' => 350,
                       'edge_banding' => 'exposed' }, spec['production'])
        assert_equal 2440, spec['material']['sheet_length']
        assert_equal 1220, spec['material']['sheet_width']
        assert_equal old['material']['thickness'], spec['material']['thickness']
        assert_equal panels(old), panels(spec)
      end
    end
  end

  def test_keeps_existing_production_values
    migrate_to(1)
    spec = legacy_spec('wardrobe')
    spec['production'] = { 'door_gap' => 4 }
    id = insert_legacy('Tủ', spec)
    migrate_to(2)
    prod = plain(db[:designs][id: id][:spec])['production']
    assert_equal 4, prod['door_gap']
    assert_equal 13, prod['drawer_slide_gap']
  end

  def test_design_requires_workshop_and_workshop_with_designs_cannot_be_deleted
    migrate_to(2)
    assert_raises(Sequel::NotNullConstraintViolation) do
      db.transaction(savepoint: true) do
        db[:designs].insert(name: 'x', furniture_type: 'wardrobe', spec: Sequel.pg_jsonb(valid_spec))
      end
    end
    id = db[:workshops].get(:id)
    db[:designs].insert(name: 'x', furniture_type: 'wardrobe', spec: Sequel.pg_jsonb(valid_spec), workshop_id: id)
    assert_raises(Sequel::ForeignKeyConstraintViolation) do
      db.transaction(savepoint: true) { db[:workshops].where(id: id).delete }
    end
  end
end
