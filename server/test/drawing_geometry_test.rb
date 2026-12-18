# frozen_string_literal: true

require_relative 'test_helper'

class DrawingGeometryTest < Minitest::Test
  Geometry = AIFurniture::Drawing::Geometry

  def build(spec)
    result = AICabinet::Core::FurnitureFactory.build(spec)
    assert result.ok?, result.errors.inspect
    result.panels
  end

  def test_every_registered_type_has_three_views_with_every_panel
    AICabinet::Core::Catalog.types.each do |type|
      panels = build('type' => type)
      views = Geometry.views(panels)
      assert_equal %i[front side top], views.keys, type
      views.each_value do |view|
        assert_equal panels.size, view.rects.size, "#{type} #{view.key}"
        assert_equal panels.map(&:name).sort, view.rects.map(&:name).sort
      end
    end
  end

  def test_front_view_projects_x_z_and_draws_far_panels_first
    panels = build('type' => 'wardrobe')
    view = Geometry.views(panels)[:front]
    door = panels.find { |p| p.role == :door }
    rect = view.rects.find { |r| r.name == door.name }
    assert_equal [door.x, door.z, door.size_x, door.size_z], [rect.u, rect.v, rect.w, rect.h]
    assert_equal 'door', rect.role
    back_index = view.rects.index { |r| r.role == 'back' }
    door_index = view.rects.index { |r| r.role == 'door' }
    assert_operator back_index, :<, door_index
  end

  def test_side_view_projects_y_z_front_on_the_left
    panels = build('type' => 'wardrobe')
    view = Geometry.views(panels)[:side]
    side = panels.find { |p| p.name == 'Hông phải' }
    rect = view.rects.find { |r| r.name == side.name }
    assert_equal [side.y, side.z, side.size_y, side.size_z], [rect.u, rect.v, rect.w, rect.h]
    # tấm gần người nhìn (bên phải, x lớn) vẽ sau cùng trong nhóm hông
    assert_operator view.rects.index { |r| r.name == 'Hông trái' }, :<, view.rects.index { |r| r.name == 'Hông phải' }
  end

  def test_top_view_projects_x_y_front_at_the_bottom_and_top_panels_last
    panels = build('type' => 'kitchen_base')
    view = Geometry.views(panels)[:top]
    top = panels.find { |p| p.role == :countertop }
    rect = view.rects.find { |r| r.name == top.name }
    assert_equal [top.x, top.y, top.size_x, top.size_y], [rect.u, rect.v, rect.w, rect.h]
    assert_equal 'countertop', view.rects.last.role
  end

  def test_view_bounds
    panels = build('type' => 'wardrobe', 'cabinet' => { 'width' => 1500, 'height' => 2100, 'depth' => 600 })
    views = Geometry.views(panels)
    front = views[:front]
    assert_equal [0, 1500, 0, 2100], [front.min_u, front.max_u, front.min_v, front.max_v].map(&:round)
    assert_equal [1500, 2100], [front.width.round, front.height.round]
    side = views[:side]
    door_t = panels.find { |p| p.role == :door }.size_y
    assert_in_delta 600 + door_t, side.width
    assert_in_delta(-door_t, side.min_u)
    assert_in_delta 600 + door_t, views[:top].height
  end
end
