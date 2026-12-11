# frozen_string_literal: true

require_relative 'design_service'
require_relative 'workshop_profile'

module AIFurniture
  module Services
    # Mô tả + kích thước chỗ đặt → tối đa 3 phương án hợp lệ, nằm gọn trong phòng, theo xưởng đang dùng.
    # Gọi Claude một lần; còn < 2 phương án thì gửi lý do để Claude sửa thêm một lần.
    #
    #   DesignOptionsService.new.call(prompt: 'tủ áo', room: { wall_length: 2400.0 }, workshop: workshop)
    #   # => { ok: true, options: [{ title:, reason:, spec:, panels:, bounds: }], note: '', usage: {...} }
    #   # => { ok: false, errors: ['...'], usage: {...} }
    class DesignOptionsService < DesignService
      MAX_OPTIONS = 3
      MIN_OPTIONS = 2
      CEILING_CLEARANCE = 50
      # Rộng nhỏ nhất SpecValidator cho phép (cabinet.width).
      MIN_WALL = 150

      # room: { wall_length:, ceiling_height: nil, max_depth: nil } (mm, Numeric). workshop: khoá Symbol.
      def call(prompt:, room:, workshop:)
        raise Error, 'Mô tả không được rỗng' if prompt.to_s.strip.empty?

        usage = { model: @model, input_tokens: 0, output_tokens: 0 }
        if room[:wall_length].to_f < MIN_WALL
          return { ok: false, errors: ["Tường #{mm(room[:wall_length])} mm quá ngắn: đồ nội thất hẹp nhất rộng #{MIN_WALL} mm"],
                   usage: usage }
        end

        messages = [{ role: 'user', content: options_message(prompt, room, workshop) }]
        best = []
        note = ''
        reasons = []
        MAX_ATTEMPTS.times do |attempt|
          text = ask_claude(messages, usage)
          reply = JSON.parse(text)
          options = Array(reply['options'])
          note = reply['note'].to_s.strip
          kept, reasons = evaluate(options, room, workshop)
          # Giữ lần có nhiều phương án hợp lệ hơn: lần sửa kém hơn không làm mất phương án đã có.
          best = kept if kept.size >= best.size
          break if best.size >= MIN_OPTIONS || attempt == MAX_ATTEMPTS - 1
          # AI đã nói chỗ đặt quá nhỏ: hỏi lại chỉ thêm chờ và tốn phí.
          break if options.empty? && !note.empty?

          messages << { role: 'assistant', content: text }
          messages << { role: 'user', content: retry_message(kept.size, reasons) }
        end

        return { ok: true, options: best.first(MAX_OPTIONS), note: note, usage: usage } unless best.empty?

        errors = [note, *reasons].reject(&:empty?)
        errors = ['AI không đưa ra được phương án nào vừa chỗ đặt'] if errors.empty?
        { ok: false, errors: errors, usage: usage }
      end

      private

      def system_prompt
        OPTIONS_SYSTEM_PROMPT
      end

      def load_schema
        {
          'type' => 'object', 'additionalProperties' => false, 'required' => %w[options note],
          'properties' => {
            'options' => {
              'type' => 'array',
              'items' => {
                'type' => 'object', 'additionalProperties' => false, 'required' => %w[title reason spec],
                'properties' => { 'title' => { 'type' => 'string' }, 'reason' => { 'type' => 'string' },
                                  'spec' => super }
              }
            },
            'note' => { 'type' => 'string' }
          }
        }
      end

      # → [phương án hợp lệ, lý do loại từng phương án]
      def evaluate(raw_options, room, workshop)
        kept = []
        reasons = []
        raw_options.each do |raw|
          title = raw['title'].to_s.strip
          result = AICabinet::Core::FurnitureFactory.build(WorkshopProfile.apply(raw['spec'] || {}, workshop))
          problems = result.ok? ? room_problems(result.bounds, room) : result.errors
          if problems.empty?
            kept << { title: title, reason: raw['reason'].to_s.strip, spec: result.spec,
                      panels: result.panels, bounds: result.bounds }
          else
            reasons << "#{title}: #{problems.join('; ')}"
          end
        end
        [kept, reasons]
      end

      # Kích thước tổng theo bounds các tấm: X = rộng, Y = sâu, Z = cao.
      def room_problems(bounds, room)
        size = (0..2).map { |i| bounds[:max][i] - bounds[:min][i] }
        problems = []
        problems << "rộng #{mm(size[0])} mm > tường #{mm(room[:wall_length])} mm" if size[0] > room[:wall_length].to_f
        if room[:ceiling_height] && size[2] > room[:ceiling_height].to_f - CEILING_CLEARANCE
          problems << "cao #{mm(size[2])} mm > trần #{mm(room[:ceiling_height])} mm trừ #{CEILING_CLEARANCE} mm"
        end
        problems << "sâu #{mm(size[1])} mm > sâu tối đa #{mm(room[:max_depth])} mm" if room[:max_depth] && size[1] > room[:max_depth].to_f
        problems
      end

      def options_message(prompt, room, workshop)
        place = ["tường #{mm(room[:wall_length])} mm"]
        place << "trần #{mm(room[:ceiling_height])} mm" if room[:ceiling_height]
        place << "sâu tối đa #{mm(room[:max_depth])} mm" if room[:max_depth]
        "#{workshop_context(workshop)}\n\nChỗ đặt: #{place.join(' · ')}\n\nYêu cầu: #{prompt}"
      end

      def retry_message(count, reasons)
        "Mới có #{count} phương án hợp lệ, cần ít nhất #{MIN_OPTIONS}. Các phương án bị loại:\n- " \
          "#{reasons.join("\n- ")}\nHãy trả về lại 3 phương án hợp lệ, nằm gọn trong chỗ đặt."
      end
    end
  end
end
