# frozen_string_literal: true

require_relative '../db_test_helper'

class SketchupRoutesTest < Minitest::Test
  include RouteTestHelpers
  include DBTestHelpers

  Client = AIFurniture::Services::SketchupClient

  def setup
    @client = TestDoubles::FakeSketchupClient.new(
      'ping' => { 'version' => '0.2.0', 'sketchup_version' => '26.0' },
      'model_info' => { 'title' => 'Untitled', 'path' => '', 'furniture_count' => 0 },
      'build_furniture' => { 'ok' => true, 'persistent_id' => 1234, 'panel_count' => 20 },
      'list_furniture' => { 'items' => [{ 'persistent_id' => 1234, 'name' => 'Tủ', 'type' => 'wardrobe' }] },
      'delete_furniture' => { 'deleted' => true }
    )
    use_sketchup(@client)
  end

  def test_status_combines_ping_and_model_info
    get '/api/v1/sketchup/status'
    assert_equal 200, last_response.status
    assert json['connected']
    assert_equal '26.0', json['sketchup_version']
    assert_equal 'Untitled', json['model']['title']
  end

  def test_status_when_sketchup_closed_is_503_vietnamese
    @client.error = Client::Unavailable.new('refused')
    get '/api/v1/sketchup/status'
    assert_equal 503, last_response.status
    assert_equal ['SketchUp chưa mở hoặc cầu nối chưa bật'], json['errors']
  end

  def test_wrong_token_is_502_with_guidance
    @client.error = Client::Unauthorized.new('Token không khớp')
    get '/api/v1/sketchup/furniture'
    assert_equal 502, last_response.status
    assert_match(/Cài đặt kết nối/, json['errors'].first)
  end

  def test_build_invalid_spec_is_422_and_never_calls_sketchup
    post_json '/api/v1/sketchup/build', 'spec' => { 'type' => 'wardrobe', 'cabinet' => { 'width' => 50 } }
    assert_equal 422, last_response.status
    assert_empty @client.calls
  end

  def test_build_sends_validated_full_spec
    post_json '/api/v1/sketchup/build', 'spec' => { 'type' => 'bed' }
    assert_equal 200, last_response.status
    assert_equal 1234, json['persistent_id']
    command, params = @client.calls.last
    assert_equal 'build_furniture', command
    assert_equal 1600, params['spec']['bed']['mattress_width'] # đã trộn mặc định
  end

  def test_build_rejected_by_sketchup_validation_is_422
    @client.error = Client::CommandError.new('invalid_spec', 'Spec sai', ['x'])
    post_json '/api/v1/sketchup/build', 'spec' => { 'type' => 'bed' }
    assert_equal 422, last_response.status
    assert_equal ['x'], json['errors']
  end

  def test_list_and_delete
    get '/api/v1/sketchup/furniture'
    assert_equal 1234, json['items'].first['persistent_id']

    delete '/api/v1/sketchup/furniture/1234'
    assert_equal 200, last_response.status
    assert_equal ['delete_furniture', { 'persistent_id' => 1234 }], @client.calls.last
  end

  def test_delete_not_found_is_404
    @client.error = Client::CommandError.new('not_found', 'Không có', nil)
    delete '/api/v1/sketchup/furniture/9'
    assert_equal 404, last_response.status
  end

  def test_no_open_model_is_409_with_message
    @client.error = Client::CommandError.new('no_model', 'Chưa mở model nào trong SketchUp', nil)
    get '/api/v1/sketchup/furniture'
    assert_equal 409, last_response.status
    assert_match(/Chưa mở model/, json['errors'].first)
  end

  def test_delete_non_numeric_id_is_400
    delete '/api/v1/sketchup/furniture/abc'
    assert_equal 400, last_response.status
  end

  def test_build_when_bridge_off_is_503_vietnamese
    @client.error = Client::Unavailable.new('refused')
    post_json '/api/v1/sketchup/build', 'spec' => { 'type' => 'bed' }
    assert_equal 503, last_response.status
    assert_equal ['SketchUp chưa mở hoặc cầu nối chưa bật'], json['errors']
  end

  def test_build_wrong_token_is_502_vietnamese
    @client.error = Client::Unauthorized.new('401')
    post_json '/api/v1/sketchup/build', 'spec' => { 'type' => 'bed' }
    assert_equal 502, last_response.status
    assert_match(/Cài đặt kết nối/, json['errors'].first)
  end

  def test_build_no_model_is_409_vietnamese
    @client.error = Client::CommandError.new('no_model', 'Chưa mở model nào trong SketchUp: mở hoặc tạo một file trước', nil)
    post_json '/api/v1/sketchup/build', 'spec' => { 'type' => 'bed' }
    assert_equal 409, last_response.status
    assert_match(/Chưa mở model/, json['errors'].first)
  end

  def test_build_sends_exactly_the_previewed_spec
    s = { 'type' => 'wardrobe', 'cabinet' => { 'width' => 1500 } }
    post_json '/api/v1/preview', 'spec' => s
    assert_equal 200, last_response.status
    previewed = json['spec']
    post_json '/api/v1/sketchup/build', 'spec' => s
    assert_equal 200, last_response.status
    assert_equal previewed, @client.calls.last[1]['spec']
  end

  def test_build_sends_spec_with_active_workshop_rules
    post_json '/api/v1/workshops',
              'name' => 'Xưởng A',
              'materials' => [{ 'name' => 'MDF lõi xanh', 'color' => '#DDE5D8', 'thickness' => 17,
                                'sheet_length' => 2440, 'sheet_width' => 1220, 'is_default' => true, 'note' => '' }],
              'back_thickness' => 6, 'door_gap' => 4, 'drawer_slide_gap' => 13,
              'drawer_slide_length' => 350, 'edge_banding' => 'exposed'
    post "/api/v1/workshops/#{JSON.parse(last_response.body)['workshop']['id']}/activate"
    post_json '/api/v1/sketchup/build', 'spec' => { 'type' => 'wardrobe' }
    assert_equal 200, last_response.status
    sent = @client.calls.find { |c| c[0] == 'build_furniture' }[1]['spec']
    assert_equal 4, sent['production']['door_gap']
    assert_equal 'MDF lõi xanh', sent['material']['name']
  end
end
