# frozen_string_literal: true

require 'minitest/autorun'
require 'json'
require 'rbconfig'
require 'open3'
require 'tmpdir'
require_relative 'support/build_log_writer'
require_relative '../ai_cabinet/bridge/command_router'

# Lệnh bin/verify_build_log.rb đối chiếu một file nhật ký đã lưu.
class VerifyBuildLogTest < Minitest::Test
  SCRIPT = File.expand_path('../../bin/verify_build_log.rb', __dir__)

  def setup
    @dir = Dir.mktmpdir('verify-log')
    model = Sketchup::Model.new
    router = AICabinet::Bridge::CommandRouter.new(token: 't', model_provider: -> { model })
    logging = AICabinet::Testing::LoggingRouter.new(
      router, model: model, writer: AICabinet::Testing::BuildLogWriter.new(@dir)
    )
    line = JSON.generate('id' => 'x', 'token' => 't', 'command' => 'build_furniture',
                         'params' => { 'spec' => { 'type' => 'wardrobe' } })
    logging.handle(line + "\n")
    @json = Dir.glob(File.join(@dir, '*.json')).first
  end

  def teardown
    FileUtils.remove_entry(@dir)
  end

  def run_script(path)
    Open3.capture2e(RbConfig.ruby, SCRIPT, path)
  end

  def test_valid_log_passes
    out, status = run_script(@json)
    assert_equal 0, status.exitstatus, out
    assert_match(/ĐẠT: \d+ tấm khớp \(sai lệch ≤ 0,5 mm\), 1 bước Undo/, out)
  end

  def test_tampered_origin_fails
    data = JSON.parse(File.read(@json))
    named = data['calls'].find { |e| e['op'] == 'instance.name=' && e['name'] == 'Hông phải' }
    refute_nil named, 'không thấy tấm Hông phải trong log'
    target = data['calls'].find { |e| e['op'] == 'add_instance' && e['instance'] == named['instance'] }
    target['origin_mm'][0] += 100
    File.write(@json, JSON.generate(data))
    out, status = run_script(@json)
    assert_equal 1, status.exitstatus, out
    assert_includes out, 'KHÔNG ĐẠT:'
    assert_includes out, 'Hông phải'
    assert_includes out, 'lệch'
  end

  def test_missing_file_exits_2
    out, status = run_script(File.join(@dir, 'khong-co.json'))
    assert_equal 2, status.exitstatus, out
  end

  def test_wrong_version_exits_2
    data = JSON.parse(File.read(@json)).merge('version' => 2)
    File.write(@json, JSON.generate(data))
    out, status = run_script(@json)
    assert_equal 2, status.exitstatus
    assert_includes out, 'không đúng định dạng'
  end

  def test_unparsable_json_exits_2
    File.write(@json, '{không phải json')
    out, status = run_script(@json)
    assert_equal 2, status.exitstatus
    assert_includes out, 'không phải JSON hợp lệ'
  end
end
