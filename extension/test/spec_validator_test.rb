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

  # Giới hạn kích thước để không route nào (PDF, AI…) phải xử lý chuỗi khổng lồ.
  def test_notes_and_name_have_size_limits
    max = SpecValidator::MAX_NOTES
    len = SpecValidator::MAX_NOTE_LENGTH
    assert_equal [], errors_for(notes: Array.new(max, 'a' * len))
    assert_equal ["notes có tối đa #{max} dòng"], errors_for(notes: Array.new(max + 1, 'a'))
    assert_equal ["notes[1] dài quá #{len} ký tự"], errors_for(notes: ['a', 'a' * (len + 1)])
    s = spec
    s['name'] = 'T' * SpecValidator::MAX_NAME_LENGTH
    assert_equal [], SpecValidator.validate(s)
    s['name'] = 'T' * (SpecValidator::MAX_NAME_LENGTH + 1)
    assert_equal ["name dài quá #{SpecValidator::MAX_NAME_LENGTH} ký tự"], SpecValidator.validate(s)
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

  # --- Bàn học (US-5, T502) ---

  def desk_errors(cabinet = {}, section = {}, extra_sections = [])
    sec = { 'drawers' => 1, 'drawer_height' => 140, 'doors' => 0, 'shelves' => 0 }.merge(section)
    cab = { 'sections' => [sec] + extra_sections }.merge(cabinet)
    SpecValidator.validate(Defaults.apply('type' => 'desk', 'cabinet' => cab))
  end

  def test_desk_default_valid
    assert_equal [], SpecValidator.validate(Defaults.apply('type' => 'desk'))
    assert_equal [], desk_errors({}, 'drawers' => 0)
    assert_equal [], desk_errors({}, 'drawers' => 2)
  end

  # Rộng tối thiểu khi có hộc: 2 × 17 + 400 + 17 + 500 = 951.
  def test_desk_too_narrow_for_leg_room
    errs = desk_errors('width' => 900)
    assert(errs.any? { |e| e.start_with?('cabinet.width') && e.include?('chỗ để chân') }, errs.inspect)
    errs = desk_errors('width' => 600)
    assert(errs.any? { |e| e.include?('chỗ để chân') }, errs.inspect)
    assert_equal [], desk_errors('width' => 951)
    assert_equal [], desk_errors({ 'width' => 600 }, 'drawers' => 0)
  end

  def test_desk_each_wrong_field_has_own_error
    errs = desk_errors({ 'plinth_height' => 50, 'height' => 1000 },
                       { 'drawers' => 3, 'doors' => 1 },
                       [{ 'width_ratio' => 1 }])
    %w[cabinet.sections[0].drawers cabinet.sections[0].doors cabinet.plinth_height cabinet.height].each do |field|
      assert_equal 1, errs.count { |e| e.start_with?(field) }, "#{field}: #{errs.inspect}"
    end
    assert_equal 1, errs.count { |e| e.start_with?('cabinet.sections ') }, errs.inspect
  end

  def test_desk_other_rules
    assert(desk_errors({}, 'shelves' => 1).any? { |e| e.start_with?('cabinet.sections[0].shelves') })
    assert(desk_errors('countertop' => true).any? { |e| e.start_with?('cabinet.countertop') })
    assert(desk_errors('height' => 590).any? { |e| e.start_with?('cabinet.height') })
    assert(desk_errors('depth' => 390).any? { |e| e.start_with?('cabinet.depth') })
    assert(desk_errors('depth' => 910).any? { |e| e.start_with?('cabinet.depth') })
    # Bàn thấp 600: 600 - 17 - 450 = 133 < hộc 140 → chỉ hợp lệ khi không có hộc.
    assert_equal [], desk_errors({ 'height' => 600, 'depth' => 400 }, 'drawers' => 0)
    assert(desk_errors('height' => 600).any? { |e| e.include?('khoảng để chân') })
    assert_equal [], desk_errors('height' => 900, 'depth' => 900)
  end

  # Lòng dưới mặt bàn 750 - 17 = 733; chừa 450 để chân → tối đa 283 cho hộc.
  def test_desk_drawers_leave_knee_clearance
    errs = desk_errors({}, 'drawers' => 2, 'drawer_height' => 200)
    assert(errs.any? { |e| e.start_with?('cabinet.sections[0]') && e.include?('khoảng để chân') }, errs.inspect)
  end

  def test_desk_bad_type_field_gives_single_error
    errs = desk_errors({}, 'doors' => 'abc')
    assert_equal 1, errs.count { |e| e.start_with?('cabinet.sections[0].doors') }, errs.inspect
    errs = desk_errors({}, 'drawers' => 11)
    assert_equal 1, errs.count { |e| e.start_with?('cabinet.sections[0]') }, errs.inspect
    errs = desk_errors({}, 'shelves' => 'x')
    assert_equal 1, errs.count { |e| e.start_with?('cabinet.sections[0].shelves') }, errs.inspect
  end
  # Chiều cao ngoài khoảng: chỉ một lỗi cho cabinet.height, không kèm lỗi hộc với số âm.
  def test_desk_out_of_range_height_single_error
    errs = desk_errors('height' => 100)
    assert_equal 1, errs.count { |e| e.start_with?('cabinet.height') }, errs.inspect
    assert(errs.none? { |e| e.include?('khoảng để chân') }, errs.inspect)
    errs = desk_errors('height' => 950)
    assert_equal 1, errs.count { |e| e.start_with?('cabinet.height') }, errs.inspect
  end

  # Các tổ hợp cực trị mà prompt gợi ý cho AI phải hợp lệ (ván 17).
  def test_desk_prompt_extremes_valid
    [[720, 1, 150], [760, 1, 150], [720, 2, 125], [750, 2, 140], [760, 2, 145]].each do |h, n, dh|
      assert_equal [], desk_errors({ 'height' => h }, 'drawers' => n, 'drawer_height' => dh), [h, n, dh].inspect
    end
  end
  # --- Ray hộc tối thiểu 250 mm (chủ dự án duyệt 2026-12-18) ---

  def cabinet_errors(type, cabinet, material = {})
    s = Defaults.apply('type' => type, 'cabinet' => cabinet)
    s['material'] = s['material'].merge(material)
    SpecValidator.validate(s)
  end

  def drawer_section
    { 'width_ratio' => 1, 'doors' => 0, 'drawers' => 1, 'drawer_height' => 100, 'shelves' => 0 }
  end

  def test_shallow_cabinet_with_drawers_rejected
    errs = cabinet_errors('kitchen_wall', 'depth' => 150, 'sections' => [drawer_section])
    assert_includes errs, 'cabinet.depth = 150 quá nông cho hộc kéo: ray ngắn nhất 250 mm cần lòng sâu >= 260 mm ' \
                          '(cabinet.depth >= 266 mm với hậu 6 mm)'
  end

  def test_slide_floor_boundary_follows_back_thickness
    assert_equal [], cabinet_errors('kitchen_wall', 'depth' => 266, 'sections' => [drawer_section])
    errs = cabinet_errors('kitchen_wall', 'depth' => 265, 'sections' => [drawer_section])
    assert(errs.any? { |e| e.start_with?('cabinet.depth = 265 quá nông cho hộc kéo') }, errs.inspect)
    errs = cabinet_errors('kitchen_wall', { 'depth' => 280, 'sections' => [drawer_section] }, 'back_thickness' => 25)
    assert(errs.any? { |e| e.include?('cabinet.depth >= 285 mm với hậu 25 mm') }, errs.inspect)
  end

  def test_shallow_cabinet_without_drawers_still_valid
    assert_equal [], cabinet_errors('kitchen_wall', 'depth' => 150, 'sections' => [{ 'doors' => 2 }])
  end

  def test_slide_floor_applies_to_every_cabinet_type_with_drawers
    (Catalog.types - %w[desk bed bed_drawers]).each do |type|
      errs = cabinet_errors(type, 'depth' => 200, 'plinth_height' => 0, 'sections' => [drawer_section])
      assert(errs.any? { |e| e.include?('quá nông cho hộc kéo') }, "#{type}: #{errs.inspect}")
    end
  end

  # Bàn sâu tối thiểu 400 và giường nệm >= 700 luôn đủ lòng cho ray 250 với mọi ván trong khoảng.
  def test_desk_and_bed_extremes_meet_slide_floor
    s = Defaults.apply('type' => 'desk', 'cabinet' => { 'depth' => 400 })
    s['material']['thickness'] = 50
    assert(SpecValidator.validate(s).none? { |e| e.include?('hộc kéo: ray') })
    b = Defaults.apply('type' => 'bed_drawers', 'bed' => { 'mattress_width' => 700, 'drawers' => 4 })
    b['material']['thickness'] = 6
    b['material']['door_thickness'] = 50
    assert_equal [], SpecValidator.validate(b)
  end

  # Giường: khi lòng mỗi bên không đủ (chỉ xảy ra nếu nới giới hạn) thì báo trên bed.mattress_width.
  def test_bed_slide_floor_message_on_mattress_width
    b = Defaults.apply('type' => 'bed_drawers', 'bed' => { 'mattress_width' => 700 })
    b['material']['door_thickness'] = 120 # vượt khoảng để mô phỏng lòng giường không đủ
    errs = SpecValidator.new(b).send(:slide_floor_errors)
    assert_equal ['bed.mattress_width = 700 quá hẹp cho hộc kéo: ray ngắn nhất 250 mm cần lòng sâu mỗi bên >= 260 mm ' \
                  '(bed.mattress_width >= 736 mm)'], errs
  end

  # Số thực tròn hiển thị không kèm ".0" (vd 400.0 → 400).
  def test_whole_float_shown_without_decimal
    assert_includes bed_errors('bed_drawers', 'frame_height' => 400.0),
                    'bed.frame_height = 400 phải >= 420 với giường có ngăn kéo'
    errs = errors_for('cabinet' => Defaults.apply('type' => 'wardrobe')['cabinet'].merge('width' => 9000.0))
    assert_includes errs, 'cabinet.width = 9000 nằm ngoài khoảng 150..6000 mm'
    errs = errors_for('cabinet' => Defaults.apply('type' => 'wardrobe')['cabinet'].merge('width' => 9000.5))
    assert_includes errs, 'cabinet.width = 9000.5 nằm ngoài khoảng 150..6000 mm'
  end
end
