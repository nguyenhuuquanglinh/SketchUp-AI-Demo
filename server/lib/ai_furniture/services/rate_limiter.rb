# frozen_string_literal: true

module AIFurniture
  module Services
    # Cho phép tối đa một lần mỗi `interval` giây (cả tiến trình, an toàn với nhiều thread Puma).
    #
    #   limiter = RateLimiter.new(interval: 10)
    #   limiter.acquire        # => nil (được chạy, đã ghi nhận) hoặc số giây còn phải đợi (Integer, làm tròn lên)
    #   ticket = limiter.acquire_ticket # => Ticket (được chạy) hoặc số giây còn phải đợi
    #   limiter.release(ticket) # việc hỏng trước khi tốn tài nguyên (vd. chụp lỗi, chưa gọi AI): trả lại lượt
    class RateLimiter
      # Lượt đã cấp. Không cần nhớ lượt trước: lượt mới chỉ được cấp khi lượt trước đã hết hạn, nên trả
      # lại lượt mới nhất tương đương với chưa có lượt nào.
      Ticket = Struct.new(:at)

      def initialize(interval:, clock: -> { Process.clock_gettime(Process::CLOCK_MONOTONIC) })
        @interval = interval
        @clock = clock
        @last = nil
        @mutex = Mutex.new
      end

      def acquire
        result = acquire_ticket
        result.is_a?(Ticket) ? nil : result
      end

      def acquire_ticket
        @mutex.synchronize do
          now = @clock.call
          return (@interval - (now - @last.at)).ceil if @last && now - @last.at < @interval

          @last = Ticket.new(now)
        end
      end

      # Trả lại lượt của ticket: như thể lần acquire đó chưa xảy ra. Bỏ qua nếu ticket không còn là lượt
      # mới nhất (đã có lượt khác cấp sau nó, hoặc đã release) để không xoá lượt của request khác.
      def release(ticket)
        @mutex.synchronize do
          @last = nil if ticket && @last.equal?(ticket)
          nil
        end
      end
    end
  end
end
