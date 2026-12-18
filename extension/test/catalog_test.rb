# frozen_string_literal: true

require 'minitest/autorun'
require 'json'
require_relative '../ai_cabinet/core/furniture_factory'
require_relative '../ai_cabinet/core/catalog'

class CatalogTest < Minitest::Test
  include AICabinet::Core

  SCHEMA_PATH = File.expand_path('../../shared/schema/furniture_spec.schema.json', __dir__)

  def test_types_match_registry
    assert_equal FurnitureFactory::REGISTRY.keys.sort, Catalog.types.sort
  end

  # SpecValidator giữ danh sách riêng (tránh vòng require): phải khớp REGISTRY.
  def test_validator_types_match_registry
    assert_equal FurnitureFactory::REGISTRY.keys.sort, SpecValidator::TYPES.sort
  end

  # Thêm loại mới mà quên sửa schema gửi cho Claude / sinh kiểu TS → test đỏ.
  def test_types_match_json_schema
    schema = JSON.parse(File.read(SCHEMA_PATH))
    assert_equal schema['properties']['type']['enum'].sort, Catalog.types.sort
  end

  def test_every_default_spec_is_valid
    Catalog.entries.each do |entry|
      result = FurnitureFactory.build(entry['default_spec'])
      assert result.ok?, "#{entry['type']}: #{result.errors.inspect}"
      assert_equal entry['type'], entry['default_spec']['type']
    end
  end

  def test_labels_are_vietnamese
    assert_equal 'Giường', Catalog.label('bed')
    assert_equal 'Tủ quần áo', Catalog.label('wardrobe')
  end

  def test_new_types_have_vietnamese_labels
    assert_equal 'Giường có ngăn kéo', Catalog.label('bed_drawers')
    assert_equal 'Bàn học', Catalog.label('desk')
    assert_equal 'Tủ giày', Catalog.label('shoe_cabinet')
    assert_equal 'Tủ đầu giường', Catalog.label('nightstand')
  end

  def test_desk_registered_and_builds
    assert_includes Catalog.types, 'desk'
    result = FurnitureFactory.build('type' => 'desk')
    assert result.ok?, result.errors.inspect
    refute_empty result.panels
  end

  def test_desk_slide_note_says_ban_and_appears_once
    spec = { 'type' => 'desk', 'cabinet' => { 'depth' => 400 }, 'production' => { 'drawer_slide_length' => 400 } }
    first = FurnitureFactory.build(spec)
    assert first.ok?, first.errors.inspect
    notes = first.spec['notes'].select { |n| DrawerSlide.note?(n) }
    assert_equal ['Ray 400 mm không vừa lòng bàn sâu 383 mm, dùng ray 350 mm'], notes
    second = FurnitureFactory.build(first.spec)
    assert_equal 1, second.spec['notes'].count { |n| DrawerSlide.note?(n) }
  end
end
