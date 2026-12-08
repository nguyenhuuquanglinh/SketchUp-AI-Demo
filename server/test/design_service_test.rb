# frozen_string_literal: true

# Chạy: cd server && bundle exec ruby -Itest test/design_service_test.rb
# Không gọi Claude thật: dùng client giả trả về JSON cố định.

require 'minitest/autorun'
require 'json'
require_relative '../lib/ai_furniture/services/design_service'

class DesignServiceTest < Minitest::Test
  Block = Struct.new(:type, :text)
  Usage = Struct.new(:input_tokens, :output_tokens)
  Response = Struct.new(:stop_reason, :content, :stop_details, :usage)

  # Client giả: mỗi lần gọi trả về chuỗi JSON kế tiếp trong danh sách.
  class FakeClient
    attr_reader :calls

    def initialize(texts)
      @texts = texts
      @calls = []
    end

    def beta
      self
    end

    def messages
      self
    end

    def create(**params)
      @calls << params
      Response.new(:end_turn, [Block.new(:text, @texts.shift)], nil, Usage.new(100, 20))
    end
  end

  VALID = {
    'type' => 'wardrobe', 'name' => 'Tủ áo 2 cánh',
    'material' => { 'name' => 'MDF', 'color' => '#F2F0EB', 'thickness' => 18,
                    'back_thickness' => 6, 'door_thickness' => 18 },
    'cabinet' => { 'width' => 1200, 'height' => 2000, 'depth' => 580, 'plinth_height' => 80,
                   'countertop' => false,
                   'sections' => [{ 'width_ratio' => 1, 'shelves' => 3, 'doors' => 2,
                                    'drawers' => 0, 'drawer_height' => 180 }] },
    'bed' => nil
  }.freeze

  def test_returns_valid_spec
    client = FakeClient.new([JSON.generate(VALID)])
    result = AIFurniture::Services::DesignService.new(client: client).call(prompt: 'tủ áo 2 cánh')
    assert result[:ok]
    assert_equal 'wardrobe', result[:spec]['type']
    assert_equal 1, client.calls.size
    assert_equal :json_schema, client.calls.first[:output_config][:format_][:type]
  end

  def test_retries_once_with_validation_errors
    bad = JSON.parse(JSON.generate(VALID))
    bad['cabinet']['width'] = 9000
    client = FakeClient.new([JSON.generate(bad), JSON.generate(VALID)])
    result = AIFurniture::Services::DesignService.new(client: client).call(prompt: 'tủ áo')
    assert result[:ok]
    assert_equal 2, client.calls.size
    assert_match(/cabinet.width/, client.calls.last[:messages].last[:content])
  end

  def test_includes_current_spec_when_editing
    client = FakeClient.new([JSON.generate(VALID)])
    AIFurniture::Services::DesignService.new(client: client).call(prompt: 'thêm 1 đợt', current_spec: VALID)
    assert_match(/Spec hiện tại/, client.calls.first[:messages].first[:content])
  end

  def test_reports_model_and_usage_summed_across_attempts
    bad = JSON.parse(JSON.generate(VALID))
    bad['cabinet']['width'] = 9000
    client = FakeClient.new([JSON.generate(bad), JSON.generate(VALID)])
    result = AIFurniture::Services::DesignService.new(client: client, model: 'claude-opus-5-5').call(prompt: 'tủ áo')
    assert_equal({ model: 'claude-opus-5-5', input_tokens: 200, output_tokens: 40 }, result[:usage])
  end
end
