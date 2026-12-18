# frozen_string_literal: true

require 'minitest/autorun'
require_relative '../ai_cabinet/core/furniture_factory'
require_relative '../ai_cabinet/core/hardware'
require_relative '../ai_cabinet/core/drawer_slide'
require_relative '../ai_cabinet/core/cut_list'

# Giường có ngăn kéo (US-5, T504): mặt hộc dưới thành giường, hộp mở ngang giường,
# 1–4 ngăn, tối đa 2 mỗi bên, xếp từ phía chân giường.
class BedDrawersTest < Minitest::Test
  include AICabinet::Core

  EPS = 0.01
  T = 17.0 # ván mặc định
  BOX_ROLES = %i[drawer_side drawer_back drawer_bottom].freeze
  GEN = Generators::BedGenerator

  def build(bed = {}, type = 'bed_drawers')
    result = FurnitureFactory.build('type' => type, 'bed' => bed)
    assert result.ok?, result.errors.inspect
    result
  end

  def frame_width(result)
    result.panels.find { |p| p.name == 'Đầu giường' }.size_x
  end

  def fronts(result)
    result.panels.select { |p| p.role == :drawer_front }
  end

  def left_fronts(result)
    w = frame_width(result)
    fronts(result).select { |p| p.max_x < w / 2 }.sort_by(&:y)
  end

  def right_fronts(result)
    w = frame_width(result)
    fronts(result).select { |p| p.x > w / 2 }.sort_by(&:y)
  end

  def overlap?(a, b)
    a.x < b.max_x - EPS && b.x < a.max_x - EPS &&
      a.y < b.max_y - EPS && b.y < a.max_y - EPS &&
      a.z < b.max_z - EPS && b.z < a.max_z - EPS
  end

  def assert_within_y(panel, lo, hi)
    assert_operator panel.y, :>=, lo - EPS, "#{panel.name} y = #{panel.y} < #{lo}"
    assert_operator panel.max_y, :<=, hi + EPS, "#{panel.name} max_y = #{panel.max_y} > #{hi}"
  end

  def test_default_has_two_drawers_at_foot_end
    result = build
    assert_equal 2, fronts(result).size
    assert_equal 2, result.panels.count { |p| p.role == :drawer_bottom }
    left = left_fronts(result)
    right = right_fronts(result)
    assert_equal 1, left.size
    assert_equal 1, right.size
    assert_in_delta 0, left[0].x, EPS
    assert_in_delta frame_width(result), right[0].max_x, EPS
    [left[0], right[0]].each { |f| assert_within_y(f, T + 50, T + 750) }
  end

  def test_four_drawers_two_per_side
    result = build('drawers' => 4)
    left = left_fronts(result)
    right = right_fronts(result)
    assert_equal 2, left.size
    assert_equal 2, right.size
    [left[0], right[0]].each { |f| assert_within_y(f, T + 50, T + 750) }
    [left[1], right[1]].each { |f| assert_within_y(f, T + 750, T + 1450) }
    assert_equal 4, result.panels.count { |p| p.role == :drawer_bottom }

    one = build('drawers' => 1)
    assert_equal 1, left_fronts(one).size
    assert_equal 0, right_fronts(one).size

    three = build('drawers' => 3)
    assert_equal 2, left_fronts(three).size
    assert_equal 1, right_fronts(three).size
  end

  def test_front_spans_floor_gap_to_rail
    result = build('frame_height' => 450)
    rail = result.panels.find { |p| p.name == 'Thành trái' }
    front = left_fronts(result)[0]
    assert_in_delta GEN::DRAWER_FLOOR_GAP, front.z, EPS
    assert_operator front.max_z, :<, rail.z
    assert_in_delta T, front.size_x, EPS # dày mặt hộc = door_thickness 17
  end

  def test_boxes_clear_ledgers
    [420, 700].each do |fh|
      result = build('frame_height' => fh, 'drawers' => 4)
      ledger_z = result.panels.select { |p| p.role == :ledger }.map(&:z).min
      boxes = result.panels.select { |p| BOX_ROLES.include?(p.role) }
      refute_empty boxes
      top = boxes.map(&:max_z).max
      assert_operator top, :<=, ledger_z - 10 + EPS, "frame_height #{fh}: đỉnh hộp #{top}, đáy thanh đỡ #{ledger_z}"
      rail = result.panels.find { |p| p.name == 'Thành trái' }
      fronts(result).each { |f| assert_operator f.max_z, :<=, rail.z + EPS, "#{f.name} trùm thành giường" }
    end
  end

  def test_no_overlap
    [700, 1600, 2400].each do |mw|
      [1600, 2000].each do |ml|
        [420, 700].each do |fh|
          result = build('mattress_width' => mw, 'mattress_length' => ml, 'frame_height' => fh, 'drawers' => 4)
          solid = result.panels.reject { |p| p.role == :mattress }
          solid.combination(2).each do |a, b|
            refute overlap?(a, b), "nệm #{mw}x#{ml}, cao #{fh}: #{a.name} chồng lấn #{b.name}"
          end
        end
      end
    end
  end

  def test_slide_length_fits_half_width
    result = build('mattress_width' => 700, 'drawers' => 4)
    w = frame_width(result)
    limit = w / 2 - 15 - T - 10
    length = DrawerSlide.fit(result.spec)[0]
    assert_operator length, :<=, limit
    assert_equal 0, length % 50
    assert_equal 300, length # (754 / 2 - 15 - 17 - 10) = 335 → 300
    # mỗi bên: 754 / 2 - 15 - 17 = 345
    assert_equal ['Ray 350 mm không vừa lòng giường (mỗi bên 345 mm), dùng ray 300 mm'], result.spec['notes']
    side = result.panels.find { |p| p.role == :drawer_side }
    assert_in_delta length, side.size_x, EPS
    rows = Hardware.call(result.spec, result.panels)
    slide = rows.find { |r| r[:name].start_with?('Ray hộc kéo') }
    assert_equal 'Ray hộc kéo 300 mm', slide[:name]
    assert_equal 4, slide[:quantity]
  end

  def test_drawer_part_names_follow_us3
    result = build
    %w[1 2].each do |n|
      ["Mặt hộc #{n}", "Thành hộc #{n} trái", "Thành hộc #{n} phải", "Đáy hộc #{n}", "Hậu hộc #{n}"].each do |name|
        assert(result.panels.any? { |p| p.name == name }, "thiếu #{name}")
      end
    end
    front = fronts(result)[0]
    assert_equal 'door', front.material
    assert_equal :all, front.edges
    box = result.panels.find { |p| p.role == :drawer_side }
    assert_equal 'carcass', box.material
    assert_nil box.edges
  end

  def test_plain_bed_unchanged
    plain = build({}, 'bed')
    assert_equal 0, plain.spec['bed']['drawers']
    expected = ['Đầu giường', 'Cuối giường', 'Thành trái', 'Thành phải', 'Thanh đỡ trái', 'Thanh đỡ phải',
                'Đà giữa', 'Chân giữa'] + (1..12).map { |i| "Nan #{i}" } + ['Nệm']
    assert_equal expected, plain.panels.map(&:name)
    drawer_roles = %i[drawer_front drawer_side drawer_back drawer_bottom drawer_runner]
    refute(plain.panels.any? { |p| drawer_roles.include?(p.role) })
    assert_empty plain.spec['notes']
    assert_equal 'Giường', plain.spec['name']
  end

  def test_constants_and_helpers
    assert_equal 20, GEN::DRAWER_FLOOR_GAP
    assert_equal 700, GEN::DRAWER_LENGTH
    assert_equal 50, GEN::DRAWER_FOOT_OFFSET
    assert_in_delta 450 - 200 - 20, GEN.drawer_box_top(450), EPS
    assert_in_delta 450 - 130 - 30, GEN.ledger_bottom(450), EPS
  end

  def test_drawers_predicate_and_available_depth
    spec = Defaults.apply('type' => 'bed_drawers')
    assert DrawerSlide.drawers?(spec)
    refute DrawerSlide.drawers?(Defaults.apply('type' => 'bed'))
    # nệm 1600: khung 1600 + 20 + 34 = 1654 → 827 - 15 - 17
    assert_in_delta 795, DrawerSlide.available_depth(spec), EPS
    assert_in_delta 580 - 6, DrawerSlide.available_depth(Defaults.apply('type' => 'wardrobe')), EPS
    desk_like = Defaults.apply('type' => 'wardrobe').merge('type' => 'desk')
    assert_in_delta 580 - 17, DrawerSlide.available_depth(desk_like), EPS # bàn: trừ vách yếm
  end
  def test_bed_slide_note_recomputed_not_duplicated
    first = build('mattress_width' => 700)
    again = FurnitureFactory.build(first.spec)
    assert again.ok?, again.errors.inspect
    slide_notes = again.spec['notes'].select { |n| n.start_with?('Ray ') }
    assert_equal 1, slide_notes.size, again.spec['notes'].inspect
    assert DrawerSlide.note?(slide_notes[0])
  end

  def test_default_footboard_matches_frame_height
    bed = Defaults.apply('type' => 'bed_drawers')['bed']
    assert_equal 450, bed['frame_height']
    assert_equal 450, bed['footboard_height']
  end

  # Spec tủ mang khối bed lạc (AI / dữ liệu cũ) vẫn tính ray theo tủ, không theo giường.
  def test_cabinet_with_stray_bed_uses_cabinet_slide
    spec = { 'type' => 'wardrobe', 'bed' => { 'show_mattress' => false },
             'cabinet' => { 'sections' => [{ 'drawers' => 2, 'drawer_height' => 200 }] } }
    result = FurnitureFactory.build(spec)
    assert result.ok?, result.errors.inspect
    assert_equal 350, DrawerSlide.fit(result.spec)[0]
    assert_equal 2, result.panels.count { |p| p.role == :drawer_bottom }
    refute(result.spec['notes'].any? { |n| n.start_with?('Ray ') }, result.spec['notes'].inspect)
  end

  # bed_generator.rb tự nạp đủ phụ thuộc (DrawerSlide), không vòng require.
  def test_bed_generator_loads_alone
    lib = File.expand_path('../ai_cabinet/core/generators/bed_generator', __dir__)
    code = <<~RUBY
      require #{lib.inspect}
      spec = { 'type' => 'bed_drawers', 'material' => { 'thickness' => 17, 'door_thickness' => 17 },
               'production' => { 'door_gap' => 3, 'drawer_slide_gap' => 13, 'drawer_slide_length' => 350 },
               'bed' => { 'mattress_width' => 1600, 'mattress_length' => 2000, 'frame_height' => 450,
                          'headboard_height' => 1000, 'footboard_height' => 450, 'slat_count' => 2,
                          'show_mattress' => false, 'drawers' => 2 } }
      panels = AICabinet::Core::Generators::BedGenerator.call(spec)
      print panels.count { |p| p.role == :drawer_bottom }
    RUBY
    out = IO.popen([RbConfig.ruby, '-w', '-e', code], err: %i[child out], &:read)
    assert_equal '2', out
  end

  # Vách ray: mỗi ô ngăn kéo có 2 vách đứng ở hai đầu ô để bắt ray, cao từ 20 mm tới đáy thành giường.
  def runners(result)
    result.panels.select { |p| p.role == :drawer_runner }
  end

  def test_each_drawer_has_two_runners
    r = build
    rail_bottom = r.spec['bed']['frame_height'] - GEN::RAIL_HEIGHT
    list = runners(r)
    assert_equal 4, list.size
    list.each do |p|
      assert_in_delta T, p.size_y, EPS, p.name
      assert_in_delta GEN::DRAWER_FLOOR_GAP, p.z, EPS, p.name
      assert_in_delta rail_bottom, p.max_z, EPS, p.name
      assert_equal 'carcass', p.material
    end
    assert_equal ['Vách ray 1 phía chân', 'Vách ray 1 phía đầu', 'Vách ray 2 phía chân', 'Vách ray 2 phía đầu'],
                 list.map(&:name).sort
    assert_equal 8, runners(build('drawers' => 4)).size
  end

  # Hộp nằm giữa 2 vách của ô, cách mỗi vách đúng khe ray; vách sâu bằng hộp (theo x).
  def test_box_sits_between_runners_with_slide_gap
    r = build('drawers' => 4)
    gap = r.spec['production']['drawer_slide_gap']
    %w[1 2 3 4].each do |label|
      foot = r.panels.find { |p| p.name == "Vách ray #{label} phía chân" }
      head = r.panels.find { |p| p.name == "Vách ray #{label} phía đầu" }
      bottom = r.panels.find { |p| p.name == "Đáy hộc #{label}" }
      sides = r.panels.select { |p| p.name.start_with?("Thành hộc #{label} ") }
      box_y0 = sides.map(&:y).min
      box_y1 = sides.map(&:max_y).max
      assert_in_delta foot.max_y + gap, box_y0, EPS, label
      assert_in_delta head.y - gap, box_y1, EPS, label
      assert_in_delta GEN::DRAWER_LENGTH, head.max_y - foot.y, EPS, label
      [foot, head].each do |runner|
        assert_in_delta sides.map(&:x).min, runner.x, EPS, label
        assert_in_delta sides.map(&:max_x).max, runner.max_x, EPS, label
      end
      assert bottom.y > foot.max_y && bottom.max_y < head.y, label
    end
  end

  def test_cut_list_has_runner_rows
    r = build
    rows = CutList.call(r.spec, r.panels)[:rows]
    row = rows.find { |x| x[:name].start_with?('Vách ray') }
    refute_nil row, rows.map { |x| x[:name] }.inspect
    assert_equal 4, row[:quantity]
  end
  # Biên: ván 50, mặt hộc 25, khe ray 30, nệm hẹp và ngắn nhất, 4 ngăn → vách và hộp dương, không chồng tấm.
  def test_runners_with_thick_board_and_wide_slide_gap
    [420, 700].each do |fh|
      r = FurnitureFactory.build('type' => 'bed_drawers',
                                 'material' => { 'thickness' => 50, 'door_thickness' => 25 },
                                 'production' => { 'drawer_slide_gap' => 30 },
                                 'bed' => { 'mattress_width' => 700, 'mattress_length' => 1600,
                                            'frame_height' => fh, 'drawers' => 4 })
      assert r.ok?, r.errors.inspect
      slide = DrawerSlide.fit(r.spec)[0]
      list = runners(r)
      assert_equal 8, list.size, fh
      list.each do |p|
        assert_in_delta slide, p.size_x, EPS, p.name
        assert_in_delta fh - GEN::RAIL_HEIGHT - GEN::DRAWER_FLOOR_GAP, p.size_z, EPS, p.name
      end
      assert_equal 4, r.panels.count { |p| p.role == :drawer_bottom }, fh
      parts = r.panels.reject { |p| p.role == :mattress }
      parts.combination(2).each { |a, b| refute overlap?(a, b), "#{fh}: #{a.name} ↔ #{b.name}" }
    end
  end
end
