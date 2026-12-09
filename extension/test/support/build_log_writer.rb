# frozen_string_literal: true

require 'json'
require 'fileutils'
require 'time'
require_relative 'fake_sketchup'
require_relative 'build_verifier'

module AICabinet
  module Testing
    # Ghi mỗi lần build_furniture ra hai file: .json (cho máy đọc) và .txt (cho người đọc).
    class BuildLogWriter
      FALLBACK_SLUG = 'khong-ten'

      def initialize(dir)
        @dir = dir
      end

      # Bỏ dấu tiếng Việt, chữ thường, ký tự lạ thành '-'.
      def self.slug(text)
        plain = text.to_s.tr('đĐ', 'dD').unicode_normalize(:nfd).gsub(/\p{Mn}/, '')
        slug = plain.downcase.gsub(/[^a-z0-9]+/, '-').gsub(/\A-+|-+\z/, '')
        slug.empty? ? FALLBACK_SLUG : slug
      end

      # Trả về [đường dẫn .json, đường dẫn .txt].
      def write(request, response, entries)
        request = self.class.strip_token(request)
        now = Time.now
        params = request['params'].is_a?(Hash) ? request['params'] : {}
        spec = params['spec']
        base = unique_base(now, self.class.slug(spec_name(spec)))

        FileUtils.mkdir_p(@dir)
        json_path = "#{base}.json"
        txt_path = "#{base}.txt"
        document = {
          'version' => 1,
          'logged_at' => now.iso8601,
          'command' => request['command'],
          'params' => params,
          'response' => response,
          'calls' => entries
        }
        File.write(json_path, JSON.pretty_generate(document) + "\n")
        File.write(txt_path, render_text(now, spec, response, entries))
        [json_path, txt_path]
      end

      # Bỏ mọi khoá 'token' ở mọi độ sâu.
      def self.strip_token(node)
        case node
        when Hash
          node.each_with_object({}) { |(k, v), h| h[k] = strip_token(v) unless k == 'token' }
        when Array
          node.map { |v| strip_token(v) }
        else
          node
        end
      end

      private

      def spec_name(spec)
        return '' unless spec.is_a?(Hash)

        name = spec['name'].to_s.strip
        name.empty? ? spec['type'].to_s : name
      end

      def unique_base(now, slug)
        stem = File.join(@dir, "#{now.strftime('%Y%m%d-%H%M%S')}-#{slug}")
        base = stem
        n = 1
        while File.exist?("#{base}.json") || File.exist?("#{base}.txt")
          n += 1
          base = "#{stem}-#{n}"
        end
        base
      end

      def render_text(now, spec, response, entries)
        ok = response.is_a?(Hash) && response['ok'] == true
        lines = []
        lines << "Món: #{spec_name(spec)}"
        lines << "Thời gian: #{now.strftime('%Y-%m-%d %H:%M:%S')}"
        lines << "Kết quả: #{ok ? 'ok' : 'lỗi'}"
        lines << "Lỗi: #{response['error'].inspect}" if response.is_a?(Hash) && response['error']
        lines << ''
        lines << 'Các tấm (mm): tên | vai trò | x,y,z | dài×rộng×dày | vật liệu'
        panels = panels_for(entries, spec)
        lines << '(không có tấm nào)' if panels.empty?
        panels.each { |p| lines << panel_line(p) }
        lines << ''
        lines << 'Lời gọi SketchUp API theo thứ tự:'
        lines << '(không có lời gọi nào)' if entries.empty?
        entries.each_with_index { |e, i| lines << "#{i + 1}. #{JSON.generate(e)}" }
        lines.join("\n") + "\n"
      end

      def panels_for(entries, spec)
        return [] if entries.empty? || !spec.is_a?(Hash)

        BuildVerifier.verify(entries, spec).panels || []
      rescue StandardError
        []
      end

      def panel_line(panel)
        pos = %w[x y z].map { |k| num(panel[k]) }.join(',')
        size = %w[size_x size_y size_z].map { |k| num(panel[k]) }.join('×')
        [panel['name'], panel['role'], pos, size, panel['material']].join(' | ')
      end

      def num(value)
        value.to_f.round(1).to_s.sub(/\.0\z/, '')
      end
    end

    # Bọc CommandRouter: ghi nhật ký mỗi lần build_furniture, các lệnh khác đi thẳng.
    class LoggingRouter
      def initialize(router, model:, writer:, on_write: nil)
        @router = router
        @model = model
        @writer = writer
        @on_write = on_write
      end

      def handle(line)
        request = parse(line)
        mark = @model.call_log.mark
        response_line = @router.handle(line)
        log_build(request, response_line, mark) if loggable?(request, response_line)
        response_line
      end

      private

      # Chỉ ghi lần dựng thật; token sai (unauthorized) chưa chạm tới SketchUp nên không ghi.
      def loggable?(request, response_line)
        return false unless request && request['command'] == 'build_furniture'

        error = parse_response(response_line)['error']
        !(error.is_a?(Hash) && error['code'] == 'unauthorized')
      end

      def parse(line)
        data = JSON.parse(line)
        data.is_a?(Hash) ? data : nil
      rescue JSON::ParserError
        nil
      end

      def log_build(request, response_line, mark)
        paths = @writer.write(BuildLogWriter.strip_token(request), parse_response(response_line),
                              @model.call_log.since(mark))
        @on_write&.call(paths)
      rescue StandardError => e
        # Ghi nhật ký hỏng không được làm hỏng phản hồi của lệnh dựng.
        warn "Không ghi được nhật ký dựng: #{e.class}"
      end

      def parse_response(line)
        JSON.parse(line)
      rescue JSON::ParserError
        { 'raw' => line }
      end
    end
  end
end
