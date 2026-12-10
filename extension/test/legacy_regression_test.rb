# frozen_string_literal: true

require 'minitest/autorun'
require 'json'
require_relative '../ai_cabinet/core/furniture_factory'

# Thiết kế đã lưu trước giai đoạn 2 (vật liệu 18 mm, không có khối production)
# phải cho ra đúng danh sách tấm như trước (R1, FR-15b).
class LegacyRegressionTest < Minitest::Test
  include AICabinet::Core

  FIXTURE = File.expand_path('fixtures/legacy_panels.json', __dir__)
  KEYS = %w[name role material x y z size_x size_y size_z].freeze
  EPS = 0.01

  def test_legacy_specs_build_identical_panels
    entries = JSON.parse(File.read(FIXTURE))
    assert_equal 3, entries.size
    entries.each do |entry|
      type = entry['spec']['type']
      result = FurnitureFactory.build(entry['spec'])
      assert_empty result.errors, type
      actual = result.panels.map { |p| p.to_h.map { |k, v| [k.to_s, v] }.to_h.select { |k, _| KEYS.include?(k) } }
      expected = entry['panels']
      assert_equal expected.size, actual.size, "#{type}: số tấm"
      expected.zip(actual).each_with_index do |(e, a), i|
        label = "#{type} ##{i} #{e['name']}"
        %w[name role material].each { |k| assert_equal e[k], a[k], "#{label} #{k}" }
        %w[x y z size_x size_y size_z].each { |k| assert_in_delta e[k], a[k], EPS, "#{label} #{k}" }
      end
    end
  end
end
