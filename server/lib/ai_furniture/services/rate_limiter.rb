# frozen_string_literal: true

module AIFurniture
  module Services
    # Cho phép tối đa một lần mỗi `interval` giây (cả tiến trình, an toàn với nhiều thread Puma).
    #
    #   limiter = RateLimiter.new(interval: 10)
    #   limiter.acquire # => nil (được chạy, đã ghi nhận) hoặc số giây còn phải đợi (Integer, làm tròn lên)
    class RateLimiter
      def initialize(interval:, clock: -> { Process.clock_gettime(Process::CLOCK_MONOTONIC) })
        @interval = interval
        @clock = clock
        @last = nil
        @mutex = Mutex.new
      end

      def acquire
        @mutex.synchronize do
          now = @clock.call
          return (@interval - (now - @last)).ceil if @last && now - @last < @interval

          @last = now
          nil
        end
      end
    end
  end
end
