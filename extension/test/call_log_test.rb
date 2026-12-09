# frozen_string_literal: true

require 'minitest/autorun'
require_relative 'support/fake_sketchup'
require_relative '../ai_cabinet/sketchup/furniture_builder'

class CallLogTest < Minitest::Test
  def build_bookshelf
    model = Sketchup::Model.new
    result = AICabinet::SketchupBridge::FurnitureBuilder.new(model).build('type' => 'bookshelf')
    assert result[:ok], result[:errors].inspect
    model
  end

  def test_records_build_in_order_with_mm
    entries = build_bookshelf.call_log.entries
    ops = entries.map { |e| e['op'] }
    assert_equal 'start_operation', ops.first
    assert_equal 'commit_operation', ops.last
    assert_operator ops.index('add_group'), :<, ops.index('add_instance')

    entries.select { |e| e['op'] == 'definitions.add' }.each do |d|
      mine = entries.select { |e| e['definition'] == d['definition'] }
      assert_equal 1, mine.count { |e| e['op'] == 'add_face' }, d['definition']
      assert_equal 1, mine.count { |e| e['op'] == 'pushpull' }, d['definition']
    end
  end

  def test_units_are_mm
    defaults = AICabinet::Core::Defaults.apply('type' => 'bookshelf')
    width = defaults['cabinet']['width']
    thickness = defaults['material']['thickness']
    entries = build_bookshelf.call_log.entries

    face = entries.find { |e| e['op'] == 'add_face' && e['definition'] == 'Hông trái' }
    xs = face['points_mm'].map { |p| p[0] }
    assert_in_delta thickness, xs.max - xs.min, 0.001

    right = entries.find { |e| e['op'] == 'add_instance' && e['definition'] == 'Hông phải' }
    assert_in_delta width - thickness, right['origin_mm'][0], 0.001
  end

  def test_material_and_role_recorded
    entries = build_bookshelf.call_log.entries
    assert(entries.any? { |e| e['op'] == 'instance.material=' && e['material'].start_with?('AI - ') })
    assert(entries.any? { |e| e['op'] == 'set_attribute' && e['key'] == 'role' })
  end

  def test_mark_and_since
    model = build_bookshelf
    log = model.call_log
    m = log.mark
    AICabinet::SketchupBridge::FurnitureBuilder.new(model).build('type' => 'bookshelf')
    since = log.since(m)
    assert_equal 'start_operation', since.first['op']
    assert_equal log.entries.size - m, since.size
  end

  def test_existing_objects_without_log_still_work
    assert Sketchup::Entities.new.add_face([0, 0, 0], [1, 0, 0], [1, 1, 0])
  end
end
