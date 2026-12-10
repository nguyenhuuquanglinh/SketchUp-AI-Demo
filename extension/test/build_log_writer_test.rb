# frozen_string_literal: true

require 'minitest/autorun'
require 'json'
require 'tmpdir'
require_relative 'support/build_log_writer'
require_relative 'support/build_verifier'
require_relative '../ai_cabinet/bridge/command_router'

# Cầu nối giả lập phải ghi nhật ký mỗi lần dựng để người dùng đối chiếu bằng mắt.
class BuildLogWriterTest < Minitest::Test
  Testing = AICabinet::Testing

  def setup
    @dir = Dir.mktmpdir('bridge-logs')
    @model = Sketchup::Model.new
    @token = 't'
    build_router
  end

  def teardown
    FileUtils.remove_entry(@dir)
  end

  def build_router(token = 't')
    @token = token
    router = AICabinet::Bridge::CommandRouter.new(token: token, model_provider: -> { @model })
    @logging = Testing::LoggingRouter.new(router, model: @model, writer: Testing::BuildLogWriter.new(@dir))
  end

  def send_command(command, params = {})
    line = JSON.generate('id' => 'x', 'token' => @token, 'command' => command, 'params' => params)
    JSON.parse(@logging.handle(line + "\n"))
  end

  def files(ext)
    Dir.glob(File.join(@dir, "*.#{ext}")).sort
  end

  def test_build_writes_json_and_txt
    assert send_command('build_furniture', 'spec' => { 'type' => 'wardrobe' })['ok']
    assert_equal 1, files('json').size
    assert_equal 1, files('txt').size
    json = JSON.parse(File.read(files('json').first))
    assert_equal 'wardrobe', json['params']['spec']['type']
    assert_equal 1, json['version']
    assert Testing::BuildVerifier.verify(json['calls'], json['params']['spec']).ok
  end

  def test_token_is_not_written
    build_router('bi-mat-xyz-123')
    send_command('build_furniture', 'spec' => { 'type' => 'wardrobe' })
    files('json').concat(files('txt')).each do |path|
      refute_includes File.read(path), 'bi-mat-xyz-123'
    end
    assert_empty token_keys(JSON.parse(File.read(files('json').first)))
  end

  def token_keys(node)
    case node
    when Hash then node.keys.select { |k| k == 'token' } + node.values.flat_map { |v| token_keys(v) }
    when Array then node.flat_map { |v| token_keys(v) }
    else []
    end
  end

  def test_each_build_gets_only_its_own_calls
    send_command('build_furniture', 'spec' => { 'type' => 'wardrobe' })
    send_command('build_furniture', 'spec' => { 'type' => 'wardrobe', 'name' => 'Tủ hai' })
    assert_equal 2, files('json').size
    json = JSON.parse(File.read(files('json').last))
    assert_equal 1, json['calls'].count { |c| c['op'] == 'start_operation' }
  end

  def test_failed_build_is_logged_with_error
    send_command('build_furniture', 'spec' => { 'type' => 'wardrobe', 'cabinet' => { 'width' => 50 } })
    json = JSON.parse(File.read(files('json').first))
    assert_equal false, json['response']['ok']
    assert_empty json['calls']
    assert_equal 1, files('txt').size
  end

  def test_non_build_commands_not_logged
    assert send_command('ping')['ok']
    assert_empty files('json')
    assert_empty files('txt')
  end

  def test_wrong_token_build_is_not_logged
    @token = 'sai'
    response = send_command('build_furniture', 'spec' => { 'type' => 'wardrobe' })
    assert_equal 'unauthorized', response['error']['code']
    assert_empty files('json')
    assert_empty files('txt')
  end

  def test_txt_lists_panels_in_mm
    send_command('build_furniture', 'spec' => { 'type' => 'wardrobe', 'material' => { 'thickness' => 18, 'door_thickness' => 18 } })
    lines = File.read(files('txt').first).lines
    assert(lines.any? { |l| l.include?('Hông trái') && l.include?('18') }, lines.join)
  end

  def test_file_name_uses_vietnamese_slug_and_dedupes_same_second
    spec = { 'type' => 'wardrobe', 'name' => 'Tủ Đựng Áo!' }
    2.times { send_command('build_furniture', 'spec' => spec) }
    names = files('json').map { |p| File.basename(p, '.json') }
    assert(names.all? { |n| n =~ /\A\d{8}-\d{6}-tu-dung-ao(-\d+)?\z/ }, names.inspect)
    assert_equal 2, names.uniq.size
  end

  def test_slug_falls_back_when_empty
    assert_equal 'khong-ten', Testing::BuildLogWriter.slug('!!!')
    assert_equal 'tu-bep', Testing::BuildLogWriter.slug('  Tủ  bếp ')
  end

  def test_writer_creates_missing_directory
    nested = File.join(@dir, 'a', 'b')
    json_path, txt_path = Testing::BuildLogWriter.new(nested).write(
      { 'command' => 'build_furniture', 'params' => { 'spec' => { 'type' => 'bed' } } }, { 'ok' => true }, []
    )
    assert File.exist?(json_path)
    assert File.exist?(txt_path)
  end

  class BoomWriter
    def write(*)
      raise Errno::ENOSPC, 'đầy đĩa'
    end
  end

  def test_writer_failure_does_not_break_response
    router = AICabinet::Bridge::CommandRouter.new(token: 't', model_provider: -> { @model })
    logging = Testing::LoggingRouter.new(router, model: @model, writer: BoomWriter.new)
    line = JSON.generate('id' => 'x', 'token' => 't', 'command' => 'build_furniture',
                         'params' => { 'spec' => { 'type' => 'bed' } }) + "\n"
    response = nil
    _out, err = capture_io { response = logging.handle(line) }
    assert JSON.parse(response)['ok']
    assert_includes err, 'Không ghi được nhật ký'
    refute_includes err, 't"'
  end
end
