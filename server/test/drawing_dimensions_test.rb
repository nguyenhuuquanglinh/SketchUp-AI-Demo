# frozen_string_literal: true

require_relative 'test_helper'

class DrawingDimensionsTest < Minitest::Test
  Geometry = AIFurniture::Drawing::Geometry
  Dimensions = AIFurniture::Drawing::Dimensions

  def dims_for(spec)
    result = AICabinet::Core::FurnitureFactory.build(spec)
    assert result.ok?, result.errors.inspect
    [Dimensions.for(Geometry.views(result.panels), result.panels), result]
  end

  def values(dims, **filter)
    dims.select { |d| filter.all? { |k, v| d.public_send(k) == v } }.map(&:value)
  end

  def test_wardrobe_overall_section_and_shelf_dimensions_equal_spec
    dims, = dims_for('type' => 'wardrobe')
    front = dims[:front]
    assert_equal [1200], values(front, axis: :h, side: :bottom)
    assert_equal [2000], values(front, axis: :v, side: :left)
    assert_equal [1166], values(front, axis: :h, side: :top) # 1200 − 2 × 17
    shelves = front.select(&:inside?)
    assert_equal 4, shelves.size # 3 đợt → 4 khoảng lòng
    # tổng lòng + 3 đợt = lòng tủ (2000 − 17 nóc) − (80 len chân + 17 đáy)
    assert_in_delta 1886, shelves.sum { |d| d.b - d.a } + 3 * 17, 0.01
    assert(shelves.all? { |d| d.axis == :v && (d.at - 600).abs < 0.01 })
  end

  def test_wardrobe_side_view_shows_carcass_depth_then_overall_depth
    dims, = dims_for('type' => 'wardrobe')
    side = dims[:side]
    assert_equal [[580, 0], [597, 1]], side.select { |d| d.side == :bottom }.map { |d| [d.value, d.level] }
    assert_equal [2000], values(side, axis: :v)
    top = dims[:top]
    assert_equal [1200], values(top, axis: :h)
    assert_equal [597], values(top, axis: :v)
  end

  def test_sections_and_drawer_front_heights
    spec = { 'type' => 'wardrobe',
             'cabinet' => { 'width' => 1500,
                            'sections' => [{ 'shelves' => 2, 'doors' => 1 },
                                           { 'shelves' => 1, 'drawers' => 2, 'drawer_height' => 180, 'doors' => 1 },
                                           { 'shelves' => 3, 'doors' => 1 }] } }
    dims, result = dims_for(spec)
    front = dims[:front]
    assert_equal [477, 477, 477], values(front, side: :top) # (1500 − 4 × 17) / 3
    gap = result.spec['production']['door_gap']
    drawer_dims = front.select { |d| d.inside? && d.value == (180 - gap).round }
    assert_equal 2, drawer_dims.size
    middle = front.select(&:inside?).group_by(&:at).values.sort_by { |g| g.first.at }[1]
    # khoang giữa: 2 mặt hộc + lòng trên đợt cố định / dưới đợt / trên đợt, không có lòng trong vùng hộc
    drawer_top = drawer_dims.map(&:b).max
    openings = middle - drawer_dims
    assert_equal 2, openings.size
    assert(openings.all? { |d| d.a >= drawer_top - 17 }, openings.inspect)
  end

  def test_bed_heights_on_side_view_and_frame_width
    dims, = dims_for('type' => 'bed')
    assert_equal [1654], values(dims[:front], side: :bottom) # 1600 + 2 × 10 + 2 × 17
    side_right = dims[:side].select { |d| d.side == :right && d.label }
    assert_equal [[350, 'Thành giường / Cuối giường'], [1000, 'Đầu giường']], side_right.map { |d| [d.value, d.label] }
    assert(dims[:front].none?(&:inside?))
  end

  def test_desk_column_drawers
    dims, = dims_for('type' => 'desk')
    assert_equal 2, values(dims[:front], side: :top).size
    assert_equal 1, dims[:front].count(&:inside?)
  end

  def test_overall_dimensions_are_outermost_and_every_type_has_them
    AICabinet::Core::Catalog.types.each do |type|
      dims, = dims_for('type' => type)
      dims.each do |key, list|
        refute_empty list, "#{type} #{key}"
        list.reject(&:inside?).group_by(&:side).each_value do |side_dims|
          overall = side_dims.max_by(&:level)
          assert_equal side_dims.map { |d| d.b - d.a }.max.round(3), (overall.b - overall.a).round(3), "#{type} #{key}"
        end
      end
    end
  end
end
