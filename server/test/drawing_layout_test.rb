# frozen_string_literal: true

require_relative 'test_helper'

class DrawingLayoutTest < Minitest::Test
  Drawing = AIFurniture::Drawing
  Layout = Drawing::Layout

  CABINET_SIZES = [
    { 'width' => 300, 'height' => 300, 'depth' => 150, 'plinth_height' => 0,
      'sections' => [{ 'shelves' => 1, 'doors' => 1, 'drawers' => 0 }] },
    { 'width' => 6000, 'height' => 3000, 'depth' => 1200,
      'sections' => Array.new(12) { { 'shelves' => 4, 'doors' => 1, 'drawers' => 2, 'drawer_height' => 200 } } }
  ].freeze
  DESK_SIZES = [
    { 'width' => 600, 'height' => 600, 'depth' => 400, 'sections' => [{ 'drawers' => 0 }] },
    { 'width' => 6000, 'height' => 900, 'depth' => 900 }
  ].freeze
  BED_SIZES = [
    { 'mattress_width' => 700, 'mattress_length' => 1600, 'frame_height' => 420, 'headboard_height' => 420,
      'footboard_height' => 150 },
    { 'mattress_width' => 2400, 'mattress_length' => 2400, 'headboard_height' => 2000, 'frame_height' => 700,
      'footboard_height' => 1500 }
  ].freeze

  def layout_for(spec, paper)
    result = AICabinet::Core::FurnitureFactory.build(spec)
    return nil unless result.ok?

    views = Drawing::Geometry.views(result.panels)
    Layout.fit(views, Drawing::Dimensions.for(views, result.panels), paper: paper)
  end

  def specs_for(type)
    sizes = { 'bed' => BED_SIZES, 'bed_drawers' => BED_SIZES, 'desk' => DESK_SIZES }.fetch(type, CABINET_SIZES)
    key = %w[bed bed_drawers].include?(type) ? 'bed' : 'cabinet'
    [{ 'type' => type }] + sizes.map { |s| { 'type' => type, key => s } }
  end

  def assert_inside(box, area, msg)
    assert_operator box[0], :>=, area[0] - 1e-6, msg
    assert_operator box[1], :>=, area[1] - 1e-6, msg
    assert_operator box[2], :<=, area[2] + 1e-6, msg
    assert_operator box[3], :<=, area[3] + 1e-6, msg
  end

  def overlap?(a, b)
    a[0] < b[2] && b[0] < a[2] && a[1] < b[3] && b[1] < a[3]
  end

  def test_every_type_smallest_and_largest_fit_on_a3_and_a4_at_the_largest_standard_scale
    checked = Hash.new(0)
    AICabinet::Core::Catalog.types.each do |type|
      specs_for(type).each do |spec|
        %w[a3 a4].each do |paper|
          placement = layout_for(spec, paper)
          next unless placement

          checked[type] += 1
          msg = "#{type} #{spec.inspect} #{paper} 1:#{placement.scale}"
          assert_includes Layout::SCALES, placement.scale, msg
          assert placement.fits, msg
          boxes = placement.views.values.map(&:box)
          boxes.each { |box| assert_inside(box, placement.area, msg) }
          boxes.combination(2).each { |a, b| refute overlap?(a, b), msg }
          assert_text_does_not_overlap(placement, msg)
          larger = Layout::SCALES.take_while { |s| s < placement.scale }.last
          refute Layout.measure(placement.views_input, placement.dims_input, larger, paper).fits, msg if larger
        end
      end
    end
    AICabinet::Core::Catalog.types.each { |type| assert_equal 6, checked[type], "#{type}: mặc định + nhỏ nhất + lớn nhất phải hợp lệ" }
  end

  # Ô chữ trên trang 1: tên hình chiếu + chữ số kích thước của cả 3 hình (mm giấy).
  def text_boxes(placement)
    placement.views.flat_map do |key, placed|
      [[placed.title_box, "#{key}: #{placed.view.title}"]] +
        placed.labels.map { |label| [label.box, "#{key}: #{label.dim.text}"] }
    end
  end

  def assert_text_does_not_overlap(placement, msg)
    boxes = text_boxes(placement)
    boxes.each do |box, name|
      assert_inside(box, placement.area, "#{msg} #{name}")
      assert_operator box[2], :>, box[0], "#{msg} #{name}"
      assert_operator box[3], :>, box[1], "#{msg} #{name}"
    end
    boxes.combination(2).each do |(a, na), (b, nb)|
      refute overlap?(a, b), "#{msg}: chữ '#{na}' #{a.map { |v| v.round(2) }} đè '#{nb}' #{b.map { |v| v.round(2) }}"
    end
  end

  # Tủ cao, hẹp, nông in A4: ba hình rất hẹp so với tên hình chiếu (lỗi cũ: tên đè nhau).
  TALL_NARROW = { 'width' => 300, 'height' => 3000, 'depth' => 150, 'plinth_height' => 0,
                  'sections' => [{ 'shelves' => 1, 'doors' => 1, 'drawers' => 0 }] }.freeze
  # 12 khoang hẹp nhất cho phép (lòng 100 mm), mỗi khoang 3 hộc 100 mm: chữ số không vừa giữa hai đường dóng.
  NARROW_SECTIONS = { 'width' => 12 * 100 + 13 * 17, 'height' => 3000, 'depth' => 600,
                      'sections' => Array.new(12) { { 'shelves' => 3, 'doors' => 1, 'drawers' => 3, 'drawer_height' => 100 } } }.freeze

  def test_tall_narrow_shallow_cabinet_on_a4_titles_and_dimensions_do_not_overlap
    AICabinet::Core::Catalog.types.reject { |t| %w[bed bed_drawers desk].include?(t) }.each do |type|
      %w[a4 a3].each do |paper|
        placement = layout_for({ 'type' => type, 'cabinet' => TALL_NARROW }, paper)
        refute_nil placement, "#{type}: 300 × 3000 × 150 phải hợp lệ"
        msg = "#{type} 300×3000×150 #{paper} 1:#{placement.scale}"
        assert placement.fits, msg
        assert_text_does_not_overlap(placement, msg)
      end
    end
  end

  def test_very_narrow_sections_dimension_text_does_not_overlap
    %w[wardrobe bookshelf kitchen_base].each do |type|
      %w[a4 a3].each do |paper|
        placement = layout_for({ 'type' => type, 'cabinet' => NARROW_SECTIONS }, paper)
        refute_nil placement, "#{type}: 12 khoang 100 mm phải hợp lệ"
        msg = "#{type} 12 khoang hẹp #{paper} 1:#{placement.scale}"
        assert placement.fits, msg
        assert_text_does_not_overlap(placement, msg)
        labels = placement.views[:front].labels
        assert(labels.any? { |l| l.row == 1 }, "#{msg}: chữ không vừa phải xếp so le sang hàng thứ hai")
        labels.select { |l| l.row == 1 || l.outside }.each { |l| refute_nil l.leader, "#{msg}: chữ dời chỗ phải có đường dẫn" }
      end
    end
  end

  # Chữ vừa giữa hai đường dóng thì giữ chỗ cũ: giữa đường đo, hàng sát đường.
  def test_dimension_text_that_fits_stays_centered_on_the_dimension_line
    placement = layout_for({ 'type' => 'wardrobe' }, 'a3')
    front = placement.views[:front]
    overall = front.labels.find { |l| l.dim.side == :bottom }
    assert_equal 0, overall.row
    assert_nil overall.leader
    center = (front.to_paper(overall.dim.a, 0)[0] + front.to_paper(overall.dim.b, 0)[0]) / 2.0
    assert_in_delta center, (overall.box[0] + overall.box[2]) / 2.0, 0.01
  end

  def test_known_scales_for_default_wardrobe
    assert_equal 15, layout_for({ 'type' => 'wardrobe' }, 'a3').scale
    assert_equal 30, layout_for({ 'type' => 'wardrobe' }, 'a4').scale
    assert_equal 10, layout_for({ 'type' => 'nightstand' }, 'a3').scale # (550 + 417) / 5 + lề > 241
  end

  def test_drawing_area_leaves_room_for_title_block
    placement = layout_for({ 'type' => 'wardrobe' }, 'a3')
    assert_equal [420, 297], placement.paper_size
    assert_equal Layout::MARGIN, placement.area[0]
    assert_equal Layout::MARGIN + Layout::TITLE_H + Layout::TITLE_GAP, placement.area[1]
    assert_equal [410, 287], placement.area[2..3]
  end

  def test_front_and_top_share_x_and_front_and_side_share_floor
    placement = layout_for({ 'type' => 'kitchen_base' }, 'a3')
    front = placement.views[:front]
    top = placement.views[:top]
    side = placement.views[:side]
    s = placement.scale.to_f
    assert_in_delta front.to_paper(0, 0)[0], top.to_paper(0, 0)[0]
    assert_in_delta front.to_paper(0, 0)[1], side.to_paper(0, 0)[1]
    assert_operator top.to_paper(0, 0)[1], :>, front.to_paper(0, 800)[1]
    assert_in_delta 800 / s, front.to_paper(800, 0)[0] - front.to_paper(0, 0)[0]
    assert_operator side.box[0], :>, front.box[2]
  end

  def test_too_large_falls_back_to_largest_denominator
    views = { front: fake_view(100_000, 100_000), side: fake_view(100_000, 100_000), top: fake_view(100_000, 100_000) }
    dims = { front: [], side: [], top: [] }
    placement = Layout.fit(views, dims, paper: 'a4')
    assert_equal 100, placement.scale
    refute placement.fits
  end

  def fake_view(width, height)
    Drawing::View.new(key: :front, title: 'x',
                      rects: [Drawing::Rect.new(name: 'a', role: 'side', material: 'carcass', u: 0, v: 0, w: width, h: height)])
  end
end
