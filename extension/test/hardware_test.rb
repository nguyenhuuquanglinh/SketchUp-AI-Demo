# frozen_string_literal: true

require 'minitest/autorun'
require_relative '../ai_cabinet/core/furniture_factory'
require_relative '../ai_cabinet/core/hardware'

class HardwareTest < Minitest::Test
  include AICabinet::Core

  def door(height)
    Panel.new('Cánh', :door, 0, 0, 0, 300, 17, height, 'door', :all, nil)
  end

  def front
    Panel.new('Mặt hộc', :drawer_front, 0, 0, 0, 500, 17, 200, 'door', :all, nil)
  end

  def spec
    Defaults.apply('type' => 'wardrobe')
  end

  def row(rows, name)
    rows.find { |r| r[:name] == name }
  end

  def test_hinge_thresholds_per_door
    { 900 => 2, 901 => 3, 1500 => 3, 1501 => 4, 2000 => 4, 2001 => 5 }.each do |height, hinges|
      rows = Hardware.call(spec, [door(height)])
      assert_equal hinges, row(rows, 'Bản lề')[:quantity], "cánh cao #{height}"
    end
  end

  def test_hinge_thresholds_tolerate_float_noise
    { 1500.0000001 => 3, 1499.9999999 => 3, 900.0000001 => 2, 2000.0000001 => 4 }.each do |height, hinges|
      rows = Hardware.call(spec, [door(height)])
      assert_equal hinges, row(rows, 'Bản lề')[:quantity], "cánh cao #{height}"
    end
  end

  def test_hinge_detail_groups_by_hinge_count_larger_first
    rows = Hardware.call(spec, [door(2000), door(2000), door(800)])
    hinge = row(rows, 'Bản lề')
    assert_equal 10, hinge[:quantity] # 2 cánh × 4 + 1 cánh × 2
    assert_equal '2 cánh × 4, 1 cánh × 2', hinge[:detail]
    assert_equal({ name: 'Bản lề', unit: 'cái', quantity: 10, detail: '2 cánh × 4, 1 cánh × 2' }, hinge)
  end

  def test_wardrobe_two_doors_and_two_drawers
    result = FurnitureFactory.build(
      'type' => 'wardrobe',
      'cabinet' => { 'width' => 1000, 'depth' => 580, 'height' => 2000, 'plinth_height' => 83,
                     'sections' => [{ 'width_ratio' => 1, 'doors' => 2, 'drawers' => 2, 'drawer_height' => 200,
                                      'shelves' => 0 }] }
    )
    assert result.ok?, result.errors.inspect
    doors = result.panels.select { |p| p.role == :door }
    # cánh nằm trên 2 hộc (chiều cao thân 1917 - 2 × 200 - khe = 1514): 1500 < 1514 ≤ 2000 → 4 bản lề
    assert_equal [1514.0], doors.map(&:size_z).uniq
    rows = Hardware.call(result.spec, result.panels)
    assert_equal %w[Bản\ lề Ray\ hộc\ kéo\ 350\ mm Tay\ nắm], rows.map { |r| r[:name] }
    assert_equal 8, rows[0][:quantity] # 2 cánh × 4
    assert_equal '2 cánh × 4', rows[0][:detail]
    assert_equal({ name: 'Ray hộc kéo 350 mm', unit: 'cặp', quantity: 2, detail: '1 cặp / hộc' }, rows[1])
    assert_equal({ name: 'Tay nắm', unit: 'cái', quantity: 4, detail: '2 cánh + 2 mặt hộc' }, rows[2])
  end

  def test_handle_detail_omits_zero_part
    assert_equal '2 cánh', row(Hardware.call(spec, [door(700), door(700)]), 'Tay nắm')[:detail]
    assert_equal '3 mặt hộc', row(Hardware.call(spec, [front, front, front]), 'Tay nắm')[:detail]
    assert_nil row(Hardware.call(spec, [front]), 'Bản lề')
  end

  def test_shallow_cabinet_uses_shortened_slide_length
    result = FurnitureFactory.build(
      'type' => 'kitchen_wall',
      'cabinet' => { 'width' => 600, 'depth' => 300,
                     'sections' => [{ 'width_ratio' => 1, 'doors' => 0, 'drawers' => 1, 'drawer_height' => 100,
                                      'shelves' => 0 }] }
    )
    assert result.ok?, result.errors.inspect
    # lòng sâu = 300 - hậu 6 = 294; trừ 10 = 284; bội 50 lớn nhất ≤ 284 là 250
    # (tủ nông hơn 266 có hộc giờ bị SpecValidator chặn: ray tối thiểu 250 mm)
    rows = Hardware.call(result.spec, result.panels)
    assert_equal 'Ray hộc kéo 250 mm', rows.map { |r| r[:name] }[0]
    assert_equal 1, rows[0][:quantity]
  end

  def test_no_doors_or_drawers_gives_empty_list
    bed = FurnitureFactory.build('type' => 'bed')
    assert bed.ok?, bed.errors.inspect
    assert_equal [], Hardware.call(bed.spec, bed.panels)
    shelf = FurnitureFactory.build('type' => 'bookshelf')
    assert shelf.ok?, shelf.errors.inspect
    assert_equal [], Hardware.call(shelf.spec, shelf.panels)
  end

  def test_slide_row_counts_only_built_boxes
    # 2 hộc cao 200 → có hộp; ván 17 hộc cao 60 → không hộp. Ray theo số đáy hộc (1 cặp / hộp).
    ok = FurnitureFactory.build('type' => 'wardrobe', 'cabinet' => { 'sections' => [
      { 'width_ratio' => 1, 'drawers' => 2, 'drawer_height' => 200 },
      { 'width_ratio' => 1, 'drawers' => 3, 'drawer_height' => 60 }
    ] })
    assert ok.ok?, ok.errors.inspect
    boxes = ok.panels.count { |p| p.role == :drawer_bottom }
    assert_equal 2, boxes # chỉ khoang 1: 2 hộc; khoang 2: 3 hộc quá thấp
    rows = Hardware.call(ok.spec, ok.panels)
    assert_equal 2, row(rows, 'Ray hộc kéo 350 mm')[:quantity]
    assert_equal 5, row(rows, 'Tay nắm')[:quantity] # tay nắm vẫn theo 5 mặt hộc
  end

  def test_no_slide_row_when_no_box_built
    result = FurnitureFactory.build('type' => 'wardrobe', 'cabinet' => { 'sections' => [
      { 'width_ratio' => 1, 'drawers' => 2, 'drawer_height' => 60 }
    ] })
    assert result.ok?, result.errors.inspect
    rows = Hardware.call(result.spec, result.panels)
    assert_nil(rows.find { |r| r[:name].start_with?('Ray hộc kéo') })
    assert_equal 2, row(rows, 'Tay nắm')[:quantity]
  end
  def test_bed_drawers_slides_and_handles
    bed = FurnitureFactory.build('type' => 'bed_drawers')
    assert bed.ok?, bed.errors.inspect
    rows = Hardware.call(bed.spec, bed.panels)
    assert_equal({ name: 'Ray hộc kéo 350 mm', unit: 'cặp', quantity: 2, detail: '1 cặp / hộc' }, row(rows, 'Ray hộc kéo 350 mm'))
    assert_equal 2, row(rows, 'Tay nắm')[:quantity]
  end
end
