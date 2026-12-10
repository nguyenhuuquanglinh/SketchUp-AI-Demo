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
  WORKSHOP_A = {
    id: 2, name: 'Xưởng A',
    materials: [
      { name: 'MDF thường', color: '#F2F0EB', thickness: 17, sheet_length: 2440,
        sheet_width: 1220, is_default: true, note: '' },
      { name: 'MDF lõi xanh', color: '#DDE5D8', thickness: 17, sheet_length: 2440,
        sheet_width: 1220, is_default: false, note: 'chống ẩm' }
    ],
    back_thickness: 6.0, door_gap: 4.0, drawer_slide_gap: 13.0, drawer_slide_length: 350.0,
    edge_banding: 'exposed'
  }.freeze

  def test_workshop_materials_and_settings_go_into_user_message
    client = FakeClient.new([JSON.generate(VALID)])
    AIFurniture::Services::DesignService.new(client: client).call(prompt: 'tủ bếp chống ẩm', workshop: WORKSHOP_A)
    content = client.calls.first[:messages].first[:content]
    assert_includes content, 'Xưởng đang dùng: Xưởng A'
    assert_includes content, 'MDF lõi xanh'
    assert_includes content, 'chống ẩm'
    assert_includes content, '(mặc định)'
    assert_match(/khe cánh 4/i, content)
    assert_includes content, 'tủ bếp chống ẩm'
  end

  def test_system_prompt_is_identical_across_workshops_and_has_no_fixed_material
    client = FakeClient.new([JSON.generate(VALID), JSON.generate(VALID)])
    service = AIFurniture::Services::DesignService.new(client: client)
    other = WORKSHOP_A.merge(name: 'Xưởng B', door_gap: 2.0, materials: [WORKSHOP_A[:materials].first])
    service.call(prompt: 'tủ áo', workshop: WORKSHOP_A)
    service.call(prompt: 'tủ áo', workshop: other)
    assert_equal client.calls[0][:system_], client.calls[1][:system_]
    system_text = client.calls[0][:system_].first[:text]
    refute_includes system_text, 'MDF chống ẩm'
    refute_includes system_text, 'thickness 18'
    refute_includes system_text, "#C8A165"
    assert_includes system_text, 'Xưởng không có'
    assert_includes system_text, 'chống ẩm'
  end

  def test_locked_workshop_tells_ai_material_is_fixed
    client = FakeClient.new([JSON.generate(VALID)])
    locked = WORKSHOP_A.merge(locked: true, materials: [WORKSHOP_A[:materials].last.merge(is_default: true)])
    AIFurniture::Services::DesignService.new(client: client).call(prompt: 'đổi gỗ sồi', workshop: locked)
    message = client.calls.first[:messages].first[:content]
    assert_includes message, 'Thiết kế đã lưu thuộc xưởng: Xưởng A'
    assert_includes message, 'cố định'
    assert_includes message, '- MDF lõi xanh (mặc định)'
    refute_includes message, 'Xưởng đang dùng'
    refute_includes message, 'MDF thường'
  end

  def test_without_workshop_user_message_is_unchanged
    client = FakeClient.new([JSON.generate(VALID)])
    AIFurniture::Services::DesignService.new(client: client).call(prompt: 'tủ áo')
    assert_equal 'tủ áo', client.calls.first[:messages].first[:content]
  end
end
