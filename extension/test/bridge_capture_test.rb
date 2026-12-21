# frozen_string_literal: true

require 'minitest/autorun'
require 'json'
require 'tmpdir'
require 'fileutils'
require_relative 'support/fake_sketchup'
require_relative '../ai_cabinet/bridge/command_router'

# Lệnh capture_view: ảnh PNG 1280 × 720 của khung nhìn hiện tại, ghi tạm vào exports/captures/,
# đọc base64 rồi xoá ngay. Dùng lại các kiểm tra an toàn của export_model.
class BridgeCaptureTest < Minitest::Test
  TOKEN = 'secret-token'
  Export = AICabinet::Bridge::Commands::ExportModel
  Capture = AICabinet::Bridge::Commands::CaptureView

  def setup
    @root = Dir.mktmpdir('ai-capture-test')
    @previous_dir = Export.export_dir
    Export.export_dir = File.join(@root, 'exports')
    @dir = File.join(@root, 'exports', 'captures')
    @model = Sketchup::Model.new
    @router = AICabinet::Bridge::CommandRouter.new(model_provider: -> { @model }, token: TOKEN)
  end

  def teardown
    Export.export_dir = @previous_dir
    FileUtils.rm_rf(@root)
  end

  def call(command, params = {})
    line = JSON.generate('id' => 'r1', 'token' => TOKEN, 'command' => command, 'params' => params)
    JSON.parse(@router.handle(line))
  end

  def build_one
    assert call('build_furniture', { 'spec' => { 'type' => 'wardrobe' } })['ok']
  end

  def capture(params)
    call('capture_view', params)
  end

  def assert_error(response, code)
    refute response['ok'], response.inspect
    assert_equal code, response['error']['code']
  end

  def files_under_root
    Dir.glob(File.join(@root, '**', '*'), File::FNM_DOTMATCH).reject { |f| File.directory?(f) || File.symlink?(f) }
  end

  def last_call(op)
    @model.call_log.entries.reverse.find { |e| e['op'] == op }
  end

  def test_capture_view_is_whitelisted
    assert_includes AICabinet::Bridge::Commands::ALL, Capture
    assert_equal 'capture_view', Capture::NAME
  end

  def test_capture_dir_is_captures_under_export_dir
    assert_equal File.join(@root, 'exports', 'captures'), Capture.export_dir
  end

  def test_writes_current_view_at_1280x720_returns_base64_and_deletes_file
    build_one
    written = nil
    view = @model.active_view
    original = view.method(:write_image)
    view.define_singleton_method(:write_image) do |options|
      ok = original.call(options)
      written = File.binread(options[:filename])
      ok
    end
    response = capture('filename' => 'anh-chup-20261218-101010')
    assert response['ok'], response.inspect
    result = response['result']
    assert_equal 'png', result['format']
    assert_equal 'anh-chup-20261218-101010.png', result['filename']
    assert_equal written, result['data_base64'].unpack1('m0')
    assert_equal written.bytesize, result['bytes']
    refute result.key?('saved_to'), 'file đã xoá: không báo đường dẫn'
    call = last_call('write_image')
    assert_equal File.join(@dir, 'anh-chup-20261218-101010.png'), call['options']['filename']
    assert_equal 1280, call['options']['width']
    assert_equal 720, call['options']['height']
    assert_equal false, call['options']['transparent']
    refute(@model.call_log.entries.any? { |e| e['op'].start_with?('camera') }, 'không đổi camera người dùng')
    assert_empty files_under_root, 'ảnh chụp không được giữ lại'
  end

  def test_only_filename_is_used_params_cannot_change_size_or_format
    build_one
    response = capture('filename' => 'a', 'width' => 9999, 'height' => 9999, 'format' => 'skp')
    assert response['ok'], response.inspect
    assert_equal 'a.png', response['result']['filename']
    assert_equal 1280, last_call('write_image')['options']['width']
  end

  def test_unsafe_filenames_are_rejected_and_nothing_is_written
    build_one
    ['../a', 'a/b', '/etc/passwd', 'A', 'a.png', '', 'a' * 81, 5, nil].each do |name|
      assert_error capture('filename' => name), 'invalid_params'
    end
    assert_nil last_call('write_image')
    assert_empty files_under_root
  end

  def test_capture_works_while_editing_inside_a_group
    build_one
    @model.active_path = [@model.entities.items.first]
    response = capture('filename' => 'trong-group')
    assert response['ok'], response.inspect
  end

  def test_list_furniture_still_uses_active_context
    build_one
    @model.active_path = [@model.entities.items.first]
    assert_equal [], call('list_furniture')['result']['items']
  end

  def test_model_without_ai_furniture_is_empty_model
    assert_error capture('filename' => 'a'), 'empty_model'
    assert_nil last_call('write_image')
  end

  def test_no_open_model
    @model = nil
    assert_error capture('filename' => 'a'), 'no_model'
  end

  def test_image_over_5_mib_is_too_large_and_deleted
    build_one
    @model.active_view.define_singleton_method(:write_image) do |options|
      File.binwrite(options[:filename], 'x' * (Capture::MAX_BYTES + 1))
      true
    end
    response = capture('filename' => 'big')
    assert_error response, 'too_large'
    assert_match(/5 MiB/, response['error']['message'])
    assert_empty files_under_root
  end

  def test_write_image_false_is_export_failed_and_leaves_nothing
    build_one
    @model.active_view.define_singleton_method(:write_image) do |options|
      File.binwrite(options[:filename], 'nửa chừng')
      false
    end
    assert_error capture('filename' => 'a'), 'export_failed'
    assert_empty files_under_root
  end

  def test_write_image_raising_leaves_nothing
    build_one
    @model.active_view.define_singleton_method(:write_image) do |options|
      File.binwrite(options[:filename], 'nửa chừng')
      raise 'SketchUp lỗi'
    end
    assert_error capture('filename' => 'a'), 'internal_error'
    assert_empty files_under_root
  end

  def test_capture_dir_symlink_is_refused
    build_one
    real = File.join(@root, 'real')
    FileUtils.mkdir_p(real)
    FileUtils.mkdir_p(File.join(@root, 'exports'))
    File.symlink(real, @dir)
    assert_error capture('filename' => 'a'), 'export_failed'
    assert_empty Dir.children(real)
  end

  def test_existing_capture_file_is_not_overwritten_or_deleted
    build_one
    FileUtils.mkdir_p(@dir)
    File.write(File.join(@dir, 'a.png'), 'cũ')
    response = capture('filename' => 'a')
    assert response['ok'], response.inspect
    assert_equal 'a-2.png', response['result']['filename']
    assert_equal 'cũ', File.read(File.join(@dir, 'a.png'))
    refute File.exist?(File.join(@dir, 'a-2.png'))
  end

  def test_export_model_still_keeps_its_files
    build_one
    response = call('export_model', 'format' => 'png', 'filename' => 'a')
    assert response['ok'], response.inspect
    assert File.file?(File.join(@root, 'exports', 'a.png'))
  end
end
