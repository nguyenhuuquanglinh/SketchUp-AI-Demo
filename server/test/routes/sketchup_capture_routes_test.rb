# frozen_string_literal: true

require_relative '../test_helper'

# POST /api/v1/sketchup/capture (US-10): chụp khung nhìn qua lệnh whitelist capture_view, trả PNG base64.
# Dùng cho tool capture_view của MCP server; không gọi AI, không lưu ảnh. Cầu nối giả.
class SketchupCaptureRoutesTest < Minitest::Test
  include RouteTestHelpers

  Client = AIFurniture::Services::SketchupClient
  PNG = "\x89PNG\r\n\x1a\nanh-chup".b

  def setup
    @client = TestDoubles::FakeSketchupClient.new('capture_view' => capture_reply(PNG))
    use_sketchup(@client)
  end

  def capture_reply(data, filename: 'khung-nhin-20261218-101010.png')
    { 'format' => 'png', 'filename' => filename, 'bytes' => data.bytesize, 'data_base64' => [data].pack('m0') }
  end

  def capture(body = {})
    post_json '/api/v1/sketchup/capture', body
  end

  def test_returns_png_base64
    capture
    assert_equal 200, last_response.status, last_response.body
    assert_equal({ 'ok' => true, 'format' => 'png', 'bytes' => PNG.bytesize, 'image_base64' => [PNG].pack('m0') }, json)
  end

  def test_sends_only_server_generated_filename_with_cap
    capture('filename' => '../../x', 'width' => 9999)
    assert_equal 200, last_response.status
    command, params, opts = @client.calls.first
    assert_equal 'capture_view', command
    assert_equal ['filename'], params.keys
    assert_match(/\Akhung-nhin-\d{8}-\d{6}\z/, params['filename'])
    assert_equal 60, opts[:read_timeout]
    assert_equal 8 * 1024 * 1024, opts[:max_bytes]
    assert_equal 1, @client.calls.size
  end

  def test_not_png_is_502
    @client = TestDoubles::FakeSketchupClient.new('capture_view' => capture_reply('GIF89a'.b))
    use_sketchup(@client)
    capture
    assert_equal 502, last_response.status
    assert_equal ['Cầu nối trả ảnh chụp không hợp lệ'], json['errors']
  end

  def test_bad_filename_from_bridge_is_502
    @client = TestDoubles::FakeSketchupClient.new('capture_view' => capture_reply(PNG, filename: '../x.png'))
    use_sketchup(@client)
    capture
    assert_equal 502, last_response.status
  end

  def test_bridge_down_is_503
    @client.error = Client::Unavailable.new('refused')
    capture
    assert_equal 503, last_response.status
    assert_equal ['SketchUp chưa mở hoặc cầu nối chưa bật'], json['errors']
  end

  def test_empty_model_is_409
    @client.error = Client::CommandError.new('empty_model', 'Model chưa có món nội thất nào')
    capture
    assert_equal 409, last_response.status
  end

  def test_requires_json_content_type
    post '/api/v1/sketchup/capture', '{}', 'CONTENT_TYPE' => 'text/plain'
    assert_equal 400, last_response.status
    assert_empty @client.calls
  end
end
