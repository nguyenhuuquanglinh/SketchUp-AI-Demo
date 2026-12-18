# frozen_string_literal: true

require 'minitest/autorun'
require_relative '../ai_cabinet/core/furniture_factory'

class FurnitureFactoryTest < Minitest::Test
  include AICabinet::Core

  EPS = 0.01

  # Ván 18 mm cũ: các test hình học dưới đây tính số theo độ dày này.
  MATERIAL_18 = { 'thickness' => 18, 'door_thickness' => 18 }.freeze

  def by_name(result, name)
    result.panels.find { |p| p.name == name } || flunk("không có tấm '#{name}'")
  end

  # Hai khối có chồng lấn thể tích (không tính chạm mặt) hay không.
  def overlap?(a, b)
    a.x < b.max_x - EPS && b.x < a.max_x - EPS &&
      a.y < b.max_y - EPS && b.y < a.max_y - EPS &&
      a.z < b.max_z - EPS && b.z < a.max_z - EPS
  end

  def assert_no_overlaps(result)
    solid = result.panels.reject { |p| p.role == :mattress }
    solid.combination(2).each do |a, b|
      refute overlap?(a, b), "#{a.name} chồng lấn #{b.name}"
    end
  end

  # ---------- Tủ quần áo ----------

  def test_wardrobe_defaults_build_without_errors
    result = FurnitureFactory.build('type' => 'wardrobe')
    assert result.ok?, result.errors.inspect
    names = result.panels.map(&:name)
    assert_includes names, 'Hông trái'
    assert_includes names, 'Hậu'
    assert_equal 3, result.panels.count { |p| p.role == :shelf } # 1 khoang, không hộc → chỉ đợt rời
    assert_equal 2, names.count { |n| n.start_with?('Cánh') }
  end

  def test_wardrobe_overall_size_matches_spec
    spec = { 'type' => 'wardrobe',
             'cabinet' => { 'width' => 1200, 'height' => 2000, 'depth' => 600 },
             'material' => { 'thickness' => 18, 'door_thickness' => 18 } }
    result = FurnitureFactory.build(spec)
    carcass = result.panels.reject { |p| %i[door drawer_front].include?(p.role) }
    assert_in_delta 1200, carcass.map(&:max_x).max - carcass.map(&:x).min, EPS
    assert_in_delta 600, carcass.map(&:max_y).max - carcass.map(&:y).min, EPS
    assert_in_delta 2000, carcass.map(&:max_z).max, EPS
    # cánh nằm phía trước thùng
    assert(result.panels.select { |p| p.role == :door }.all? { |d| d.max_y <= EPS })
  end

  def test_wardrobe_top_and_bottom_sit_between_sides
    result = FurnitureFactory.build('type' => 'wardrobe', 'material' => MATERIAL_18, 'cabinet' => { 'width' => 1000 })
    top = by_name(result, 'Nóc')
    assert_in_delta 18, top.x, EPS
    assert_in_delta 1000 - 36, top.size_x, EPS
  end

  def test_multi_section_wardrobe_has_dividers_and_no_overlap
    spec = { 'type' => 'wardrobe',
             'cabinet' => { 'width' => 1800,
                            'sections' => [
                              { 'width_ratio' => 1, 'shelves' => 4, 'doors' => 1 },
                              { 'width_ratio' => 2, 'shelves' => 1, 'doors' => 2, 'drawers' => 3, 'drawer_height' => 200 },
                              { 'width_ratio' => 1, 'shelves' => 5, 'doors' => 1 }
                            ] } }
    result = FurnitureFactory.build(spec)
    assert result.ok?, result.errors.inspect
    assert_equal 2, result.panels.count { |p| p.role == :divider }
    assert_equal 3, result.panels.count { |p| p.role == :drawer_front }
    assert_equal 4, result.panels.count { |p| p.role == :door }
    assert_no_overlaps(result)
  end

  def test_section_widths_follow_ratio
    spec = { 'type' => 'wardrobe',
             'cabinet' => { 'width' => 1218, 'sections' => [{ 'width_ratio' => 1 }, { 'width_ratio' => 2 }] } }
    result = FurnitureFactory.build(spec)
    # usable = 1218 - 2*18 - 18 = 1164 → 388 / 776
    divider = by_name(result, 'Vách 1')
    assert_in_delta 18 + 388, divider.x, EPS
  end

  def test_shelves_are_evenly_spaced
    result = FurnitureFactory.build('type' => 'bookshelf', 'material' => MATERIAL_18,
                                    'cabinet' => { 'height' => 1000, 'plinth_height' => 0,
                                                   'sections' => [{ 'shelves' => 3 }] })
    shelves = result.panels.select { |p| p.role == :shelf }.sort_by(&:z)
    gaps = [shelves[0].z - 18] + shelves.each_cons(2).map { |a, b| b.z - a.max_z } + [1000 - 18 - shelves[-1].max_z]
    gaps.each { |g| assert_in_delta gaps.first, g, EPS }
  end

  def test_door_gap_comes_from_production_settings
    spec = { 'type' => 'wardrobe',
             'material' => { 'thickness' => 17, 'door_thickness' => 17 },
             'cabinet' => { 'width' => 1200,
                            'sections' => [{ 'width_ratio' => 1, 'shelves' => 0, 'doors' => 2 }] },
             'production' => { 'door_gap' => 4 } }
    result = FurnitureFactory.build(spec)
    assert result.ok?, result.errors.inspect
    doors = result.panels.select { |p| p.role == :door }.sort_by(&:x)
    assert_equal 2, doors.size
    doors.each { |d| assert_in_delta 596, d.size_x, EPS }
    assert_in_delta 4, doors[1].x - doors[0].max_x, EPS
  end

  # ---------- Tủ bếp ----------

  def test_kitchen_base_has_countertop_and_plinth
    result = FurnitureFactory.build('type' => 'kitchen_base')
    assert result.ok?, result.errors.inspect
    top = by_name(result, 'Mặt bàn')
    assert_in_delta 720, top.z, EPS
    assert by_name(result, 'Len chân')
    assert_no_overlaps(result)
  end

  def test_kitchen_wall_has_no_plinth
    result = FurnitureFactory.build('type' => 'kitchen_wall')
    assert result.ok?
    assert_nil(result.panels.find { |p| p.role == :plinth })
  end

  # ---------- Giường ----------

  def test_bed_size_follows_mattress
    result = FurnitureFactory.build('type' => 'bed', 'material' => MATERIAL_18,
                                    'bed' => { 'mattress_width' => 1600, 'mattress_length' => 2000 })
    assert result.ok?, result.errors.inspect
    bounds = result.bounds
    assert_in_delta 1600 + 20 + 36, bounds[:max][0], EPS
    assert_in_delta 2000 + 20 + 36, bounds[:max][1], EPS
    assert_equal 12, result.panels.count { |p| p.role == :slat }
    assert by_name(result, 'Đà giữa')
    assert_no_overlaps(result)
  end

  def test_single_bed_has_no_center_beam
    result = FurnitureFactory.build('type' => 'bed', 'bed' => { 'mattress_width' => 1000, 'show_mattress' => false })
    assert result.ok?
    assert_nil(result.panels.find { |p| p.role == :center_beam })
    assert_nil(result.panels.find { |p| p.role == :mattress })
  end

  # ---------- Kiểm tra lỗi ----------

  def test_unknown_type_is_rejected
    result = FurnitureFactory.build('type' => 'sofa')
    refute result.ok?
    assert_match(/không hỗ trợ/, result.errors.first)
  end

  def test_out_of_range_values_are_rejected
    result = FurnitureFactory.build('type' => 'wardrobe', 'cabinet' => { 'width' => 9000 })
    refute result.ok?
    assert(result.errors.any? { |e| e.include?('cabinet.width') })
  end

  def test_too_many_drawers_are_rejected
    spec = { 'type' => 'kitchen_base',
             'cabinet' => { 'sections' => [{ 'drawers' => 6, 'drawer_height' => 200 }] } }
    result = FurnitureFactory.build(spec)
    refute result.ok?
    assert(result.errors.any? { |e| e.include?('hộc kéo') })
  end

  def test_cabinet_type_without_cabinet_is_rejected
    result = FurnitureFactory.build('type' => 'wardrobe', 'cabinet' => nil)
    refute result.ok?
    assert(result.errors.any? { |e| e.include?('cabinet là bắt buộc') })
  end

  def test_symbol_keys_are_accepted
    result = FurnitureFactory.build(type: 'bed', bed: { mattress_width: 1200 })
    assert result.ok?, result.errors.inspect
  end

  def test_full_ai_style_spec_with_nulls
    spec = {
      'type' => 'wardrobe', 'name' => 'Tủ áo 3 cánh',
      'material' => { 'name' => 'Gỗ sồi', 'color' => '#C8A165', 'thickness' => 18,
                      'back_thickness' => 6, 'door_thickness' => 18 },
      'cabinet' => { 'width' => 1500, 'height' => 2200, 'depth' => 600, 'plinth_height' => 80,
                     'countertop' => false,
                     'sections' => [
                       { 'width_ratio' => 1, 'shelves' => 4, 'doors' => 1, 'drawers' => 0, 'drawer_height' => 180 },
                       { 'width_ratio' => 2, 'shelves' => 1, 'doors' => 2, 'drawers' => 2, 'drawer_height' => 180 }
                     ] },
      'bed' => nil
    }
    result = FurnitureFactory.build(spec)
    assert result.ok?, result.errors.inspect
    assert_no_overlaps(result)
  end

  # ---------- Spec sai kiểu (JSON hợp lệ nhưng sai cấu trúc) ----------

  def test_wrong_types_give_errors_not_exceptions
    [
      { 'type' => 'wardrobe', 'cabinet' => 'abc' },
      { 'type' => 'wardrobe', 'material' => 'x' },
      { 'type' => 'bed', 'bed' => { 'frame_height' => [1] } },
      { 'type' => 'wardrobe', 'cabinet' => { 'sections' => 'x' } },
      { 'type' => 'wardrobe', 'cabinet' => { 'sections' => [1, nil] } },
      { 'type' => 'kitchen_base', 'cabinet' => { 'width' => 'rộng' } }
    ].each do |spec|
      result = FurnitureFactory.build(spec)
      refute result.ok?, "phải báo lỗi: #{spec.inspect}"
      refute_empty result.errors
    end
  end

  # ---------- Tủ giày, tủ đầu giường (US-5) ----------

  def test_shoe_cabinet_default
    result = FurnitureFactory.build('type' => 'shoe_cabinet')
    assert result.ok?, result.errors.inspect
    names = result.panels.map(&:name)
    assert_equal 3, result.panels.count { |p| p.role == :shelf } # 1 khoang, không hộc → chỉ đợt rời
    assert_equal 2, names.count { |n| n.start_with?('Cánh') }
    assert_equal 350, result.spec['cabinet']['depth']
    assert_equal 1000, result.spec['cabinet']['width']
    assert_equal 1000, result.spec['cabinet']['height']
  end

  def test_nightstand_default
    result = FurnitureFactory.build('type' => 'nightstand')
    assert result.ok?, result.errors.inspect
    cab = result.spec['cabinet']
    assert_equal [450, 550, 400], [cab['width'], cab['height'], cab['depth']]
    assert_equal 2, result.panels.count { |p| p.role == :drawer_front }
    assert_equal 0, result.panels.count { |p| p.role == :door }
    assert_equal 2, result.panels.count { |p| p.role == :drawer_bottom }
  end

  def test_shoe_cabinet_from_ai_text
    result = FurnitureFactory.build('type' => 'shoe_cabinet', 'cabinet' => { 'width' => 1000, 'height' => 1000 })
    assert result.ok?, result.errors.inspect
  end

  def test_shoe_cabinet_depth_400_is_valid
    result = FurnitureFactory.build('type' => 'shoe_cabinet', 'cabinet' => { 'depth' => 400 })
    assert result.ok?, result.errors.inspect
  end

  # ---------- Ray hộc tính một lần mỗi lần build ----------

  def count_slide_fits
    calls = 0
    original = DrawerSlide.method(:fit)
    DrawerSlide.define_singleton_method(:fit) do |spec|
      calls += 1
      original.call(spec)
    end
    yield
    calls
  ensure
    DrawerSlide.define_singleton_method(:fit, original)
  end

  def test_drawer_slide_fit_computed_once_per_build
    specs = [
      { 'type' => 'wardrobe', 'cabinet' => { 'depth' => 300, 'sections' => [{ 'drawers' => 2, 'drawer_height' => 200 }] } },
      { 'type' => 'desk' },
      { 'type' => 'bed_drawers' }
    ]
    specs.each do |spec|
      result = nil
      calls = count_slide_fits { result = FurnitureFactory.build(spec) }
      assert result.ok?, result.errors.inspect
      assert_equal 1, calls, spec['type']
    end
  end
end
