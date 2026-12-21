# frozen_string_literal: true

require 'minitest/autorun'
require_relative '../ai_cabinet/version'

# Loader (ai_cabinet.rb) chỉ được SketchUp nạp, nên không require được ở đây:
# đọc mã nguồn để bảo đảm loader lấy version từ version.rb (một nguồn duy nhất).
class VersionTest < Minitest::Test
  LOADER = File.expand_path('../ai_cabinet.rb', __dir__)
  MAKEFILE = File.expand_path('../../Makefile', __dir__)

  def test_version_is_1_0_0
    assert_equal '1.0.0', AICabinet::VERSION
  end

  def test_loader_reads_version_from_version_rb
    loader = File.read(LOADER)
    assert_match(%r{^require_relative 'ai_cabinet/version'$}, loader)
    assert_match(/ex\.version = AICabinet::VERSION$/, loader)
    refute_match(/ex\.version\s*=\s*'/, loader, 'loader không được ghi cứng version')
  end

  def test_makefile_takes_package_version_and_file_list_from_single_sources
    makefile = File.read(MAKEFILE)
    assert_match(%r{^EXT_VERSION := .*extension/ai_cabinet/version\.rb\)$}, makefile)
    assert_match(%r{ruby bin/package_files\.rb --zip dist/ai_cabinet-\$\(EXT_VERSION\)\.rbz}, makefile)
  end
end
