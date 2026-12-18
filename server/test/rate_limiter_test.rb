# frozen_string_literal: true

require 'minitest/autorun'
require_relative '../lib/ai_furniture/services/rate_limiter'

class RateLimiterTest < Minitest::Test
  def test_allows_once_per_interval_and_reports_wait_rounded_up
    now = 100.0
    limiter = AIFurniture::Services::RateLimiter.new(interval: 10, clock: -> { now })
    assert_nil limiter.acquire
    now += 2.5
    assert_equal 8, limiter.acquire
    now += 7.4
    assert_equal 1, limiter.acquire
    now += 0.1
    assert_nil limiter.acquire
    assert_equal 10, limiter.acquire
  end
end
