# frozen_string_literal: true

require 'minitest/autorun'
require_relative 'support/fake_sketchup'
require_relative '../ai_cabinet/sketchup/furniture_builder'

class FurnitureBuilderTest < Minitest::Test
  def setup
    @model = Sketchup::Model.new
    @builder = AICabinet::SketchupBridge::FurnitureBuilder.new(@model)
  end

  def test_builds_one_group_in_one_operation
    result = @builder.build('type' => 'wardrobe')
    assert result[:ok], result[:errors].inspect
    assert_equal [[:start, 'AI: Tủ quần áo'], [:commit]], @model.operations

    groups = @model.active_entities.items
    assert_equal 1, groups.size
    group = groups.first
    assert_equal result[:panel_count], group.entities.items.size
    assert_equal [group], @model.selection.items
    refute_nil group.get_attribute('ai_cabinet', 'spec_json')
  end

  def test_each_panel_is_named_component_with_material
    @builder.build('type' => 'kitchen_base')
    instances = @model.active_entities.items.first.entities.items
    assert(instances.all? { |i| i.is_a?(Sketchup::ComponentInstance) })
    assert(instances.all? { |i| i.material.is_a?(Sketchup::Material) })
    assert(instances.any? { |i| i.name == 'Mặt bàn' })
  end

  def test_faces_are_reversed_before_pushpull
    @builder.build('type' => 'bed')
    faces = @model.definitions.items.flat_map { |d| d.entities.items }
    assert(faces.all? { |f| f.pushed&.positive? })
  end

  def test_invalid_spec_does_not_open_operation
    result = @builder.build('type' => 'wardrobe', 'cabinet' => { 'width' => 50 })
    refute result[:ok]
    assert_empty @model.operations
  end

  def test_second_item_is_placed_to_the_right
    @builder.build('type' => 'bookshelf')
    @builder.build('type' => 'bookshelf')
    second = @model.active_entities.items.last
    assert second.transformation.offset[0].positive?
  end

  def test_materials_are_reused
    @builder.build('type' => 'wardrobe')
    count = @model.materials.size
    @builder.build('type' => 'wardrobe')
    assert_equal count, @model.materials.size
  end
end
