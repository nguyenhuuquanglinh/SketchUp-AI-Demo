# frozen_string_literal: true

require 'minitest/autorun'
require_relative '../ai_cabinet/core/furniture_factory'
require_relative '../ai_cabinet/core/cut_list'
require_relative '../ai_cabinet/core/drawer_slide'

class DrawerBoxTest < Minitest::Test
  include AICabinet::Core

  EPS = 0.01
  BOX_ROLES = %i[drawer_side drawer_back drawer_bottom].freeze

  # Tủ áo 1 khoang rộng 600, ván 17, hậu 6, sâu 580, khe ray 13, ray 350, 2 hộc cao 200.
  def base_spec(extra_cabinet = {}, material = {}, production = {})
    {
      'type' => 'wardrobe',
      'cabinet' => { 'width' => 600, 'depth' => 580, 'plinth_height' => 0,
                     'sections' => [{ 'width_ratio' => 1, 'drawers' => 2, 'drawer_height' => 200,
                                      'doors' => 0, 'shelves' => 0 }] }.merge(extra_cabinet),
      'material' => { 'thickness' => 17, 'back_thickness' => 6 }.merge(material),
      'production' => { 'drawer_slide_gap' => 13, 'drawer_slide_length' => 350 }.merge(production)
    }
  end

  def build(spec)
    result = FurnitureFactory.build(spec)
    assert result.ok?, result.errors.inspect
    result
  end

  def by_name(result, name)
    result.panels.find { |p| p.name == name } || flunk("không có tấm '#{name}'")
  end

  def overlap?(a, b)
    a.x < b.max_x - EPS && b.x < a.max_x - EPS &&
      a.y < b.max_y - EPS && b.y < a.max_y - EPS &&
      a.z < b.max_z - EPS && b.z < a.max_z - EPS
  end

  def assert_boxes_clear(result)
    boxes = result.panels.select { |p| BOX_ROLES.include?(p.role) }
    others = result.panels.reject { |p| BOX_ROLES.include?(p.role) || p.role == :drawer_front || p.role == :door || p.role == :countertop }
    boxes.each do |b|
      others.each { |o| refute overlap?(b, o), "#{b.name} chồng lấn #{o.name}" }
    end
    boxes.combination(2).each { |a, b| refute overlap?(a, b), "#{a.name} chồng lấn #{b.name}" }
  end

  def test_each_drawer_has_front_two_sides_back_and_bottom
    result = build(base_spec)
    assert_equal 2, result.panels.count { |p| p.role == :drawer_front }
    assert_equal 4, result.panels.count { |p| p.role == :drawer_side }
    assert_equal 2, result.panels.count { |p| p.role == :drawer_back }
    assert_equal 2, result.panels.count { |p| p.role == :drawer_bottom }
    %w[K1-1 K1-2].each do |tag|
      by_name(result, "Thành hộc #{tag} trái")
      by_name(result, "Thành hộc #{tag} phải")
      by_name(result, "Hậu hộc #{tag}")
      by_name(result, "Đáy hộc #{tag}")
    end
  end

  def test_box_size_by_hand
    result = build(base_spec)
    inner = 600 - 2 * 17            # 566
    outer = inner - 2 * 13          # 540
    height = 200 - 40               # 160
    left = by_name(result, 'Thành hộc K1-1 trái')
    right = by_name(result, 'Thành hộc K1-1 phải')
    [left, right].each do |s|
      assert_in_delta 17, s.size_x, EPS
      assert_in_delta 350, s.size_y, EPS
      assert_in_delta height, s.size_z, EPS
    end
    assert_in_delta 17 + 13, left.x, EPS
    assert_in_delta 17 + 13 + outer - 17, right.x, EPS
    assert_in_delta 0, left.y, EPS
    back = by_name(result, 'Hậu hộc K1-1')
    assert_in_delta outer - 2 * 17, back.size_x, EPS # 506
    assert_in_delta 17, back.size_y, EPS
    assert_in_delta height - 17, back.size_z, EPS    # 143
    assert_in_delta 350 - 17, back.y, EPS
    bottom = by_name(result, 'Đáy hộc K1-1')
    assert_in_delta outer - 2 * 17, bottom.size_x, EPS # 506
    assert_in_delta 350 - 17, bottom.size_y, EPS       # 333
    assert_in_delta 17, bottom.size_z, EPS
    assert_in_delta left.z, bottom.z, EPS
    assert_in_delta bottom.max_z, back.z, EPS
    # Chân 0: ô hộc đầu bắt đầu ở 0, +20 cao hơn mặt đáy tủ (17) nên lấy 20.
    assert_in_delta 20, left.z, EPS
    second = by_name(result, 'Thành hộc K1-2 trái')
    assert_in_delta 200 + 20, second.z, EPS
    box = result.panels.select { |p| BOX_ROLES.include?(p.role) }
    assert_equal ['carcass'], box.map(&:material).uniq
    assert box.none? { |p| p.material == 'back' }
  end

  def test_box_parts_have_no_edge_banding
    result = build(base_spec)
    parts = result.panels.select { |p| BOX_ROLES.include?(p.role) }
    refute_empty parts
    assert parts.all? { |p| p.edges.nil? }
  end

  def test_cut_list_labels_box_parts
    result = build(base_spec)
    rows = CutList.call(result.spec, result.panels)[:rows]
    names = rows.map { |r| r[:name].sub(/ × \d+\z/, '') }
    assert_includes names, 'Thành hộc'
    assert_includes names, 'Hậu hộc'
    assert_includes names, 'Đáy hộc'
  end

  def test_slide_shortened_when_cabinet_too_shallow
    result = build(base_spec('depth' => 300))
    expected = 'Ray 350 mm không vừa lòng tủ sâu 294 mm, dùng ray 250 mm'
    assert_equal 1, result.spec['notes'].count(expected)
    assert_equal [250, expected], DrawerSlide.fit(result.spec)
    assert_in_delta 250, by_name(result, 'Thành hộc K1-1 trái').size_y, EPS
    assert result.spec['notes'].all? { |n| n.match?(DrawerSlide::NOTE_PATTERN) }
  end

  def test_note_not_duplicated_and_removed_when_deep_enough
    first = build(base_spec('depth' => 300).merge('notes' => ['Ghi chú khác']))
    again = build(first.spec)
    again = build(again.spec)
    assert_equal 1, again.spec['notes'].count { |n| n.match?(DrawerSlide::NOTE_PATTERN) }
    assert_includes again.spec['notes'], 'Ghi chú khác'
    deeper = again.spec.merge('cabinet' => again.spec['cabinet'].merge('depth' => 580))
    final = build(deeper)
    assert_equal ['Ghi chú khác'], final.spec['notes']
    assert_equal [350, nil], DrawerSlide.fit(final.spec)
  end

  # Mọi hộc đều không có hộp (quá thấp / khoang hẹp) → không có ray, nên không ghi chú rút ray.
  def test_no_slide_note_when_every_box_skipped
    low = base_spec({ 'depth' => 300, 'height' => 1000 }, { 'thickness' => 50, 'door_thickness' => 50 })
    low['cabinet']['sections'][0]['drawer_height'] = 60
    result = build(low)
    assert_equal 0, result.panels.count { |p| p.role == :drawer_bottom }
    assert result.spec['notes'].none? { |n| n.match?(DrawerSlide::SLIDE_NOTE_PATTERN) }, result.spec['notes'].inspect
    assert result.spec['notes'].any? { |n| n.match?(DrawerSlide::LOW_NOTE_PATTERN) }

    narrow = build(base_spec({ 'depth' => 300, 'width' => 210 }, { 'thickness' => 50, 'door_thickness' => 50 }))
    assert_equal ['Khoang K1 quá hẹp để làm hộp hộc'], narrow.spec['notes']
  end

  # Có ít nhất một hộp thì vẫn ghi chú rút ray, đứng trước các ghi chú hộc của generator.
  def test_slide_note_kept_when_some_box_built
    spec = base_spec({ 'depth' => 300, 'width' => 1200 })
    spec['cabinet']['sections'] = [
      { 'width_ratio' => 1, 'drawers' => 2, 'drawer_height' => 200, 'doors' => 0, 'shelves' => 0 },
      { 'width_ratio' => 1, 'drawers' => 3, 'drawer_height' => 60, 'doors' => 0, 'shelves' => 0 }
    ]
    notes = build(spec).spec['notes']
    assert_equal 'Ray 350 mm không vừa lòng tủ sâu 294 mm, dùng ray 250 mm', notes.first
    assert_equal 3, notes.count { |n| n.match?(DrawerSlide::LOW_NOTE_PATTERN) }
  end

  def test_no_slide_note_without_drawers
    spec = base_spec
    spec['cabinet']['sections'][0]['drawers'] = 0
    spec['cabinet']['depth'] = 300
    assert_equal [], build(spec).spec['notes']
  end

  def test_no_box_when_section_too_narrow
    # Ván 50: lòng khoang = 210 - 2 * 50 = 110 <= 2 * 13 + 2 * 50 = 126 → chỉ có mặt hộc.
    result = build(base_spec({ 'width' => 210 }, { 'thickness' => 50, 'door_thickness' => 50 }))
    assert_equal 2, result.panels.count { |p| p.role == :drawer_front }
    assert_equal 0, result.panels.count { |p| BOX_ROLES.include?(p.role) }
    # Khoang hẹp phải có đúng một ghi chú, build lại không lặp.
    assert_equal ['Khoang K1 quá hẹp để làm hộp hộc'], result.spec['notes']
    assert_equal ['Khoang K1 quá hẹp để làm hộp hộc'], build(result.spec).spec['notes']
    # Cùng khoang nhưng đủ rộng (lòng 130 > 126): có hộp.
    wider = build(base_spec({ 'width' => 230 }, { 'thickness' => 50, 'door_thickness' => 50 }))
    assert_equal 8, wider.panels.count { |p| BOX_ROLES.include?(p.role) }
  end

  def test_no_box_when_drawer_too_low_for_board
    spec = base_spec({ 'height' => 1000 }, { 'thickness' => 50, 'door_thickness' => 50 })
    spec['cabinet']['sections'][0]['drawer_height'] = 60
    result = build(spec)
    assert_equal 2, result.panels.count { |p| p.role == :drawer_front }
    assert_equal 0, result.panels.count { |p| BOX_ROLES.include?(p.role) }
    assert_includes result.spec['notes'], 'Hộc K1-1 quá thấp để làm hộp với ván 50 mm'
    assert_includes result.spec['notes'], 'Hộc K1-2 quá thấp để làm hộp với ván 50 mm'
    again = build(result.spec)
    assert_equal 2, again.spec['notes'].size
  end

  def test_no_box_when_inner_height_under_40_with_thin_board
    # ván 17, hộc cao 60: hộp cao 60 - 40 = 20, lòng hộp 20 - 17 = 3 < 40 → không hộp, có ghi chú.
    spec = base_spec({ 'height' => 1000 })
    spec['cabinet']['sections'][0]['drawer_height'] = 60
    result = build(spec)
    assert_equal 2, result.panels.count { |p| p.role == :drawer_front }
    assert_equal 0, result.panels.count { |p| BOX_ROLES.include?(p.role) }
    expected = ['Hộc K1-1 quá thấp để làm hộp với ván 17 mm', 'Hộc K1-2 quá thấp để làm hộp với ván 17 mm']
    assert_equal expected, result.spec['notes']
    assert_equal expected, build(result.spec).spec['notes']
  end

  def test_boxes_do_not_overlap_carcass_or_each_other
    %w[wardrobe kitchen_base kitchen_wall bookshelf].each do |type|
      spec = { 'type' => type }
      spec['cabinet'] = { 'sections' => [{ 'drawers' => 2, 'drawer_height' => 150, 'shelves' => 1 }] }
      assert_boxes_clear(build(spec))
      assert_boxes_clear(build({ 'type' => type }))
    end
    wide = base_spec('width' => 2400, 'height' => 2200,
                     'sections' => Array.new(3) { { 'width_ratio' => 1, 'drawers' => 2, 'drawer_height' => 200, 'doors' => 1, 'shelves' => 2 } })
    assert_boxes_clear(build(wide))
    [[50, 60], [50, 100], [30, 100], [25, 100], [40, 140], [50, 200]].each do |t, h|
      spec = base_spec({ 'height' => 1000 }, { 'thickness' => t, 'door_thickness' => t })
      spec['cabinet']['sections'][0]['drawer_height'] = h
      spec['cabinet']['sections'][0]['shelves'] = 1
      assert_boxes_clear(build(spec))
    end
  end
end
