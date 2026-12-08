# frozen_string_literal: true

require_relative '../test_helper'

# Lỗi đầu vào / lỗi AI của POST /api/v1/design (phần lưu DB test ở designs_routes_test).
class DesignRouteErrorsTest < Minitest::Test
  include RouteTestHelpers

  class RaisingService
    def call(**)
      raise AIFurniture::Services::DesignService::Error, 'Claude API lỗi 500'
    end
  end

  def test_missing_prompt_is_400
    use_design_service(TestDoubles::FakeDesignService.new({}))
    post_json '/api/v1/design', 'prompt' => '   '
    assert_equal 400, last_response.status
    assert_match(/prompt/, json['errors'].first)
  end

  def test_ai_failure_is_502
    use_design_service(RaisingService.new)
    post_json '/api/v1/design', 'prompt' => 'tủ áo'
    assert_equal 502, last_response.status
    assert_equal ['Claude API lỗi 500'], json['errors']
  end

  def test_ai_returns_invalid_spec_after_retry_is_422
    use_design_service(TestDoubles::FakeDesignService.new(ok: false, spec: nil, errors: ['cabinet.width sai']))
    post_json '/api/v1/design', 'prompt' => 'tủ áo'
    assert_equal 422, last_response.status
    assert_equal ['cabinet.width sai'], json['errors']
  end
end
