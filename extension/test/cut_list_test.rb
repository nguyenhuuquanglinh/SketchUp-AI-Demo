# frozen_string_literal: true

require 'minitest/autorun'
require_relative '../ai_cabinet/core/furniture_factory'
require_relative '../ai_cabinet/core/catalog'
require_relative '../ai_cabinet/core/cut_list'

class CutListTest < Minitest::Test
  include AICabinet::Core

  # Spec biên (chép từ build_verification_test.rb, file đó cần stub SketchUp nên không require được).
  EDGE_SPECS = {
    'wardrobe' => {
      'type' => 'wardrobe',
      'cabinet' => { 'width' => 6000, 'sections' => Array.new(3) { { 'drawers' => 2, 'doors' => 2, 'shelves' => 1 } } }
    },
    'kitchen_base' => { 'type' => 'kitchen_base', 'cabinet' => { 'width' => 150, 'sections' => [{ 'doors' => 1 }] } },
    'kitchen_wall' => {
      'type' => 'kitchen_wall',
      'cabinet' => { 'height' => 150, 'depth' => 150, 'sections' => [{ 'doors' => 2 }] }
    },
    'bookshelf' => {
      'type' => 'bookshelf',
      'cabinet' => { 'plinth_height' => 0, 'sections' => Array.new(4) { { 'shelves' => 6 } } }
    },
    'bed' => { 'type' => 'bed', 'bed' => { 'mattress_width' => 2400, 'mattress_length' => 2400, 'slat_count' => 0 } },
    'bed_drawers' => {
      'type' => 'bed_drawers',
      'bed' => { 'mattress_width' => 700, 'mattress_length' => 1600, 'frame_height' => 700, 'drawers' => 4 }
    },
    'shoe_cabinet' => {
      'type' => 'shoe_cabinet',
      'cabinet' => { 'depth' => 300, 'sections' => [{ 'shelves' => 8, 'doors' => 2 }] }
    },
    'nightstand' => {
      'type' => 'nightstand',
      'cabinet' => { 'width' => 300, 'sections' => [{ 'drawers' => 2, 'drawer_height' => 60, 'doors' => 0, 'shelves' => 0 }] }
    },
    'desk' => {
      'type' => 'desk',
      'cabinet' => { 'width' => 2400, 'height' => 900, 'sections' => [{ 'drawers' => 2, 'drawer_height' => 140, 'doors' => 0, 'shelves' => 0 }] }
    }
  }.freeze

  WARDROBE = {
    'type' => 'wardrobe', 'name' => 'Tủ áo 3 cánh 2 hộc',
    'material' => { 'thickness' => 17, 'door_thickness' => 17, 'back_thickness' => 6 },
    'cabinet' => {
      'width' => 1800, 'height' => 2000, 'depth' => 580, 'plinth_height' => 80,
      'sections' => [
        { 'width_ratio' => 2, 'shelves' => 3, 'doors' => 2 },
        { 'width_ratio' => 1, 'shelves' => 2, 'doors' => 1, 'drawers' => 2, 'drawer_height' => 200 }
      ]
    }
  }.freeze

  def cut_list_of(spec)
    result = FurnitureFactory.build(spec)
    assert_empty result.errors
    [CutList.call(result.spec, result.panels), result]
  end

  def row(list, name)
    list[:rows].find { |r| r[:name] == name } || flunk("không có dòng #{name}: #{list[:rows].map { |r| r[:name] }}")
  end

  # name, dày, dài, rộng, edges, mét cạnh (mm) — tính tay.
  HAND_ROWS = [
    ['Hông × 2', 17, 2000, 580, '1 dài', 4000],
    ['Đáy', 17, 1766, 580, '1 dài', 1766],
    ['Nóc', 17, 1766, 580, '1 dài', 1766],
    ['Hậu', 6, 1886, 1766, '', 0],
    ['Len chân', 17, 1766, 80, '1 dài', 1766],
    ['Đợt × 3', 17, 1166, 554, '1 dài', 3498],
    ['Cánh × 2', 17, 1917, 592.8, '4 cạnh', 10039],
    ['Mặt hộc × 2', 17, 605.5, 197, '4 cạnh', 3210],
    ['Đợt', 17, 583, 574, '1 dài', 583],
    ['Đợt × 2', 17, 583, 554, '1 dài', 1166],
    ['Cánh', 17, 1517, 605.5, '4 cạnh', 4245],
    ['Vách', 17, 1886, 574, '1 dài', 1886],
    # Hộp hộc: khoang 2 rộng (1800 - 3 * 17) * 1 / 3 = 583; hộp rộng 583 - 2 * 13 = 557;
    # cao 200 - 40 = 160; ray 350; hộp không dán cạnh.
    ['Thành hộc × 4', 17, 350, 160, '', 0],
    ['Hậu hộc × 2', 17, 557 - 2 * 17, 160 - 17, '', 0],
    ['Đáy hộc × 2', 17, 557 - 2 * 17, 350 - 17, '', 0]
  ].freeze

  def test_wardrobe_matches_hand_computed_table
    list, = cut_list_of(WARDROBE)
    assert_equal HAND_ROWS.map(&:first).sort, list[:rows].map { |r| r[:name] }.sort
    HAND_ROWS.each do |name, thickness, length, width, edges, edge_mm|
      r = row(list, name)
      assert_equal 'MDF thường', r[:material], name
      assert_in_delta thickness, r[:thickness], 0.001, name
      assert_in_delta length, r[:length], 0.001, name
      assert_in_delta width, r[:width], 0.001, name
      assert_equal edges, r[:edges], name
      assert_in_delta edge_mm, r[:edge_length_mm], 0.5, name
    end
  end

  def test_wardrobe_summary_and_warnings
    list, = cut_list_of(WARDROBE)
    # 18 tấm cũ + 8 tấm hộp (2 hộc × 4: 2 thành, hậu, đáy)
    assert_equal 18 + 2 * 4, list[:rows].sum { |r| r[:quantity] }
    by_thickness = list[:summary].map { |s| [s[:thickness], s] }.to_h
    assert_equal 'MDF thường', by_thickness[17][:material]
    # 11,94 cũ + hộp: (4 * 350 * 160 + 2 * 523 * 143 + 2 * 523 * 333) / 1e6 = 0,7219 ≈ 0,72
    assert_in_delta 11.94 + 0.72, by_thickness[17][:area_m2], 0.001
    assert_in_delta 3.33, by_thickness[6][:area_m2], 0.001
    assert_in_delta 33.93, list[:summary].sum { |s| s[:edge_banding_m] }, 0.011
    assert_equal ['Hậu: 1886 × 1766 vượt khổ ván 2440 × 1220'], list[:warnings]
    back = row(list, 'Hậu')
    assert back[:oversize]
    assert_equal 'Vượt khổ ván 2440 × 1220', back[:warning]
    assert_nil row(list, 'Đáy')[:warning]
  end

  def test_default_bed
    list, = cut_list_of('type' => 'bed')
    names = list[:rows].map { |r| r[:name] }
    assert_includes names, 'Đầu giường'
    assert_includes names, 'Cuối giường'
    assert_includes names, 'Thành giường × 2'
    refute(names.any? { |n| n.include?('Nệm') })
    wood = list[:solid_wood]
    ledger = wood.find { |w| w[:name] == 'Thanh đỡ' }
    assert_equal 2, ledger[:quantity]
    assert_equal '30 × 30', ledger[:section]
    slat = wood.find { |w| w[:name] == 'Nan' }
    assert_equal 12, slat[:quantity]
    assert_equal '70 × 15', slat[:section]
    assert wood.any? { |w| w[:name] == 'Đà giữa' }
    assert wood.any? { |w| w[:name] == 'Chân giữa' }
  end

  def test_default_shoe_cabinet
    list, = cut_list_of('type' => 'shoe_cabinet')
    assert_equal 3, row(list, 'Đợt × 3')[:quantity]
  end

  # [tên dòng, dày, dài, rộng, số lượng] — so từng dòng.
  def assert_rows(list, expected)
    expected.each do |name, thickness, length, width, quantity|
      r = row(list, name)
      assert_in_delta thickness, r[:thickness], 0.001, name
      assert_in_delta length, r[:length], 0.001, name
      assert_in_delta width, r[:width], 0.001, name
      assert_equal quantity, r[:quantity], name
    end
  end

  # Tủ đầu giường mặc định 450 × 550 × 400, len chân 50, ván 17, hậu 6, 2 hộc cao 230,
  # khe cánh 3, khe ray 13, ray 350 (lòng sâu 394 - 10 ≥ 350).
  #   mặt hộc: 450 - 3 = 447 × 230 - 3 = 227
  #   khoang 450 - 2 * 17 = 416 → hộp rộng 416 - 2 * 13 = 390, lòng hộp 390 - 2 * 17 = 356
  #   hộc dưới: 70..260; hộc trên: 300..490 (đợt cố định ở 501.5) → cao hộp 190
  def test_default_nightstand
    list, = cut_list_of('type' => 'nightstand')
    assert_rows(list, [
                  ['Mặt hộc × 2', 17, 447, 227, 2],
                  ['Thành hộc × 4', 17, 350, 190, 4],
                  ['Hậu hộc × 2', 17, 356, 190 - 17, 2],
                  ['Đáy hộc × 2', 17, 356, 350 - 17, 2]
                ])
  end

  def test_default_desk_top_is_in_cut_list
    list, = cut_list_of('type' => 'desk')
    top = row(list, 'Mặt bàn')
    assert_equal 'desk_top', top[:role].to_s
    assert_empty list[:countertop]
    assert_equal 1, row(list, 'Mặt hộc')[:quantity]
    assert row(list, 'Vách yếm')
  end

  # Giường ngăn kéo mặc định: nệm 1600, cao thành 450, ván 17, cánh 17, khe cánh 3, khe ray 13, ray 350
  # (mỗi bên (1600 + 20 + 34) / 2 - 15 - 17 = 795 ≥ 360).
  #   mặt hộc: 700 - 3 = 697 × (450 - 200) - 20 - 3 = 227
  #   hộp: rộng 700 - 2 * 17 - 2 * 13 = 640, lòng 606; cao 450 - 200 - 20 - 40 = 190
  #   vách ray: sâu theo ray 350 × cao từ 20 tới đáy thành 250 - 20 = 230
  def test_default_bed_drawers
    list, = cut_list_of('type' => 'bed_drawers')
    assert_rows(list, [
                  ['Mặt hộc × 2', 17, 697, 227, 2],
                  ['Thành hộc × 4', 17, 350, 190, 4],
                  ['Hậu hộc × 2', 17, 606, 190 - 17, 2],
                  ['Đáy hộc × 2', 17, 606, 350 - 17, 2],
                  ['Vách ray × 4', 17, 350, 230, 4]
                ])
  end

  def test_default_kitchen_base_countertop
    list, = cut_list_of('type' => 'kitchen_base')
    assert_equal 1, list[:countertop].size
    assert_equal 'Mặt bàn', list[:countertop][0][:name]
    assert_equal 800, list[:countertop][0][:length]
    refute(list[:rows].any? { |r| r[:role] == 'countertop' })
  end

  def test_tall_wardrobe_sides_oversize
    spec = { 'type' => 'wardrobe', 'cabinet' => { 'height' => 2500 } }
    list, = cut_list_of(spec)
    assert row(list, 'Hông × 2')[:oversize]
  end

  def test_invariants_for_every_type
    AICabinet::Core::Catalog.types.each do |type|
      [{ 'type' => type }, EDGE_SPECS.fetch(type)].each do |spec|
        list, result = cut_list_of(spec)
        cut = result.panels.select do |p|
          p.cut? && p.material != 'solid_wood' && p.role.to_s != 'countertop'
        end
        assert_equal cut.size, list[:rows].sum { |r| r[:quantity] }, type
        area = cut.sum { |p| p.cut_size[0] * p.cut_size[1] } / 1_000_000.0
        assert_in_delta area, list[:summary].sum { |s| s[:area_m2] }, 0.01, type
        list[:rows].each { |r| assert r[:length] >= r[:width], "#{type}: #{r[:name]}" }
      end
    end
  end

  def test_doors_differing_by_tiny_amount_merge
    spec = FurnitureFactory.build('type' => 'wardrobe').spec
    a = Panel.new('Cánh 1', :door, 0, 0, 0, 500, 17, 1000, 'door', :all)
    b = Panel.new('Cánh 2', :door, 0, 0, 0, 500.04, 17, 1000, 'door', :all)
    list = CutList.call(spec, [a, b])
    assert_equal 1, list[:rows].size
    assert_equal 'Cánh × 2', list[:rows][0][:name]
    assert_equal 2, list[:rows][0][:quantity]
  end

  # Tủ dưới rộng 400: đáy và nóc chỉ dán cạnh ngắn (rộng), nên mét cạnh phải theo chiều rộng.
  def test_kitchen_base_narrow_top_and_bottom_edge_short_side
    list, = cut_list_of('type' => 'kitchen_base', 'cabinet' => { 'width' => 400, 'sections' => [{ 'doors' => 1 }] })
    ['Đáy', 'Nóc'].each do |name|
      r = row(list, name)
      assert_equal '1 ngắn', r[:edges], name
      assert_in_delta r[:width], r[:edge_length_mm], 0.5, name
      assert_in_delta 366, r[:edge_length_mm], 0.5, name
    end
  end
end
