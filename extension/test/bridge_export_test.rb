# frozen_string_literal: true

require 'minitest/autorun'
require 'json'
require 'tmpdir'
require 'fileutils'
require_relative 'support/fake_sketchup'
require_relative '../ai_cabinet/bridge/command_router'

# Lệnh export_model: chỉ ghi vào thư mục xuất cố định, tên do server sinh, kiểm lại ở đây.
class BridgeExportTest < Minitest::Test
  TOKEN = 'secret-token'
  Export = AICabinet::Bridge::Commands::ExportModel
  Helpers = AICabinet::Bridge::Commands::Helpers

  def setup
    @root = Dir.mktmpdir('ai-export-test')
    @dir = File.join(@root, 'exports')
    @previous_dir = Export.export_dir
    Export.export_dir = @dir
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

  def export(params)
    call('export_model', params)
  end

  def assert_error(response, code)
    refute response['ok'], response.inspect
    assert_equal code, response['error']['code']
  end

  def files_under_root
    Dir.glob(File.join(@root, '**', '*'), File::FNM_DOTMATCH).reject { |f| File.directory?(f) }
  end

  def test_export_model_is_whitelisted
    assert_includes AICabinet::Bridge::Commands::ALL, Export
  end

  def test_default_export_dir_is_documents_ai_furniture_exports
    assert_equal File.join(Dir.home, 'Documents', 'AI-Furniture', 'exports'), Export::DEFAULT_DIR
  end

  def test_skp_writes_copy_into_export_dir_and_returns_base64
    build_one
    response = export('format' => 'skp', 'filename' => 'tu-ao-20261218-153000')
    assert response['ok'], response.inspect
    result = response['result']
    path = File.join(@dir, 'tu-ao-20261218-153000.skp')
    assert File.file?(path)
    assert_equal 'skp', result['format']
    assert_equal 'tu-ao-20261218-153000.skp', result['filename']
    assert_equal path, result['saved_to']
    assert_equal File.size(path), result['bytes']
    assert_equal File.binread(path), result['data_base64'].unpack1('m0')
  end

  def test_skp_uses_save_copy_not_save
    build_one
    export('format' => 'skp', 'filename' => 'a')
    ops = @model.call_log.entries.map { |e| e['op'] }
    assert_includes ops, 'save_copy'
    refute_includes ops, 'save'
    assert_equal '', @model.path # model đang mở không đổi đường dẫn
  end

  def test_existing_file_is_not_overwritten
    build_one
    FileUtils.mkdir_p(@dir)
    File.write(File.join(@dir, 'a.skp'), 'cũ')
    result = export('format' => 'skp', 'filename' => 'a')['result']
    assert_equal 'a-2.skp', result['filename']
    assert_equal 'cũ', File.read(File.join(@dir, 'a.skp'))
  end

  def test_unknown_format_is_rejected
    build_one
    %w[exe rb SKP obj].each do |format|
      assert_error export('format' => format, 'filename' => 'a'), 'invalid_params'
    end
    assert_error export('filename' => 'a'), 'invalid_params'
    assert_empty files_under_root
  end

  def test_unsafe_filenames_are_rejected_and_nothing_is_written
    build_one
    bad = ['../a', '..', 'a/b', '/etc/passwd', 'a\\b', 'A', 'tủ', 'a.skp', 'a b', '', '-a', 'a-', 'a--b',
           'a' * 81, "a\nb", 'a%2e%2e', 5, nil, ['a']]
    bad.each do |name|
      assert_error export('format' => 'skp', 'filename' => name), 'invalid_params'
    end
    assert_empty files_under_root
    refute File.exist?(File.join(@root, 'a.skp'))
  end

  def test_filename_of_max_length_is_accepted
    build_one
    assert export('format' => 'skp', 'filename' => 'a' * 80)['ok']
  end

  # Đang mở sửa bên trong một group (active_entities chỉ còn nội dung group đó):
  # vẫn thấy nội thất ở cấp ngoài cùng, không báo nhầm "model trống".
  def test_export_works_while_editing_inside_a_group
    build_one
    group = @model.entities.items.first
    @model.active_path = [group]
    assert_empty @model.active_entities.to_a.select { |e| e.respond_to?(:persistent_id) && e.get_attribute('ai_cabinet', 'spec_json') }
    %w[skp dae png].each do |format|
      response = export('format' => format, 'filename' => "trong-group-#{format}")
      assert response['ok'], "#{format}: #{response.inspect}"
    end
  end

  # Dựng trong lúc đang mở một group thường (tường, phòng…): nội thất nằm trong group đó,
  # không ở cấp ngoài cùng — xuất vẫn phải thấy nó.
  def test_export_sees_furniture_built_inside_an_open_plain_group
    room = @model.entities.add_group
    @model.active_path = [room]
    build_one
    assert_empty Helpers.furniture_in(@model.entities)
    %w[skp png].each do |format|
      response = export('format' => format, 'filename' => "trong-phong-#{format}")
      assert response['ok'], "#{format}: #{response.inspect}"
    end
  end

  def test_model_without_ai_furniture_is_empty_model
    assert_error export('format' => 'skp', 'filename' => 'a'), 'empty_model'
    assert_empty files_under_root
  end

  def test_no_open_model
    @model = nil
    assert_error export('format' => 'skp', 'filename' => 'a'), 'no_model'
  end

  def test_file_over_limit_is_too_large_and_kept_on_disk
    build_one
    @model.define_singleton_method(:save_copy) do |path|
      File.binwrite(path, 'x' * (Export::MAX_BYTES + 1))
      true
    end
    response = export('format' => 'skp', 'filename' => 'big')
    assert_error response, 'too_large'
    assert_match(/20 MiB/, response['error']['message'])
    assert File.file?(File.join(@dir, 'big.skp'))
  end

  def test_sketchup_returning_false_is_export_failed
    build_one
    @model.define_singleton_method(:save_copy) { |_path| false }
    assert_error export('format' => 'skp', 'filename' => 'a'), 'export_failed'
  end

  def test_sketchup_writing_nothing_is_export_failed
    build_one
    @model.define_singleton_method(:save_copy) { |_path| true }
    assert_error export('format' => 'skp', 'filename' => 'a'), 'export_failed'
  end
  def last_call(op)
    @model.call_log.entries.reverse.find { |e| e['op'] == op }
  end

  def test_dae_uses_model_export_with_fixed_collada_options
    build_one
    response = export('format' => 'dae', 'filename' => 'tu-ao')
    assert response['ok'], response.inspect
    path = File.join(@dir, 'tu-ao.dae')
    assert_equal 'tu-ao.dae', response['result']['filename']
    assert_equal File.binread(path), response['result']['data_base64'].unpack1('m0')
    call = last_call('export')
    assert_equal path, call['path']
    options = call['options']
    assert_equal false, options['selectionset_only']
    assert_equal true, options['triangulated_faces']
    assert_equal false, options['hidden_geometry']
    assert_equal false, options['author_attribution']
  end

  # .dae xuất không kèm texture (nội thất chỉ tô màu): file tải về tự đủ, không sinh thư mục ảnh
  # thừa cạnh file. Cần texture thì xuất .skp.
  def test_dae_options_are_exactly_the_fixed_set_without_textures
    build_one
    export('format' => 'dae', 'filename' => 'tu-ao')
    expected = {
      'triangulated_faces' => true,
      'doublesided_faces' => true,
      'edges' => false,
      'author_attribution' => false,
      'texture_maps' => false,
      'selectionset_only' => false,
      'preserve_instancing' => true,
      'hidden_geometry' => false
    }
    assert_equal expected, last_call('export')['options']
  end

  def test_png_writes_current_view_at_1920x1080
    build_one
    response = export('format' => 'png', 'filename' => 'tu-ao')
    assert response['ok'], response.inspect
    path = File.join(@dir, 'tu-ao.png')
    assert_equal 'tu-ao.png', response['result']['filename']
    assert_equal "\x89PNG".b, File.binread(path)[0, 4]
    call = last_call('write_image')
    assert_equal path, call['options']['filename']
    assert_equal 1920, call['options']['width']
    assert_equal 1080, call['options']['height']
    assert_equal false, call['options']['transparent']
    refute(@model.call_log.entries.any? { |e| e['op'].start_with?('camera') }, 'không đổi camera người dùng')
  end

  def test_dae_export_returning_false_is_export_failed
    build_one
    @model.define_singleton_method(:export) { |_path, _options = nil| false }
    assert_error export('format' => 'dae', 'filename' => 'a'), 'export_failed'
  end

  # Không ghi xuyên qua symlink: tên trùng là symlink (kể cả symlink hỏng) thì lấy hậu tố khác.
  def test_dangling_symlink_with_target_name_is_skipped
    build_one
    FileUtils.mkdir_p(@dir)
    outside = File.join(@root, 'outside.skp')
    File.symlink(outside, File.join(@dir, 'tu-ao-20261218-101010.skp'))
    res = export('format' => 'skp', 'filename' => 'tu-ao-20261218-101010')
    assert res['ok'], res.inspect
    assert_equal 'tu-ao-20261218-101010-2.skp', res['result']['filename']
    refute File.exist?(outside)
  end

  def test_export_dir_that_is_a_symlink_is_refused
    build_one
    real = File.join(@root, 'real')
    FileUtils.mkdir_p(real)
    File.symlink(real, @dir)
    res = export('format' => 'skp', 'filename' => 'tu-ao-20261218-101010')
    refute res['ok'], res.inspect
    assert_equal 'export_failed', res['error']['code']
    assert_empty Dir.children(real)
  end
end
