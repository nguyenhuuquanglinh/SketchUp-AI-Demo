# frozen_string_literal: true

require_relative 'test_helper'
require_relative '../lib/ai_furniture/validators/workshop_validator'

class WorkshopValidatorTest < Minitest::Test
  Validator = AIFurniture::Validators::WorkshopValidator
  Defaults = AICabinet::Core::ProductionDefaults

  def valid_attrs
    {
      'name' => 'Xưởng Bình Dương',
      'materials' => Defaults::MATERIALS.map do |m|
        m.reject { |k, _| k == 'default' }.merge('is_default' => m['default'] ? true : false)
      end,
      'back_thickness' => Defaults::BACK_THICKNESS
    }.merge(Defaults::PRODUCTION)
  end

  def call(attrs, others: ['Xưởng mặc định'])
    Validator.call(attrs, others: others)
  end

  def with_material(changes)
    attrs = valid_attrs
    attrs['materials'][0] = attrs['materials'][0].merge(changes)
    attrs
  end

  def test_valid_workshop_has_no_errors
    assert_equal({}, call(valid_attrs))
  end

  def test_thickness_zero_negative_and_too_big
    [0, -1, 51].each do |t|
      assert_equal 'Độ dày phải từ 6 đến 50 mm', call(with_material('thickness' => t))['materials[0].thickness']
    end
  end

  def test_sheet_width_zero
    assert call(with_material('sheet_width' => 0)).key?('materials[0].sheet_width')
  end

  def test_sheet_width_larger_than_length
    errors = call(with_material('sheet_length' => 1000, 'sheet_width' => 1200))
    assert errors.key?('materials[0].sheet_width')
  end

  def test_bad_color
    assert call(with_material('color' => 'xanh')).key?('materials[0].color')
  end

  def test_two_defaults
    attrs = valid_attrs
    attrs['materials'][1]['is_default'] = true
    assert_equal 'Cần đúng một vật liệu mặc định', call(attrs)['materials']
  end

  def test_no_materials
    attrs = valid_attrs.merge('materials' => [])
    assert call(attrs).key?('materials')
  end

  def test_duplicate_material_name
    attrs = valid_attrs
    attrs['materials'][1]['name'] = ' mdf THƯỜNG '
    assert call(attrs).key?('materials[1].name')
  end

  def test_blank_material_name
    assert call(with_material('name' => '  ')).key?('materials[0].name')
  end

  def test_duplicate_workshop_name_after_strip_and_downcase
    assert_equal 'Tên xưởng đã có', call(valid_attrs.merge('name' => '  xưởng mặc định '))['name']
  end

  def test_blank_workshop_name
    assert call(valid_attrs.merge('name' => ' ')).key?('name')
  end

  def test_slide_length_must_be_multiple_of_50
    assert call(valid_attrs.merge('drawer_slide_length' => 375)).key?('drawer_slide_length')
  end

  def test_door_gap_negative
    assert call(valid_attrs.merge('door_gap' => -1)).key?('door_gap')
  end

  def test_back_thickness_and_slide_gap_ranges
    errors = call(valid_attrs.merge('back_thickness' => 1, 'drawer_slide_gap' => 31))
    assert errors.key?('back_thickness')
    assert errors.key?('drawer_slide_gap')
  end

  def test_edge_banding_only_exposed
    assert call(valid_attrs.merge('edge_banding' => 'all')).key?('edge_banding')
  end

  def test_non_numeric_value_is_an_error_not_a_crash
    assert call(valid_attrs.merge('door_gap' => 'abc')).key?('door_gap')
  end
end
