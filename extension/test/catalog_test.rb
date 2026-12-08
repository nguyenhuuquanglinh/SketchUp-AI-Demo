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
end
