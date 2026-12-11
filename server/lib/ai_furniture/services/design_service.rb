# frozen_string_literal: true

require 'json'
require 'anthropic'
require_relative 'prompt'
require_relative '../core'

module AIFurniture
  module Services
    # Mô tả bằng lời → FurnitureSpec hợp lệ, dùng Claude structured outputs.
    #
    #   DesignService.new.call(prompt: 'tủ áo 2 cánh 1m2', current_spec: nil)
    #   # => { ok: true, spec: {...}, errors: [], usage: { model:, input_tokens:, output_tokens: } }
    class DesignService
      SCHEMA_PATH = File.expand_path('../../../../shared/schema/furniture_spec.schema.json', __dir__)
      MAX_ATTEMPTS = 2

      class Error < StandardError; end

      def initialize(client: nil, model: ENV.fetch('CLAUDE_MODEL', 'claude-opus-5-5'),
                     effort: ENV.fetch('CLAUDE_EFFORT', 'medium'))
        @client = client
        @model = model
        @effort = effort
        @schema = load_schema
      end

      # workshop: xưởng như WorkshopRepository trả về (khoá Symbol). Thông số xưởng đi vào user
      # message, không vào system prompt, để system prompt giữ nguyên giữa các xưởng (prompt caching).
      def call(prompt:, current_spec: nil, workshop: nil)
        raise Error, 'Mô tả không được rỗng' if prompt.to_s.strip.empty?

        messages = [{ role: 'user', content: user_message(prompt, current_spec, workshop) }]
        usage = { model: @model, input_tokens: 0, output_tokens: 0 }
        errors = []

        MAX_ATTEMPTS.times do
          text = ask_claude(messages, usage)
          result = AICabinet::Core::FurnitureFactory.build(JSON.parse(text))
          return { ok: true, spec: result.spec, errors: [], usage: usage } if result.ok?

          # Spec đúng schema nhưng sai ràng buộc kích thước → gửi lỗi để Claude sửa 1 lần.
          errors = result.errors
          messages << { role: 'assistant', content: text }
          messages << { role: 'user', content: "Spec trên chưa hợp lệ:\n- #{errors.join("\n- ")}\nHãy trả về spec đã sửa." }
        end

        { ok: false, spec: nil, errors: errors, usage: usage }
      end

      private

      # Tạo client lúc cần, để app khởi động được cả khi chưa cấu hình API key.
      def client
        @client ||= Anthropic::Client.new
      end

      # Hằng số (prompt caching): lớp con thay bằng prompt hằng số của nó.
      def system_prompt
        SYSTEM_PROMPT
      end

      def load_schema
        schema = JSON.parse(File.read(SCHEMA_PATH))
        schema.reject { |k, _| %w[$schema $id title].include?(k) }
      end

      def user_message(prompt, current_spec, workshop)
        request = current_spec.nil? ? prompt.to_s : "Spec hiện tại:\n#{JSON.generate(current_spec)}\n\nYêu cầu: #{prompt}"
        return request if workshop.nil?

        "#{workshop_context(workshop)}\n\n#{request}"
      end

      def workshop_context(workshop)
        materials = Array(workshop[:materials]).map do |m|
          note = m[:note].to_s.strip.empty? ? '' : " · công dụng: #{m[:note]}"
          default = m[:is_default] ? ' (mặc định)' : ''
          "- #{m[:name]}#{default}: màu #{m[:color]} · dày #{mm(m[:thickness])} mm · " \
            "khổ #{mm(m[:sheet_length])} × #{mm(m[:sheet_width])} mm#{note}"
        end
        header =
          if workshop[:locked]
            "Thiết kế đã lưu thuộc xưởng: #{workshop[:name]}. Vật liệu và thông số dưới đây cố định, không đổi được:"
          else
            "Xưởng đang dùng: #{workshop[:name]}"
          end
        <<~TEXT.chomp
          #{header}
          Vật liệu của xưởng:
          #{materials.join("\n")}
          Thông số xưởng: dày hậu #{mm(workshop[:back_thickness])} mm · khe cánh #{mm(workshop[:door_gap])} mm · \
          khe ray hộc kéo #{mm(workshop[:drawer_slide_gap])} mm · ray dài #{mm(workshop[:drawer_slide_length])} mm
        TEXT
      end

      # 17.0 → "17", 2.5 → "2.5"
      def mm(value)
        number = value.to_f
        number == number.round ? number.round.to_s : number.to_s
      end

      def ask_claude(messages, usage)
        response = client.beta.messages.create(
          model: @model.to_sym,
          max_tokens: 16_000,
          betas: ['server-side-fallback-2026-07-01'],
          fallbacks: :default,
          output_config: { effort: @effort.to_sym, format_: { type: :json_schema, schema: @schema } },
          system_: [{ type: 'text', text: system_prompt, cache_control: { type: 'ephemeral' } }],
          messages: messages
        )
        add_usage(usage, response)
        extract_text(response)
      rescue Anthropic::Errors::AuthenticationError
        raise Error, 'Chưa cấu hình Claude: điền ANTHROPIC_API_KEY trong .env rồi `make restart`'
      rescue Anthropic::Errors::RateLimitError
        raise Error, 'Vượt giới hạn tần suất gọi Claude, thử lại sau ít giây'
      rescue Anthropic::Errors::APIStatusError => e
        raise Error, "Claude API lỗi #{e.status}: #{e.message}"
      rescue Anthropic::Errors::APIConnectionError => e
        raise Error, "Không kết nối được Claude API: #{e.message}"
      end

      def add_usage(usage, response)
        return unless response.respond_to?(:usage) && response.usage

        usage[:input_tokens] += response.usage.input_tokens.to_i
        usage[:output_tokens] += response.usage.output_tokens.to_i
      end

      def extract_text(response)
        case response.stop_reason
        when :refusal
          category = response.stop_details&.category
          raise Error, "Claude từ chối yêu cầu#{category ? " (#{category})" : ''}"
        when :max_tokens
          raise Error, 'Phản hồi của Claude bị cắt (max_tokens)'
        end

        block = response.content.find { |b| b.type == :text }
        raise Error, 'Claude không trả về nội dung' unless block

        block.text
      end
    end
  end
end
