# frozen_string_literal: true

require 'minitest/autorun'
require_relative 'support/build_verifier'
require_relative '../ai_cabinet/core/catalog'

# Mọi loại nội thất phải dựng ra đúng các lệnh SketchUp mà spec yêu cầu,
# cả với spec mặc định lẫn spec ở biên cho phép.
class BuildVerificationTest < Minitest::Test
  Verifier = AICabinet::Testing::BuildVerifier
  Builder = AICabinet::SketchupBridge::FurnitureBuilder
  Catalog = AICabinet::Core::Catalog

  # Spec ở biên, khoá theo loại. Loại mới phải thêm spec biên vào đây.
  EDGE_SPECS = {
    'wardrobe' => {
      'type' => 'wardrobe',
      'cabinet' => {
        'width' => 6000,
        'sections' => Array.new(3) { { 'drawers' => 2, 'doors' => 2, 'shelves' => 1 } }
      }
    },
    'kitchen_base' => {
      'type' => 'kitchen_base',
      'cabinet' => { 'width' => 150, 'sections' => [{ 'doors' => 1 }] }
    },
    'kitchen_wall' => {
      'type' => 'kitchen_wall',
      'cabinet' => { 'height' => 150, 'depth' => 150, 'sections' => [{ 'doors' => 2 }] }
    },
    'bookshelf' => {
      'type' => 'bookshelf',
      'cabinet' => {
        'plinth_height' => 0,
        'sections' => Array.new(4) { { 'shelves' => 6 } }
      }
    },
    'bed' => {
      'type' => 'bed',
      'bed' => { 'mattress_width' => 2400, 'mattress_length' => 2400, 'slat_count' => 0 }
    },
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

  def build_on_fresh_model(spec)
    model = Sketchup::Model.new
    result = Builder.new(model).build(spec)
    [model, result]
  end

  def verify_build(spec)
    model, result = build_on_fresh_model(spec)
    assert result[:ok], "Dựng thất bại: #{result[:errors].inspect}"
    Verifier.verify(model.call_log.entries, spec)
  end

  def spec_for(type, kind)
    kind == :default ? { 'type' => type } : EDGE_SPECS.fetch(type)
  end

  Catalog.types.each do |type|
    %i[default edge].each do |kind|
      define_method("test_#{type}_#{kind}") do
        flunk "thêm spec biên cho #{type}" if kind == :edge && !EDGE_SPECS.key?(type)
        result = verify_build(spec_for(type, kind))
        assert result.ok, result.errors.join("\n")
      end
    end
  end

  def test_every_type_has_edge_spec
    missing = Catalog.types - EDGE_SPECS.keys
    assert_empty missing, "thêm spec biên cho #{missing.join(', ')}"
  end

  # Danh mục lấy từ REGISTRY: thêm loại không cần sửa số đếm, chỉ cần thêm spec biên.
  def test_every_type_verified
    assert_equal AICabinet::Core::FurnitureFactory::REGISTRY.keys, Catalog.types
    refute_empty Catalog.types
    assert_empty EDGE_SPECS.keys - Catalog.types, 'spec biên cho loại không còn đăng ký'
  end

  def test_panel_names_unique_per_type
    Catalog.types.each do |type|
      %i[default edge].each do |kind|
        next if kind == :edge && !EDGE_SPECS.key?(type)

        names = verify_build(spec_for(type, kind)).panels.map { |p| p['name'] }
        assert_equal names.uniq.size, names.size, "#{type}/#{kind} có tên tấm trùng"
      end
    end
  end

  # Tủ bếp dưới có hộc kéo: hộp hộc (thành, hậu, đáy) phải được dựng và khớp,
  # còn phụ kiện (bản lề, ray, tay nắm) chỉ nằm trong danh sách, không phải hình học.
  def test_kitchen_base_with_drawers_builds_all_drawer_boxes
    spec = {
      'type' => 'kitchen_base',
      'cabinet' => { 'sections' => [{ 'drawers' => 3 }, { 'doors' => 1 }] }
    }
    result = verify_build(spec)
    assert result.ok, result.errors.join("\n")

    names = result.panels.map { |p| p['name'] }
    (1..3).each do |i|
      ["Thành hộc K1-#{i} trái", "Thành hộc K1-#{i} phải", "Hậu hộc K1-#{i}", "Đáy hộc K1-#{i}"].each do |n|
        assert_includes names, n
      end
    end
    roles = result.panels.map { |p| p['role'].to_s }
    assert_equal 6, roles.count('drawer_side')
    assert_equal 3, roles.count('drawer_back')
    assert_equal 3, roles.count('drawer_bottom')
    carcass = result.panels.find { |p| p['role'].to_s == 'side' }['material']
    boxes = result.panels.select { |p| %w[drawer_side drawer_back drawer_bottom].include?(p['role'].to_s) }
    assert(boxes.all? { |p| p['material'] == carcass }, 'hộp hộc dùng vật liệu thân tủ')
    # Phụ kiện (bản lề, ray, tay nắm) không có vai trò tấm: chỉ các vai trò hình học của tủ bếp có hộc.
    expected_roles = %w[back bottom countertop divider door drawer_back drawer_bottom drawer_front drawer_side
                        plinth shelf side top]
    assert_equal expected_roles, roles.uniq.sort, 'phụ kiện không được dựng thành tấm'
  end

  def test_failure_midway_aborts
    spec = { 'type' => 'wardrobe' }
    calls = 0
    original = Sketchup::Face.instance_method(:pushpull)
    Sketchup::Face.send(:define_method, :pushpull) do |*args|
      calls += 1
      raise 'lỗi giả lập giữa chừng' if calls >= 3

      original.bind(self).call(*args)
    end
    begin
      model, result = build_on_fresh_model(spec)
    ensure
      Sketchup::Face.send(:define_method, :pushpull, original)
    end

    ops = model.call_log.entries.map { |e| e['op'] }
    assert_includes ops, 'abort_operation'
    refute_includes ops, 'commit_operation'
    assert_equal false, result[:ok]
    assert(Verifier.verify(model.call_log.entries, spec).errors.any? { |e| e.include?('abort') })
  end
end
