# frozen_string_literal: true

require 'minitest/autorun'
require_relative '../ai_cabinet/core/catalog'
require_relative '../ai_cabinet/core/defaults'
require_relative '../ai_cabinet/core/spec_validator'
require_relative '../ai_cabinet/core/furniture_factory'

class SpecValidatorTest < Minitest::Test
  include AICabinet::Core

  def spec(material: {}, production: {}, **extra)
    s = Defaults.apply({ 'type' => 'wardrobe', 'name' => 'Tủ' }.merge(extra))
    s['material'] = s['material'].merge(material)
    s['production'] = s['production'].merge(production)
    s
  end

  def errors_for(**kw)
    SpecValidator.validate(spec(**kw))
  end

  def assert_range(group, key, lo, hi)
    arg = group == :material ? :material : :production
    # Ghim cặp khổ để không dính lỗi "rộng > dài" khi thử biên.
    pair = key == 'sheet_length' ? { 'sheet_width' => 300 } : { 'sheet_length' => 5000 }
    pair = {} unless group == :material
    assert_equal [], errors_for(arg => { key => lo }.merge(pair)), "#{key} = #{lo}"
    assert_equal [], errors_for(arg => { key => hi }.merge(pair)), "#{key} = #{hi}"
    [lo - 1, hi + 1].each do |v|
      errs = errors_for(arg => { key => v }.merge(pair))
      assert errs.any? { |e| e.include?(key) && e.include?('nằm ngoài khoảng') }, "#{key} = #{v}: #{errs.inspect}"
    end
  end

  def test_default_spec_is_valid
    assert_equal [], SpecValidator.validate(Defaults.apply('type' => 'wardrobe', 'name' => 'Tủ'))
  end

  def test_sheet_length_range
    assert_range(:material, 'sheet_length', 300, 5000)
  end

  def test_sheet_width_range
    assert_range(:material, 'sheet_width', 300, 2500)
  end

  def test_sheet_width_greater_than_length
    errs = errors_for(material: { 'sheet_length' => 1220, 'sheet_width' => 2440 })
    assert errs.any? { |e| e.include?('sheet_width') && e.include?('sheet_length') }, errs.inspect
  end

  def test_door_gap_range
    assert_range(:production, 'door_gap', 0, 10)
  end

  def test_drawer_slide_gap_range
    assert_range(:production, 'drawer_slide_gap', 0, 30)
  end

  def test_drawer_slide_length_range_and_multiple
    assert_equal [], errors_for(production: { 'drawer_slide_length' => 250 })
    assert_equal [], errors_for(production: { 'drawer_slide_length' => 650 })
    assert errors_for(production: { 'drawer_slide_length' => 200 }).any? { |e| e.include?('nằm ngoài khoảng') }
    assert errors_for(production: { 'drawer_slide_length' => 700 }).any? { |e| e.include?('nằm ngoài khoảng') }
    errs = errors_for(production: { 'drawer_slide_length' => 375 })
    assert errs.any? { |e| e.include?('bội của 50') }, errs.inspect
  end

  def test_edge_banding_only_exposed
    assert_equal [], errors_for(production: { 'edge_banding' => 'exposed' })
    errs = errors_for(production: { 'edge_banding' => 'all' })
    assert errs.any? { |e| e.include?('edge_banding') }, errs.inspect
  end

  def test_non_numeric_production_value
    errs = errors_for(production: { 'door_gap' => 'x' })
    assert errs.any? { |e| e.include?('production.door_gap phải là số') }, errs.inspect
  end

  def test_missing_production
    s = spec
    s.delete('production')
    assert_includes SpecValidator.validate(s), 'production là bắt buộc'
  end

  def test_notes_must_be_array_of_strings
    assert_equal [], errors_for(notes: ['a'])
    assert_includes errors_for(notes: [1]), 'notes phải là mảng chuỗi'
    s = spec
    s['notes'] = { 'a' => 1 }
    assert_includes SpecValidator.validate(s), 'notes phải là mảng chuỗi'
  end

  def test_every_catalog_default_spec_is_valid
    Catalog.types.each do |type|
      assert_equal [], SpecValidator.validate(Defaults.apply('type' => type)), type
    end
  end

  def test_factory_reports_bad_production_and_notes_shape
    r = FurnitureFactory.build('type' => 'wardrobe', 'production' => 'abc')
    assert_includes r.errors, 'production phải là object'
    r = FurnitureFactory.build('type' => 'wardrobe', 'notes' => { 'a' => 1 })
    assert_includes r.errors, 'notes phải là mảng chuỗi'
    r = FurnitureFactory.build('type' => 'wardrobe', 'material' => 'abc')
    refute_empty r.errors
  end
  def bed_errors(type, bed)
    SpecValidator.validate(Defaults.apply('type' => type, 'bed' => bed))
  end

  def test_bed_drawers_frame_height_at_least_420
    assert_includes bed_errors('bed_drawers', 'frame_height' => 400),
                    'bed.frame_height = 400 phải >= 420 với giường có ngăn kéo'
    assert_equal [], bed_errors('bed_drawers', 'frame_height' => 420)
    assert_equal [], bed_errors('bed_drawers', 'frame_height' => 700)
    assert_equal [], bed_errors('bed', 'frame_height' => 400)
  end

  def test_bed_drawers_count_range
    assert_includes bed_errors('bed_drawers', 'drawers' => 5), 'bed.drawers = 5 nằm ngoài khoảng 1..4'
    assert_includes bed_errors('bed_drawers', 'drawers' => 0), 'bed.drawers = 0 nằm ngoài khoảng 1..4'
    (1..4).each { |n| assert_equal [], bed_errors('bed_drawers', 'drawers' => n), "drawers #{n}" }
    errs = bed_errors('bed_drawers', 'drawers' => '2')
    assert(errs.any? { |e| e.start_with?('bed.drawers phải là số nguyên') }, errs.inspect)
  end

  def test_plain_bed_must_have_no_drawers
    errs = bed_errors('bed', 'drawers' => 2)
    assert(errs.any? { |e| e.start_with?('bed.drawers') }, errs.inspect)
    assert_equal [], bed_errors('bed', 'drawers' => 0)
  end

  def test_legacy_bed_without_drawers_key_is_valid
    assert_equal [], SpecValidator.validate(Defaults.apply('type' => 'bed', 'bed' => { 'mattress_width' => 1200 }))
  end
end
