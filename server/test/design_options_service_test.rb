# frozen_string_literal: true

# Chạy: cd server && bundle exec ruby -Itest test/design_options_service_test.rb
# Không gọi Claude thật: client giả trả về JSON cố định.

require 'minitest/autorun'
require 'json'
require_relative '../lib/ai_furniture/services/design_options_service'

class DesignOptionsServiceTest < Minitest::Test
  Block = Struct.new(:type, :text)
  Usage = Struct.new(:input_tokens, :output_tokens)
  Response = Struct.new(:stop_reason, :content, :stop_details, :usage)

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

  WORKSHOP = {
    id: 1, name: 'Xưởng mặc định',
    materials: [{ name: 'MDF thường', color: '#F2F0EB', thickness: 17, sheet_length: 2440,
                  sheet_width: 1220, is_default: true, note: '' }],
    back_thickness: 6.0, door_gap: 3.0, drawer_slide_gap: 13.0, drawer_slide_length: 350.0,
    edge_banding: 'exposed'
  }.freeze

  ROOM = { wall_length: 2400.0, ceiling_height: 2700.0, max_depth: 600.0 }.freeze

  def option(title, width: 1200, height: 2000, depth: 580, doors: 2)
    {
      'title' => title, 'reason' => "Lý do #{title}",
      'spec' => {
        'type' => 'wardrobe', 'name' => title,
        'material' => { 'name' => 'MDF thường', 'color' => '#F2F0EB', 'thickness' => 17,
                        'back_thickness' => 6, 'door_thickness' => 17 },
        'cabinet' => { 'width' => width, 'height' => height, 'depth' => depth, 'plinth_height' => 80,
                       'countertop' => false,
                       'sections' => [{ 'width_ratio' => 1, 'shelves' => 3, 'doors' => doors,
                                        'drawers' => 0, 'drawer_height' => 180 }] },
        'bed' => nil
      }
    }
  end

  def reply(options, note = '')
    JSON.generate('options' => options, 'note' => note)
  end

  def service(client)
    AIFurniture::Services::DesignOptionsService.new(client: client)
  end

  def call(client, room: ROOM, prompt: 'tủ áo')
    service(client).call(prompt: prompt, room: room, workshop: WORKSHOP)
  end

  def test_returns_valid_options_with_workshop_applied
    client = FakeClient.new([reply([option('A', width: 1200), option('B', width: 1600), option('C', width: 2000)])])
    result = call(client)
    assert result[:ok]
    assert_equal %w[A B C], result[:options].map { |o| o[:title] }
    first = result[:options].first
    assert_equal 'Lý do A', first[:reason]
    assert_equal 'MDF thường', first[:spec]['material']['name']
    assert_equal 3.0, first[:spec]['production']['door_gap']
    refute_empty first[:panels]
    assert_in_delta 1200, first[:bounds][:max][0] - first[:bounds][:min][0]
    assert_equal 1, client.calls.size
  end

  def test_drops_options_larger_than_room
    room = { wall_length: 1500.0, ceiling_height: 2400.0, max_depth: 600.0 }
    options = [option('Rộng', width: 1600), option('Cao', height: 2400), option('Sâu', depth: 700),
               option('Vừa 1', width: 1200), option('Vừa 2', width: 1400)]
    client = FakeClient.new([reply(options)])
    result = call(client, room: room)
    assert result[:ok]
    assert_equal ['Vừa 1', 'Vừa 2'], result[:options].map { |o| o[:title] }
    assert_equal 1, client.calls.size
  end

  def test_retries_once_with_reasons_when_fewer_than_two
    first = reply([option('To', width: 2500), option('Vừa', width: 1200)])
    second = reply([option('A'), option('B', width: 1600), option('C', width: 2000)])
    client = FakeClient.new([first, second])
    result = call(client)
    assert result[:ok]
    assert_equal %w[A B C], result[:options].map { |o| o[:title] }
    assert_equal 2, client.calls.size
    assert_includes client.calls.last[:messages].last[:content], 'To: rộng 2500 mm > tường 2400 mm'
  end

  def test_invalid_spec_is_dropped_with_reason
    bad = option('Hỏng', width: 9000)
    client = FakeClient.new([reply([bad, option('A')]), reply([option('A'), option('B')])])
    call(client)
    assert_match(/Hỏng: .*cabinet\.width/, client.calls.last[:messages].last[:content])
  end

  def test_returns_partial_with_note_after_retry
    client = FakeClient.new([reply([option('A')]), reply([option('A')], 'Tường ngắn nên chỉ có một bố cục hợp lý')])
    result = call(client)
    assert result[:ok]
    assert_equal ['A'], result[:options].map { |o| o[:title] }
    assert_includes result[:note], 'Tường ngắn nên chỉ có một bố cục hợp lý'
  end

  def test_keeps_first_attempt_options_when_retry_is_worse
    client = FakeClient.new([reply([option('A')]), reply([], 'Không nghĩ ra thêm phương án')])
    result = call(client)
    assert result[:ok]
    assert_equal ['A'], result[:options].map { |o| o[:title] }
    assert_equal 2, client.calls.size
  end

  # AI đã nói rõ chỗ đặt quá nhỏ: không gọi lại (đỡ chờ gấp đôi, đỡ tốn).
  def test_no_retry_when_ai_says_room_is_too_small
    client = FakeClient.new([reply([], 'Tường 300 mm quá hẹp cho tủ áo')])
    result = call(client, room: { wall_length: 300.0 })
    refute result[:ok]
    assert_equal ['Tường 300 mm quá hẹp cho tủ áo'], result[:errors]
    assert_equal 1, client.calls.size
  end

  def test_room_too_small_returns_reason
    note = 'Tường 300 mm không đủ cho tủ áo'
    client = FakeClient.new([reply([], note), reply([], note)])
    result = call(client, room: { wall_length: 300.0 })
    refute result[:ok]
    assert_includes result[:errors], note
  end

  def test_wall_below_minimum_fails_without_calling_ai
    client = FakeClient.new([])
    result = call(client, room: { wall_length: 100.0 })
    refute result[:ok]
    assert_match(/150/, result[:errors].join)
    assert_empty client.calls
  end

  def test_keeps_at_most_three_options
    options = (1..5).map { |i| option("P#{i}", width: 1000 + (i * 100)) }
    result = call(FakeClient.new([reply(options)]))
    assert_equal %w[P1 P2 P3], result[:options].map { |o| o[:title] }
  end

  def test_missing_ceiling_and_depth_do_not_filter
    client = FakeClient.new([reply([option('A', height: 2900, depth: 900), option('B', depth: 900)])])
    result = call(client, room: { wall_length: 2400.0 })
    assert_equal %w[A B], result[:options].map { |o| o[:title] }
  end

  def test_user_message_has_room_and_workshop_and_system_prompt_is_constant
    a = FakeClient.new([reply([option('A'), option('B')])])
    b = FakeClient.new([reply([option('A'), option('B')])])
    call(a)
    call(b, room: { wall_length: 1777.0 })
    message = a.calls.first[:messages].first[:content]
    ['tường 2400 mm', 'trần 2700 mm', 'sâu tối đa 600 mm', 'Xưởng đang dùng: Xưởng mặc định', 'tủ áo'].each do |text|
      assert_includes message, text
    end
    assert_equal a.calls.first[:system_], b.calls.first[:system_]
    refute_includes b.calls.first[:system_].first[:text], '1777'
  end

  def test_schema_wraps_options_and_avoids_unsupported_array_keywords
    client = FakeClient.new([reply([option('A'), option('B')])])
    call(client)
    schema = client.calls.first[:output_config][:format_][:schema]
    assert_equal %w[note options], schema['required'].sort
    assert_equal 'wardrobe', schema.dig('properties', 'options', 'items', 'properties', 'spec', 'properties',
                                        'type', 'enum')&.first
    json = JSON.generate(schema)
    refute_includes json, 'maxItems'
    refute_match(/"minItems":\s*([2-9]|\d\d)/, json)
  end
end
