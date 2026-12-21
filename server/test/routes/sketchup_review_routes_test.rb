# frozen_string_literal: true

require_relative '../db_test_helper'

# POST /api/v1/sketchup/review: chụp khung nhìn qua cầu nối (capture_view), gửi ảnh + spec + ghi chú cho AI,
# trả spec đề xuất đã kiểm bằng lõi. Cầu nối và Claude đều giả.
class SketchupReviewRoutesTest < Minitest::Test
  include RouteTestHelpers
  include DBTestHelpers

  Services = AIFurniture::Services
  PNG = "\x89PNG\r\n\x1a\nanh-chup".b

  def setup
    @client = TestDoubles::FakeSketchupClient.new('capture_view' => capture_reply(PNG))
    use_sketchup(@client)
    @now = 1000.0
    use_review_limiter(Services::RateLimiter.new(interval: 10, clock: -> { @now }))
    @spec = valid_spec
    @proposed = valid_spec.tap { |s| s['cabinet']['height'] = 2200 }
    @ai = use_ai({ ok: true, explanation: 'Nâng tủ lên 2200 mm cho cân với trần.', spec: @proposed,
                   usage: { model: 'claude-opus-5-5', input_tokens: 1500, output_tokens: 80 } })
  end

  def use_ai(result, configured: true)
    TestDoubles::FakeViewReviewService.new(result, configured: configured).tap { |s| use_view_review_service(s) }
  end

  def capture_reply(data, filename: 'anh-chup-20261218-101010.png')
    { 'format' => 'png', 'filename' => filename, 'bytes' => data.bytesize, 'data_base64' => [data].pack('m0') }
  end

  def review(body = {})
    post_json '/api/v1/sketchup/review', { 'spec' => @spec }.merge(body)
  end

  def capture_calls
    @client.calls.select { |c| c[0] == 'capture_view' }
  end

  def test_captures_view_asks_ai_and_returns_validated_proposal
    review('note' => 'tủ trông thấp quá')
    assert_equal 200, last_response.status, last_response.body
    assert json['ok']
    assert_equal 'Nâng tủ lên 2200 mm cho cân với trần.', json['explanation']
    assert_equal 2200, json['spec']['cabinet']['height']
    assert_equal 2000, json['current']['cabinet']['height']
    assert_equal json['spec']['production'], json['current']['production'], 'cùng dạng để so sánh'
    assert_equal PNG, json['image_base64'].unpack1('m0')
    assert_equal 'claude-opus-5-5', json['usage']['model']
    call = @ai.calls.first
    assert_equal PNG, call[:image_png]
    assert_equal 'tủ trông thấp quá', call[:note]
    assert_equal 2000, call[:current_spec]['cabinet']['height']
    assert_equal 'Xưởng mặc định', call[:workshop][:name]
  end

  def test_sends_only_server_generated_filename_with_small_cap
    review('filename' => '../x', 'width' => 9999)
    command, params, opts = capture_calls.first
    assert_equal 'capture_view', command
    assert_equal ['filename'], params.keys
    assert_match(/\Aanh-chup-\d{8}-\d{6}\z/, params['filename'])
    assert_equal 60, opts[:read_timeout]
    assert_equal 8 * 1024 * 1024, opts[:max_bytes]
  end

  def test_does_not_save_or_build
    before = repo.list.size
    review
    assert_equal 200, last_response.status
    assert_equal ['capture_view'], @client.calls.map(&:first)
    assert_equal before, repo.list.size
  end

  # AS-9.4: spec AI đề xuất sai ràng buộc lõi → 422, không trả spec.
  def test_invalid_ai_spec_is_422_without_spec
    use_ai({ ok: true, explanation: 'Rộng hơn', spec: valid_spec.tap { |s| s['cabinet']['width'] = 9000 }, usage: {} })
    review
    assert_equal 422, last_response.status
    refute json.key?('spec')
    assert_match(/AI đề xuất spec chưa hợp lệ/, json['errors'].first)
    assert(json['errors'].any? { |e| e.include?('cabinet.width') }, json['errors'].inspect)
  end

  def test_invalid_current_spec_is_422_and_never_captures
    @spec = valid_spec.tap { |s| s['cabinet']['width'] = 9000 }
    review
    assert_equal 422, last_response.status
    assert_empty @client.calls
    assert_empty @ai.calls
  end

  def test_missing_spec_is_400
    post_json '/api/v1/sketchup/review', 'note' => 'x'
    assert_equal 400, last_response.status
    assert_empty @client.calls
  end

  def test_note_must_be_short_string
    [5, ['a'], 'a' * 501].each do |note|
      review('note' => note)
      assert_equal 400, last_response.status, note.inspect[0, 20]
    end
    assert_empty @client.calls
    review('note' => 'a' * 500)
    assert_equal 200, last_response.status
  end

  # AS-9.7: chưa cấu hình Claude → 503 hướng dẫn ANTHROPIC_API_KEY, không chụp.
  def test_ai_not_configured_is_503_and_never_captures
    use_ai({}, configured: false)
    review
    assert_equal 503, last_response.status
    assert_match(/ANTHROPIC_API_KEY/, json['errors'].first)
    assert_match(/make restart/, json['errors'].first)
    assert_empty @client.calls
  end

  # AS-9.8: một lần mỗi 10 giây.
  def test_second_request_within_10_seconds_is_429
    review
    assert_equal 200, last_response.status
    @now += 4
    review
    assert_equal 429, last_response.status
    assert_match(/đợi 6 giây/, json['errors'].first)
    assert_equal 1, capture_calls.size
    assert_equal 1, @ai.calls.size
    @now += 6
    review
    assert_equal 200, last_response.status
  end

  def test_rejected_requests_do_not_consume_rate_limit
    review('note' => 5)
    assert_equal 400, last_response.status
    review
    assert_equal 200, last_response.status
  end

  # Chụp hỏng trước khi gọi AI (cầu nối tắt, model trống, ảnh quá lớn / lỗi): trả lại lượt, thử lại ngay được.
  def test_failed_capture_returns_the_slot_so_immediate_retry_is_not_429
    failures = {
      409 => Services::SketchupClient::CommandError.new('empty_model', 'Model chưa có món nội thất nào'),
      503 => Services::SketchupClient::Unavailable.new('x'),
      413 => Services::SketchupClient::CommandError.new('too_large', 'Ảnh chụp lớn hơn 5 MiB')
    }
    failures.each do |status, error|
      @client.error = error
      review
      assert_equal status, last_response.status
      @client.error = nil
      @now += 1
      review
      assert_equal 200, last_response.status, "sau lỗi #{status}: #{last_response.body}"
      @now += 10
    end
    assert_equal 3, @ai.calls.size
  end

  def test_bad_image_returns_the_slot
    use_sketchup(TestDoubles::FakeSketchupClient.new('capture_view' => capture_reply('GIF89a'.b)))
    review
    assert_equal 502, last_response.status
    use_sketchup(@client)
    review
    assert_equal 200, last_response.status, last_response.body
  end

  # Đã gọi AI (thành công, lỗi AI, hay spec AI sai) thì lượt đã dùng: thử lại trong 10 giây vẫn 429.
  def test_after_ai_call_retry_within_10_seconds_is_still_429
    [
      -> {},
      -> { use_ai(Services::DesignService::Error.new('Claude lỗi')) },
      -> { use_ai({ ok: true, explanation: 'x', spec: valid_spec.tap { |s| s['cabinet']['height'] = 1 } }) }
    ].each do |setup_ai|
      setup_ai.call
      review
      refute_equal 429, last_response.status
      @now += 9
      review
      assert_equal 429, last_response.status, last_response.body
      @now += 1
    end
  end

  def test_empty_model_is_409
    @client.error = Services::SketchupClient::CommandError.new('empty_model', 'Model chưa có món nội thất nào')
    review
    assert_equal 409, last_response.status
    assert_empty @ai.calls
  end

  def test_bridge_offline_is_503
    @client.error = Services::SketchupClient::Unavailable.new('x')
    review
    assert_equal 503, last_response.status
    assert_match(/SketchUp chưa mở/, json['errors'].first)
  end

  def test_too_large_is_413
    @client.error = Services::SketchupClient::CommandError.new('too_large', 'Ảnh chụp lớn hơn 5 MiB')
    review
    assert_equal 413, last_response.status
  end

  def test_non_png_or_bad_capture_is_502_and_ai_not_called
    [capture_reply('GIF89a'.b), capture_reply(PNG, filename: '../x.png'), capture_reply(PNG).merge('bytes' => 1), 'x'].each do |reply|
      use_review_limiter(Services::RateLimiter.new(interval: 10, clock: -> { @now += 100 }))
      use_sketchup(TestDoubles::FakeSketchupClient.new('capture_view' => reply))
      review
      assert_equal 502, last_response.status, reply.inspect[0, 40]
    end
    assert_empty @ai.calls
  end

  def test_ai_error_is_502_with_message
    use_ai(Services::DesignService::Error.new('Vượt giới hạn tần suất gọi Claude, thử lại sau ít giây'))
    review
    assert_equal 502, last_response.status
    assert_equal ['Vượt giới hạn tần suất gọi Claude, thử lại sau ít giây'], json['errors']
  end

  # Thiết kế đã lưu: AI thấy vật liệu đã khoá; spec đề xuất giữ vật liệu đã lưu.
  def test_saved_design_keeps_locked_material
    design = repo.create(name: 'Tủ áo', spec: valid_spec, revision: { source: 'manual' })
    saved_material = design[:spec]['material']
    @proposed['material'] = saved_material.merge('name' => 'Gỗ sồi', 'thickness' => 25)
    review('design_id' => design[:id])
    assert_equal 200, last_response.status, last_response.body
    assert_equal saved_material['name'], json['spec']['material']['name']
    assert_equal saved_material['thickness'], json['spec']['material']['thickness']
    assert @ai.calls.first[:workshop][:locked]
  end

  def test_missing_design_is_404_and_never_captures
    review('design_id' => 999_999)
    assert_equal 404, last_response.status
    assert_empty @client.calls
  end
end
