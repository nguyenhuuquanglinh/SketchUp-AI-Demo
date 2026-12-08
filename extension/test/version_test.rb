# frozen_string_literal: true

require 'minitest/autorun'
require_relative '../ai_cabinet/version'

# Loader (ai_cabinet.rb) chỉ được SketchUp nạp, nên không require được ở đây:
# đọc chuỗi version trong file để bảo đảm hai nơi luôn khớp nhau.
class VersionTest < Minitest::Test
  LOADER = File.expand_path('../ai_cabinet.rb', __dir__)

  def test_version_is_0_2_0
    assert_equal '0.2.0', AICabinet::VERSION
  end

  def test_loader_version_matches_version_rb
    loader_version = File.read(LOADER)[/ex\.version\s*=\s*'([^']+)'/, 1]
    assert_equal AICabinet::VERSION, loader_version
  end
end
