# frozen_string_literal: true

require 'json'
require 'anthropic'
require_relative 'prompt'
require_relative '../../extension/ai_cabinet/core/furniture_factory'

module AIFurnitureServer
  # Mô tả bằng lời → FurnitureSpec hợp lệ, dùng Claude structured outputs.
  #
  #   DesignService.new.call(prompt: 'tủ áo 2 cánh 1m2', current_spec: nil)
  #   # => { ok: true, spec: {...}, errors: [], preview: {...} }
  class DesignService
    SCHEMA_PATH = File.expand_path('../../shared/schema/furniture_spec.schema.json', __dir__)
    MAX_ATTEMPTS = 2

    class Error < StandardError; end

    def initialize(client: Anthropic::Client.new, model: ENV.fetch('CLAUDE_MODEL', 'claude-opus-5-5'),
                   effort: ENV.fetch('CLAUDE_EFFORT', 'medium'))
      @client = client
      @model = model
      @effort = effort
      @schema = load_schema
    end

    def call(prompt:, current_spec: nil)
      raise Error, 'Mô tả không được rỗng' if prompt.to_s.strip.empty?

      messages = [{ role: 'user', content: user_message(prompt, current_spec) }]
      errors = []

      MAX_ATTEMPTS.times do
        text = ask_claude(messages)
        spec = JSON.parse(text)
        result = AICabinet::Core::FurnitureFactory.build(spec)
        return success(result) if result.ok?

        # Spec đúng schema nhưng sai ràng buộc kích thước → gửi lỗi để Claude sửa 1 lần.
        errors = result.errors
        messages << { role: 'assistant', content: text }
        messages << { role: 'user', content: "Spec trên chưa hợp lệ:\n- #{errors.join("\n- ")}\nHãy trả về spec đã sửa." }
      end

      { ok: false, spec: nil, errors: errors }
    end

    private

    def load_schema
      schema = JSON.parse(File.read(SCHEMA_PATH))
      # Chỉ gửi phần mô tả cấu trúc; bỏ các khóa meta.
      schema.reject { |k, _| %w[$schema $id title].include?(k) }
    end

    def user_message(prompt, current_spec)
      return prompt.to_s if current_spec.nil?

      "Spec hiện tại:\n#{JSON.generate(current_spec)}\n\nYêu cầu: #{prompt}"
    end

    def ask_claude(messages)
      response = @client.beta.messages.create(
        model: @model.to_sym,
        max_tokens: 16_000,
        betas: ['server-side-fallback-2026-07-01'],
        fallbacks: :default,
        output_config: {
          effort: @effort.to_sym,
          format_: { type: :json_schema, schema: @schema }
        },
        system_: [{ type: 'text', text: SYSTEM_PROMPT, cache_control: { type: 'ephemeral' } }],
        messages: messages
      )

      case response.stop_reason
      when :refusal
        category = response.stop_details&.category
        raise Error, "Claude từ chối yêu cầu#{category ? " (#{category})" : ''}"
      when :max_tokens
        raise Error, 'Phản hồi của Claude bị cắt (max_tokens)'
      end

      text_block = response.content.find { |b| b.type == :text }
      raise Error, 'Claude không trả về nội dung' unless text_block

      text_block.text
    rescue Anthropic::Errors::AuthenticationError
      raise Error, 'Chưa đăng nhập / sai API key (chạy `ant auth login` hoặc đặt ANTHROPIC_API_KEY)'
    rescue Anthropic::Errors::RateLimitError
      raise Error, 'Vượt giới hạn tần suất gọi Claude, thử lại sau ít giây'
    rescue Anthropic::Errors::APIStatusError => e
      raise Error, "Claude API lỗi #{e.status}: #{e.message}"
    rescue Anthropic::Errors::APIConnectionError => e
      raise Error, "Không kết nối được Claude API: #{e.message}"
    end

    def success(result)
      {
        ok: true, spec: result.spec, errors: [],
        preview: { panel_count: result.panels.size, bounds_mm: result.bounds }
      }
    end
  end
end
