# frozen_string_literal: true

require_relative '../db_test_helper'

class DesignOptionsRoutesTest < Minitest::Test
  include RouteTestHelpers
  include DBTestHelpers

  ROOM = { 'wall_length' => 2400, 'ceiling_height' => 2700, 'max_depth' => 600 }.freeze

  def option(title)
    result = AICabinet::Core::FurnitureFactory.build('type' => 'wardrobe')
    { title: title, reason: "Lý do #{title}", spec: result.spec, panels: result.panels, bounds: result.bounds }
  end

  def fake(result = { ok: true, options: [option('A'), option('B')], note: '', usage: {} })
    TestDoubles::FakeDesignOptionsService.new(result).tap { |s| use_design_options_service(s) }
  end

  def test_returns_options_with_panels_and_bounds
    service = fake
    post_json '/api/v1/design/options', 'prompt' => 'tủ áo', 'room' => ROOM
    assert_equal 200, last_response.status
    assert_equal %w[A B], json['options'].map { |o| o['title'] }
    first = json['options'].first
    assert_equal 'Lý do A', first['reason']
    assert_equal 'wardrobe', first['spec']['type']
    refute_empty first['panels']
    assert first['panels'].first.key?('size_x')
    assert_equal 3, first['bounds_mm']['max'].size
    call = service.calls.first
    assert_equal({ wall_length: 2400.0, ceiling_height: 2700.0, max_depth: 600.0 }, call[:room])
    assert_equal 'Xưởng mặc định', call[:workshop][:name]
  end

  def test_optional_room_fields_may_be_omitted
    service = fake
    post_json '/api/v1/design/options', 'prompt' => 'tủ áo', 'room' => { 'wall_length' => 2400.5 }
    assert_equal 200, last_response.status
    assert_equal({ wall_length: 2400.5, ceiling_height: nil, max_depth: nil }, service.calls.first[:room])
  end

  # AS-6.4: gợi ý phương án không lưu thiết kế và không gửi lệnh dựng.
  def test_does_not_save_or_build
    fake
    sketchup = TestDoubles::FakeSketchupClient.new
    use_sketchup(sketchup)
    before = repo.list.size
    post_json '/api/v1/design/options', 'prompt' => 'tủ áo', 'room' => ROOM
    assert_equal 200, last_response.status
    assert_empty sketchup.calls
    assert_equal before, repo.list.size
  end

  def test_wall_length_required_and_positive
    service = fake
    [nil, 0, -5, 'abc', '2400', [2400]].each do |bad|
      room = bad.nil? ? {} : { 'wall_length' => bad }
      post_json '/api/v1/design/options', 'prompt' => 'tủ áo', 'room' => room
      assert_equal 422, last_response.status, "wall_length=#{bad.inspect}"
      assert json['errors'].key?('room.wall_length')
    end
    post_json '/api/v1/design/options', 'prompt' => 'tủ áo', 'room' => ROOM.merge('ceiling_height' => -1)
    assert_equal 422, last_response.status
    assert json['errors'].key?('room.ceiling_height')
    post_json '/api/v1/design/options', 'prompt' => 'tủ áo', 'room' => ROOM.merge('max_depth' => 'sâu')
    assert json['errors'].key?('room.max_depth')
    post_json '/api/v1/design/options', 'prompt' => 'tủ áo', 'room' => 'tường 2m4'
    assert_equal 422, last_response.status
    assert json['errors'].key?('room.wall_length')
    assert_empty service.calls
  end

  def test_missing_prompt_is_400
    service = fake
    post_json '/api/v1/design/options', 'prompt' => '  ', 'room' => ROOM
    assert_equal 400, last_response.status
    assert_empty service.calls
  end

  # AS-6.5: không có phương án nào → báo lý do.
  def test_no_options_returns_422_with_reasons
    fake(ok: false, errors: ['Tường 300 mm quá hẹp cho tủ áo'], usage: {})
    post_json '/api/v1/design/options', 'prompt' => 'tủ áo', 'room' => { 'wall_length' => 300 }
    assert_equal 422, last_response.status
    assert_equal ['Tường 300 mm quá hẹp cho tủ áo'], json['errors']
  end

  def test_ai_error_is_502
    service = Object.new
    def service.call(**)
      raise AIFurniture::Services::DesignService::Error, 'Chưa cấu hình Claude'
    end
    use_design_options_service(service)
    post_json '/api/v1/design/options', 'prompt' => 'tủ áo', 'room' => ROOM
    assert_equal 502, last_response.status
    assert_equal ['Chưa cấu hình Claude'], json['errors']
  end
end
