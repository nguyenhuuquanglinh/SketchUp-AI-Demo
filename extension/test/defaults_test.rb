# frozen_string_literal: true

require 'minitest/autorun'
require_relative '../ai_cabinet/core/defaults'
require_relative '../ai_cabinet/core/production_defaults'

class DefaultsTest < Minitest::Test
  include AICabinet::Core

  def test_default_material_is_workshop_mdf
    m = Defaults.apply('type' => 'wardrobe')['material']
    assert_equal 'MDF thường', m['name']
    assert_equal 17, m['thickness']
    assert_equal 6, m['back_thickness']
    assert_equal 17, m['door_thickness']
    assert_equal 2440, m['sheet_length']
    assert_equal 1220, m['sheet_width']
  end

  def test_default_production_block
    expected = { 'door_gap' => 3, 'drawer_slide_gap' => 13, 'drawer_slide_length' => 350, 'edge_banding' => 'exposed' }
    assert_equal expected, Defaults.apply('type' => 'wardrobe')['production']
    assert_equal expected, Defaults.apply('type' => 'bed')['production']
  end

  def test_notes_default_empty_and_kept
    assert_equal [], Defaults.apply('type' => 'wardrobe')['notes']
    assert_equal ['a'], Defaults.apply('type' => 'bed', 'notes' => ['a'])['notes']
  end

  def test_legacy_material_keeps_thickness_and_gains_sheet
    legacy = { 'name' => 'MDF trắng', 'color' => '#F2F0EB', 'thickness' => 18, 'back_thickness' => 6, 'door_thickness' => 18 }
    m = Defaults.apply('type' => 'wardrobe', 'material' => legacy)['material']
    assert_equal 18, m['thickness']
    assert_equal 18, m['door_thickness']
    assert_equal 'MDF trắng', m['name']
    assert_equal 2440, m['sheet_length']
    assert_equal 1220, m['sheet_width']
  end

  def test_partial_production_merges_with_defaults
    p = Defaults.apply('type' => 'kitchen_base', 'production' => { 'door_gap' => 4 })['production']
    assert_equal 4, p['door_gap']
    assert_equal 13, p['drawer_slide_gap']
    assert_equal 350, p['drawer_slide_length']
    assert_equal 'exposed', p['edge_banding']
  end

  def test_production_defaults_materials
    ms = ProductionDefaults::MATERIALS
    assert_equal ['MDF thường', 'MDF lõi xanh'], ms.map { |m| m['name'] }
    assert_equal [true, false], ms.map { |m| m['default'] }
    assert_equal 'chống ẩm', ms[1]['note']
    assert_equal 6, ProductionDefaults::BACK_THICKNESS
    assert ProductionDefaults::PRODUCTION.frozen?
  end
end
