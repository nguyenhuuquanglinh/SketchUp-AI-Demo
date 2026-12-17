# frozen_string_literal: true

require 'minitest/autorun'
require_relative '../ai_cabinet/core/defaults'
require_relative '../ai_cabinet/core/spec_validator'
require_relative '../ai_cabinet/core/cut_list'
require_relative '../ai_cabinet/core/hardware'
require_relative '../ai_cabinet/core/drawer_slide'
require_relative '../ai_cabinet/core/generators/desk_generator'

# Bàn học (US-5, T502): mặt bàn ván trên 2 hông, vách yếm sát sau,
# cột hộc treo rộng lòng 400 bên phải ngăn với chỗ để chân bằng "Vách treo".
# desk chưa vào REGISTRY (Task 3) nên gọi DeskGenerator trực tiếp sau Defaults.apply.
class DeskGeneratorTest < Minitest::Test
  include AICabinet::Core

  EPS = 0.01
  T = 17.0 # ván mặc định
  GEN = Generators::DeskGenerator
  BOX_ROLES = %i[drawer_side drawer_back drawer_bottom].freeze

  def desk_spec(cabinet = {}, section = {})
    cab = { 'sections' => [{ 'drawers' => 1, 'drawer_height' => 140, 'doors' => 0, 'shelves' => 0 }.merge(section)] }
    Defaults.apply('type' => 'desk', 'cabinet' => cab.merge(cabinet))
  end

  def build(spec = desk_spec)
    assert_equal [], SpecValidator.validate(spec)
    GEN.call(spec)
  end

  def by_name(panels, name)
    panels.find { |p| p.name == name } || flunk("không có tấm '#{name}': #{panels.map(&:name).inspect}")
  end

  def overlap?(a, b)
    a.x < b.max_x - EPS && b.x < a.max_x - EPS &&
      a.y < b.max_y - EPS && b.y < a.max_y - EPS &&
      a.z < b.max_z - EPS && b.z < a.max_z - EPS
  end

  def assert_no_overlap(panels)
    panels.combination(2).each { |a, b| refute overlap?(a, b), "#{a.name} chồng lấn #{b.name}" }
  end

  def test_constants
    assert_equal 400, GEN::DRAWER_COLUMN
    assert_equal 350, GEN::MODESTY_HEIGHT
    assert_equal 450, GEN::KNEE_CLEARANCE
    assert_equal 500, GEN::MIN_LEG_ROOM
  end

  def test_defaults
    spec = Defaults.apply('type' => 'desk')
    cab = spec['cabinet']
    assert_equal 'Bàn học', spec['name']
    assert_equal [1200, 750, 600, 0, false],
                 cab.values_at('width', 'height', 'depth', 'plinth_height', 'countertop')
    assert_equal 1, cab['sections'].size
    assert_equal [1, 140, 0, 0], cab['sections'][0].values_at('drawers', 'drawer_height', 'doors', 'shelves')
    assert_equal [], SpecValidator.validate(spec)
  end

  def test_desk_top_is_board_on_top_of_sides
    panels = build(Defaults.apply('type' => 'desk'))
    top = by_name(panels, 'Mặt bàn')
    assert_equal :desk_top, top.role
    assert top.cut?
    assert_equal 'carcass', top.material
    assert_equal :all, top.edges
    assert_in_delta 1200, top.size_x, EPS
    assert_in_delta 600, top.size_y, EPS
    assert_in_delta T, top.size_z, EPS
    assert_in_delta 0, top.x, EPS
    assert_in_delta 0, top.y, EPS
    assert_in_delta 750 - T, top.z, EPS
  end

  def test_two_sides_below_top
    panels = build
    sides = panels.select { |p| p.role == :side }
    assert_equal 2, sides.size
    left = by_name(panels, 'Hông trái')
    right = by_name(panels, 'Hông phải')
    [left, right].each do |s|
      assert_in_delta T, s.size_x, EPS
      assert_in_delta 600, s.size_y, EPS
      assert_in_delta 750 - T, s.size_z, EPS
      assert_in_delta 0, s.z, EPS
    end
    assert_in_delta 0, left.x, EPS
    assert_in_delta 1200 - T, right.x, EPS
  end

  def test_modesty_panel_at_back_under_top
    panels = build
    m = by_name(panels, 'Vách yếm')
    assert_equal :modesty, m.role
    assert_in_delta 350, m.size_z, EPS
    assert_in_delta T, m.size_y, EPS
    assert_in_delta 600, m.max_y, EPS
    assert_in_delta 750 - T, m.max_z, EPS
    assert_in_delta T, m.x, EPS
    assert_in_delta 1200 - T, m.max_x, EPS
  end

  def test_hanging_divider_position
    panels = build
    v = by_name(panels, 'Vách treo')
    assert_equal :divider, v.role
    assert_in_delta 1200 - T - 400 - T, v.x, EPS
    assert_in_delta T, v.size_x, EPS
    assert_in_delta 750 - T, v.max_z, EPS
    assert_in_delta 140, v.size_z, EPS
  end

  def test_one_drawer_front_and_box
    panels = build
    fronts = panels.select { |p| p.role == :drawer_front }
    assert_equal 1, fronts.size
    f = fronts.first
    assert_operator f.max_y, :<=, EPS
    assert_in_delta 140 - 3, f.size_z, EPS
    assert_in_delta 750 - T - 1.5, f.max_z, EPS
    assert_equal 1, panels.count { |p| p.role == :drawer_bottom }
    assert_equal 2, panels.count { |p| p.role == :drawer_side }
    assert_equal 1, panels.count { |p| p.role == :drawer_back }
    side = panels.find { |p| p.role == :drawer_side }
    assert_in_delta 100, side.size_z, EPS # hộc 140 - 40
    assert_in_delta 350, side.size_y, EPS
    # Hộp nằm trong cột hộc (lòng 400), lùi khe ray 13 mỗi bên.
    xs = panels.select { |p| BOX_ROLES.include?(p.role) }
    assert_in_delta 1200 - T - 400 + 13, xs.map(&:x).min, EPS
    assert_in_delta 1200 - T - 13, xs.map(&:max_x).max, EPS
  end

  def test_drawers_stack_from_top
    panels = build(desk_spec({}, 'drawers' => 2))
    fronts = panels.select { |p| p.role == :drawer_front }.sort_by(&:z).reverse
    assert_equal 2, fronts.size
    assert_in_delta 750 - T - 1.5, fronts[0].max_z, EPS
    assert_in_delta 750 - T - 140 - 1.5, fronts[1].max_z, EPS
    assert_equal ['Mặt hộc K1-1', 'Mặt hộc K1-2'], fronts.map(&:name)
  end

  def test_cut_list_has_desk_top_and_modesty_rows
    spec = desk_spec
    list = CutList.call(spec, build(spec))
    names = list[:rows].map { |r| r[:name] }
    assert_includes names, 'Mặt bàn'
    assert_includes names, 'Vách yếm'
    assert_equal [], list[:countertop]
    top = list[:rows].find { |r| r[:name] == 'Mặt bàn' }
    assert_equal '4 cạnh', top[:edges]
  end

  def test_no_drawers_no_divider_no_box_no_slides
    spec = desk_spec({}, 'drawers' => 0)
    panels = build(spec)
    assert_nil panels.find { |p| p.name == 'Vách treo' }
    refute(panels.any? { |p| p.role == :drawer_front || BOX_ROLES.include?(p.role) })
    refute(Hardware.call(spec, panels).any? { |r| r[:name].start_with?('Ray') })
  end

  def test_slides_fit_desk_depth_minus_board
    spec = desk_spec('depth' => 400)
    assert_in_delta 400 - T, DrawerSlide.available_depth(spec), EPS
    assert_equal 350, DrawerSlide.fit(spec)[0]
    spec = desk_spec('depth' => 400, 'width' => 1200)
    spec['production']['drawer_slide_length'] = 400
    assert_equal 350, DrawerSlide.fit(spec)[0]
    panels = build(spec)
    assert_in_delta 350, panels.find { |p| p.role == :drawer_side }.size_y, EPS
  end

  def test_no_overlap_default
    assert_no_overlap(build)
  end

  def test_no_overlap_two_drawers
    assert_no_overlap(build(desk_spec({}, 'drawers' => 2)))
  end

  def test_no_overlap_wide_desk
    assert_no_overlap(build(desk_spec({ 'width' => 2400 }, 'drawers' => 2)))
  end

  def test_all_sizes_positive
    build(desk_spec({ 'width' => 951 }, 'drawers' => 2)).each do |p|
      assert_operator p.size_x * p.size_y * p.size_z, :>, 0, p.name
    end
  end
end
