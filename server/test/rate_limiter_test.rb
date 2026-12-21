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

  def test_release_returns_the_slot_taken_by_that_acquire
    now = 100.0
    limiter = AIFurniture::Services::RateLimiter.new(interval: 10, clock: -> { now })
    assert_nil limiter.acquire
    now += 20
    ticket = limiter.acquire_ticket
    assert_kind_of AIFurniture::Services::RateLimiter::Ticket, ticket
    now += 1
    limiter.release(ticket)
    assert_nil limiter.acquire # lượt trước (cách 21 giây) đã hết hạn nên được chạy ngay
    assert_equal 10, limiter.acquire
  end

  # Lượt đã bị lượt khác thay (chụp chậm hơn interval) thì release không xoá lượt mới.
  def test_stale_release_does_not_free_a_newer_slot
    now = 100.0
    limiter = AIFurniture::Services::RateLimiter.new(interval: 10, clock: -> { now })
    old = limiter.acquire_ticket
    now += 15
    assert_nil limiter.acquire
    limiter.release(old)
    limiter.release(old)
    assert_equal 10, limiter.acquire
  end

  def test_wait_is_reported_by_acquire_ticket_as_integer
    now = 100.0
    limiter = AIFurniture::Services::RateLimiter.new(interval: 10, clock: -> { now })
    limiter.acquire_ticket
    now += 3
    assert_equal 7, limiter.acquire_ticket
  end

  def test_concurrent_acquire_and_release_are_thread_safe
    limiter = AIFurniture::Services::RateLimiter.new(interval: 1000)
    granted = Queue.new
    threads = Array.new(20) do
      Thread.new do
        200.times do
          ticket = limiter.acquire_ticket
          next if ticket.is_a?(Integer)

          granted << 1
          limiter.release(ticket)
        end
      end
    end
    threads.each(&:join)
    refute granted.empty?
    assert_nil limiter.acquire
  end
end
