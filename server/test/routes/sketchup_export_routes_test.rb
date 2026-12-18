# frozen_string_literal: true

require_relative '../db_test_helper'

# POST /api/v1/sketchup/export: server sinh gốc tên an toàn, cầu nối trả file base64, route trả file tải về.
class SketchupExportRoutesTest < Minitest::Test
  include RouteTestHelpers
  include DBTestHelpers

  Client = AIFurniture::Services::SketchupClient
  CONTENT = "FAKE-SKP\x00\xFF".b

  def setup
    @client = TestDoubles::FakeSketchupClient.new('export_model' => reply('tu-ao-20261218-153000.skp', CONTENT))
    use_sketchup(@client)
  end

  def reply(filename, data, bytes: data.bytesize)
    { 'format' => File.extname(filename).delete('.'), 'filename' => filename, 'bytes' => bytes,
      'saved_to' => "/Users/x/Documents/AI-Furniture/exports/#{filename}", 'data_base64' => [data].pack('m0') }
  end

  def export_call
    @client.calls.find { |c| c[0] == 'export_model' }
  end

  def test_skp_returns_attachment_with_decoded_content
    post_json '/api/v1/sketchup/export', 'format' => 'skp', 'name' => 'Tủ áo'
    assert_equal 200, last_response.status, last_response.body
    assert_equal 'application/vnd.sketchup.skp', last_response.media_type
    assert_equal CONTENT, last_response.body.b
    assert_includes last_response.headers['Content-Disposition'], 'attachment; filename="tu-ao-20261218-153000.skp"'
  end

  def test_sends_only_format_and_server_generated_filename
    post_json '/api/v1/sketchup/export', 'format' => 'skp', 'name' => 'Tủ áo Đông ../../etc', 'filename' => '../x'
    command, params, opts = export_call
    assert_equal 'export_model', command
    assert_equal %w[filename format], params.keys.sort
    assert_equal 'skp', params['format']
    assert_match(/\Atu-ao-dong-etc-\d{8}-\d{6}\z/, params['filename'])
    assert_equal 120, opts[:read_timeout]
  end

  def test_missing_or_blank_name_falls_back_to_thiet_ke
    post_json '/api/v1/sketchup/export', 'format' => 'skp'
    assert_match(/\Athiet-ke-\d{8}-\d{6}\z/, export_call[1]['filename'])
    post_json '/api/v1/sketchup/export', 'format' => 'skp', 'name' => ' ★ '
    assert_match(/\Athiet-ke-\d{8}-\d{6}\z/, @client.calls.last[1]['filename'])
  end

  def test_long_name_is_truncated
    post_json '/api/v1/sketchup/export', 'format' => 'skp', 'name' => 'a' * 200
    stem = export_call[1]['filename']
    assert_operator stem.size, :<=, 80
    assert_match(/\A[a-z0-9]+(?:-[a-z0-9]+)*\z/, stem)
  end

  def test_saved_design_name_is_used_for_design_id
    design = repo.create(name: 'Tủ áo phòng ngủ', spec: valid_spec, revision: { source: 'manual' })
    post_json '/api/v1/sketchup/export', 'format' => 'skp', 'design_id' => design[:id], 'name' => 'khác'
    assert_equal 200, last_response.status
    assert_match(/\Atu-ao-phong-ngu-\d{8}-\d{6}\z/, export_call[1]['filename'])
  end

  def test_missing_design_is_404_and_never_calls_sketchup
    post_json '/api/v1/sketchup/export', 'format' => 'skp', 'design_id' => 999_999
    assert_equal 404, last_response.status
    assert_empty @client.calls
  end

  def test_unknown_format_is_422_and_never_calls_sketchup
    ['exe', 'SKP', '', nil, 5].each do |format|
      post_json '/api/v1/sketchup/export', 'format' => format
      assert_equal 422, last_response.status
    end
    assert_match(/skp, dae, png/, json['errors'].first)
    assert_empty @client.calls
  end

  def test_dae_and_png_content_types
    { 'dae' => 'model/vnd.collada+xml', 'png' => 'image/png' }.each do |format, type|
      @client = TestDoubles::FakeSketchupClient.new('export_model' => reply("a.#{format}", 'x'))
      use_sketchup(@client)
      post_json '/api/v1/sketchup/export', 'format' => format
      assert_equal 200, last_response.status
      assert_equal type, last_response.media_type
    end
  end

  def test_empty_model_is_409_vietnamese
    @client.error = Client::CommandError.new('empty_model', 'Model chưa có món nội thất nào: bấm "Dựng trong SketchUp" trước')
    post_json '/api/v1/sketchup/export', 'format' => 'skp'
    assert_equal 409, last_response.status
    assert_match(/Model chưa có món nội thất nào/, json['errors'].first)
  end

  def test_too_large_is_413
    @client.error = Client::CommandError.new('too_large', 'File xuất lớn hơn 20 MiB')
    post_json '/api/v1/sketchup/export', 'format' => 'skp'
    assert_equal 413, last_response.status
    assert_match(/20 MiB/, json['errors'].first)
  end

  def test_bridge_off_is_503
    @client.error = Client::Unavailable.new('refused')
    post_json '/api/v1/sketchup/export', 'format' => 'png'
    assert_equal 503, last_response.status
    assert_equal ['SketchUp chưa mở hoặc cầu nối chưa bật'], json['errors']
  end

  def test_corrupt_base64_is_502
    @client = TestDoubles::FakeSketchupClient.new('export_model' => reply('a.skp', 'x').merge('data_base64' => '@@@'))
    use_sketchup(@client)
    post_json '/api/v1/sketchup/export', 'format' => 'skp'
    assert_equal 502, last_response.status
  end

  def test_size_mismatch_is_502
    @client = TestDoubles::FakeSketchupClient.new('export_model' => reply('a.skp', 'xyz', bytes: 99))
    use_sketchup(@client)
    post_json '/api/v1/sketchup/export', 'format' => 'skp'
    assert_equal 502, last_response.status
  end

  def test_unsafe_filename_from_bridge_is_not_echoed_in_header
    @client = TestDoubles::FakeSketchupClient.new('export_model' => reply('a.skp', 'x').merge('filename' => "a\"\r\nX: y.skp"))
    use_sketchup(@client)
    post_json '/api/v1/sketchup/export', 'format' => 'skp'
    assert_equal 502, last_response.status
  end
  # Kiểm cả chuỗi, không chỉ phần sau "/" cuối cùng.
  def test_filename_with_path_or_header_chars_from_bridge_is_502
    ["a\"\r\nX: y/a.skp", '../a.skp', 'x/a.skp', 'A.skp', 'a.skp.skp'].each do |bad|
      @client = TestDoubles::FakeSketchupClient.new('export_model' => reply('a.skp', 'x').merge('filename' => bad))
      use_sketchup(@client)
      post_json '/api/v1/sketchup/export', 'format' => 'skp'
      assert_equal 502, last_response.status, bad.inspect
      refute_includes last_response.headers['Content-Disposition'].to_s, bad
    end
  end

  def test_non_object_result_from_bridge_is_502
    ['x', ['a'], nil].each do |bad|
      @client = TestDoubles::FakeSketchupClient.new('export_model' => bad)
      use_sketchup(@client)
      post_json '/api/v1/sketchup/export', 'format' => 'skp'
      assert_equal 502, last_response.status, bad.inspect
    end
  end
end
