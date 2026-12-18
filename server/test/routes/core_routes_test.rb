# frozen_string_literal: true

require_relative '../db_test_helper'

# /catalog, /preview, /health
class CoreRoutesTest < Minitest::Test
  include RouteTestHelpers
  include DBTestHelpers

  Client = AIFurniture::Services::SketchupClient

  def setup
    use_sketchup(TestDoubles::FakeSketchupClient.new('ping' => { 'version' => '0.2.0', 'sketchup_version' => '26.0' }))
  end

  def test_catalog_lists_types_with_labels
    get '/api/v1/catalog'
    assert_equal 200, last_response.status
    types = json['types']
    assert_equal AICabinet::Core::Catalog.types, types.map { |t| t['type'] }
    bed = types.find { |t| t['type'] == 'bed' }
    assert_equal 'Giường', bed['label']
    assert_equal 'bed', bed['default_spec']['type']
    drawers = types.find { |t| t['type'] == 'bed_drawers' }
    assert_equal 'Giường có ngăn kéo', drawers['label']
    assert_equal 2, drawers['default_spec']['bed']['drawers']
  end

  def test_preview_valid_spec_returns_panels
    post_json '/api/v1/preview', 'spec' => { 'type' => 'bookshelf' }
    assert_equal 200, last_response.status
    assert json['ok']
    assert_operator json['panels'].size, :>, 5
    assert json['bounds_mm']
  end

  def test_preview_returns_cut_list_for_default_wardrobe
    get '/api/v1/catalog'
    default = json['types'].find { |t| t['type'] == 'wardrobe' }['default_spec']
    post_json '/api/v1/preview', 'spec' => default
    assert_equal 200, last_response.status
    rows = json['cut_list']['rows']
    refute_empty rows
    assert(rows.any? { |r| r['name'] == 'Hông × 2' })
    assert json['cut_list']['summary']
    assert_equal [], json['notes']
  end

  def test_preview_cut_list_top_length_follows_width
    lengths = [1200, 1500].map do |w|
      post_json '/api/v1/preview', 'spec' => { 'type' => 'wardrobe', 'cabinet' => { 'width' => w } }
      json['cut_list']['rows'].find { |r| r['name'] == 'Nóc' }['length']
    end
    refute_equal lengths[0], lengths[1]
  end

  WARDROBE_WITH_DRAWERS = {
    'type' => 'wardrobe',
    'cabinet' => { 'sections' => [{ 'width_ratio' => 1, 'shelves' => 2, 'doors' => 2, 'drawers' => 2,
                                    'drawer_height' => 180 }] }
  }.freeze

  def test_preview_returns_hardware_apart_from_cut_list
    post_json '/api/v1/preview', 'spec' => WARDROBE_WITH_DRAWERS
    assert_equal 200, last_response.status
    # 2 cánh cao 1557 mm → 4 bản lề/cánh; 2 hộc → 2 cặp ray 350; tay nắm = 2 cánh + 2 mặt hộc
    expected = [
      { 'name' => 'Bản lề', 'unit' => 'cái', 'quantity' => 8, 'detail' => '2 cánh × 4' },
      { 'name' => 'Ray hộc kéo 350 mm', 'unit' => 'cặp', 'quantity' => 2, 'detail' => '1 cặp / hộc' },
      { 'name' => 'Tay nắm', 'unit' => 'cái', 'quantity' => 4, 'detail' => '2 cánh + 2 mặt hộc' }
    ]
    assert_equal expected, json['hardware']
    # Mọi dòng bảng cắt đến từ một vai trò tấm ván; phụ kiện không có vai trò tấm.
    rows = json['cut_list']['rows']
    refute_empty rows
    assert(rows.all? { |r| AICabinet::Core::CutList::ROLE_LABELS.key?(r['role']) }, rows.map { |r| r['role'] }.inspect)
  end

  def test_preview_bed_has_empty_hardware
    post_json '/api/v1/preview', 'spec' => { 'type' => 'bed' }
    assert_equal 200, last_response.status
    assert_equal [], json['hardware']
  end

  def test_preview_invalid_spec_has_no_cut_list
    post_json '/api/v1/preview', 'spec' => { 'type' => 'wardrobe', 'cabinet' => { 'width' => 50 } }
    assert_equal 422, last_response.status
    refute json.key?('cut_list')
  end

  def test_preview_invalid_spec_is_422_with_errors
    post_json '/api/v1/preview', 'spec' => { 'type' => 'wardrobe', 'cabinet' => { 'width' => 50 } }
    assert_equal 422, last_response.status
    refute json['ok']
    assert(json['errors'].any? { |e| e.include?('cabinet.width') })
  end

  def test_preview_body_not_json_is_400
    post_json '/api/v1/preview', 'abc'
    assert_equal 400, last_response.status
    assert_equal ['Body không phải JSON hợp lệ'], json['errors']
  end

  def test_preview_body_array_is_400
    post_json '/api/v1/preview', '[1]'
    assert_equal 400, last_response.status
  end

  def test_preview_missing_spec_is_400
    post_json '/api/v1/preview', 'foo' => 1
    assert_equal 400, last_response.status
    assert_match(/spec/, json['errors'].first)
  end

  def test_health_with_sketchup_connected
    get '/api/v1/health'
    assert_equal 200, last_response.status
    assert json['ok']
    assert_equal true, json['sketchup']['connected']
    assert_equal '26.0', json['sketchup']['sketchup_version']
  end

  def test_health_with_sketchup_closed_is_still_200
    client = TestDoubles::FakeSketchupClient.new
    client.error = Client::Unavailable.new('down')
    use_sketchup(client)
    get '/api/v1/health'
    assert_equal 200, last_response.status
    assert_equal false, json['sketchup']['connected']
    assert_match(/SketchUp chưa mở/, json['sketchup']['message'])
  end

  def test_unknown_route_is_json_404
    get '/api/v1/nope'
    assert_equal 404, last_response.status
    refute json['ok']
  end

  def test_preview_spec_with_wrong_types_is_422_not_500
    post_json '/api/v1/preview', 'spec' => { 'type' => 'wardrobe', 'cabinet' => 'abc' }
    assert_equal 422, last_response.status
    refute json['ok']
  end

  # I2: chặn POST chéo site không cần preflight (text/plain) và Origin lạ.
  def test_post_without_json_content_type_is_400
    post '/api/v1/preview', JSON.generate('spec' => { 'type' => 'bed' }), 'CONTENT_TYPE' => 'text/plain'
    assert_equal 400, last_response.status
    assert_match(/application\/json/, json['errors'].first)
  end

  def test_post_from_foreign_origin_is_rejected
    post '/api/v1/preview', JSON.generate('spec' => { 'type' => 'bed' }),
         'CONTENT_TYPE' => 'application/json', 'HTTP_ORIGIN' => 'https://evil.example'
    assert_equal 403, last_response.status
  end

  def test_post_from_same_origin_is_allowed
    post '/api/v1/preview', JSON.generate('spec' => { 'type' => 'bed' }),
         'CONTENT_TYPE' => 'application/json', 'HTTP_ORIGIN' => 'http://example.org'
    assert_equal 200, last_response.status
  end

  # M4: ping cho /health dùng timeout ngắn, không phải 60 s của lệnh dựng.
  def test_health_pings_with_short_read_timeout
    client = TestDoubles::FakeSketchupClient.new('ping' => { 'version' => '0.2.0' })
    use_sketchup(client)
    get '/api/v1/health'
    assert_equal [['ping', {}, { read_timeout: AIFurniture::Helpers::STATUS_TIMEOUT }]], client.calls
  end

  def test_unknown_path_is_404_vietnamese
    get '/api/v1/khong-co'
    assert_equal 404, last_response.status
    assert_equal ['Không có đường dẫn này'], json['errors']
  end

  def activate_workshop_a
    post_json '/api/v1/workshops',
              'name' => 'Xưởng A',
              'materials' => [{ 'name' => 'MDF lõi xanh', 'color' => '#DDE5D8', 'thickness' => 17,
                                'sheet_length' => 2440, 'sheet_width' => 1220, 'is_default' => true, 'note' => '' }],
              'back_thickness' => 6, 'door_gap' => 4, 'drawer_slide_gap' => 13,
              'drawer_slide_length' => 350, 'edge_banding' => 'exposed'
    id = json['workshop']['id']
    post "/api/v1/workshops/#{id}/activate"
    id
  end

  def wardrobe_1200
    get '/api/v1/catalog'
    spec = json['types'].find { |t| t['type'] == 'wardrobe' }['default_spec']
    spec['cabinet']['width'] = 1200
    spec
  end

  def door_widths
    json['panels'].select { |p| p['role'] == 'door' }.map { |p| p['size_x'] }
  end

  def test_preview_applies_active_workshop_without_design_id
    spec = wardrobe_1200
    activate_workshop_a
    post_json '/api/v1/preview', 'spec' => spec
    assert_equal 200, last_response.status
    assert_equal 4, json['spec']['production']['door_gap']
    assert_equal 'MDF lõi xanh', json['spec']['material']['name']
    assert_includes json['notes'], 'Xưởng không có MDF thường, dùng MDF lõi xanh'
    assert_includes door_widths, 596
  end

  def test_preview_with_design_id_keeps_saved_snapshot
    spec = wardrobe_1200
    activate_workshop_a
    post_json '/api/v1/designs', 'name' => 'Tủ A', 'spec' => spec
    design = json['design']
    assert_equal 4, design['spec']['production']['door_gap']
    default = AIFurniture::Repositories::WorkshopRepository.new(AIFurniture::DB.connection).list
                                                            .find { |w| w[:name] == 'Xưởng mặc định' }
    post "/api/v1/workshops/#{default[:id]}/activate"
    post_json '/api/v1/preview', 'spec' => spec
    assert_equal 3, json['spec']['production']['door_gap']
    post_json '/api/v1/preview', 'spec' => spec, 'design_id' => design['id']
    assert_equal 4, json['spec']['production']['door_gap']
    assert_includes door_widths, 596
  end

  def test_preview_with_unknown_design_id_is_404
    post_json '/api/v1/preview', 'spec' => { 'type' => 'wardrobe' }, 'design_id' => 999_999
    assert_equal 404, last_response.status
  end
end
