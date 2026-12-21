# frozen_string_literal: true

require 'json'
require 'fileutils'
require_relative '../version'
require_relative '../sketchup/furniture_builder'

module AICabinet
  module Bridge
    # Lỗi có mã, router chuyển thành phản hồi lỗi của giao thức.
    class CommandError < StandardError
      attr_reader :code, :details

      def initialize(code, message, details = nil)
        super(message)
        @code = code
        @details = details
      end
    end

    # Các lệnh cầu nối. Mỗi lệnh: NAME + call(params, model) → Hash kết quả.
    # Thêm lệnh mới: viết class tương tự rồi thêm vào Commands::ALL.
    module Commands
      DICT = 'ai_cabinet'

      module Helpers
        module_function

        # Mac: SketchUp mở nhưng không có cửa sổ model nào → Sketchup.active_model là nil.
        def require_model!(model)
          raise CommandError.new('no_model', 'Chưa mở model nào trong SketchUp: mở hoặc tạo một file trước') unless model

          model
        end

        # Nội thất trong ngữ cảnh đang sửa (active_entities): dùng cho liệt kê / xoá.
        def furniture_groups(model)
          furniture_in(model.active_entities)
        end

        # Nội thất thấy được khi xuất / chụp (hai lệnh lấy cả model): ở cấp ngoài cùng, và ở mọi cấp
        # group đang mở sửa (active_path) — vì món dựng lúc đang mở một group nằm trong group đó.
        # Chỉ active_entities thì báo nhầm "model trống" khi đang sửa trong group; chỉ entities thì
        # bỏ sót món vừa dựng bên trong group đang mở.
        def top_level_furniture_groups(model)
          levels = [model.entities]
          path = model.respond_to?(:active_path) ? model.active_path : nil
          (path || []).each { |g| levels << g.entities if g.respond_to?(:entities) }
          levels.flat_map { |ents| furniture_in(ents) }.uniq
        end

        def furniture_in(entities)
          entities.to_a.select do |e|
            e.respond_to?(:get_attribute) && e.respond_to?(:persistent_id) &&
              e.get_attribute(DICT, 'spec_json')
          end
        end

        def describe(group)
          spec = JSON.parse(group.get_attribute(DICT, 'spec_json'))
          bb = group.bounds
          size = [bb.width, bb.depth, bb.height].map { |v| v.to_mm.round(1) }
          {
            'persistent_id' => group.persistent_id,
            'name' => group.name,
            'type' => spec['type'],
            'size_mm' => size
          }
        end
      end

      class Ping
        NAME = 'ping'

        def call(_params, _model)
          { 'version' => AICabinet::VERSION, 'sketchup_version' => Sketchup.version }
        end
      end

      class ModelInfo
        NAME = 'model_info'

        def call(_params, model)
          Helpers.require_model!(model)

          {
            'title' => model.title,
            'path' => model.path,
            'furniture_count' => Helpers.furniture_groups(model).size
          }
        end
      end

      class BuildFurniture
        NAME = 'build_furniture'

        def call(params, model)
          Helpers.require_model!(model)
          spec = params['spec']
          raise CommandError.new('invalid_params', 'Thiếu "spec" (object)') unless spec.is_a?(Hash)

          origin = params['origin_mm']
          origin = nil unless origin.is_a?(Array) && origin.size == 3 && origin.all? { |v| v.is_a?(Numeric) }

          result = SketchupBridge::FurnitureBuilder.new(model).build(spec, origin)
          unless result[:ok]
            if result[:error_kind] == :invalid_spec
              raise CommandError.new('invalid_spec', 'Spec không hợp lệ', result[:errors])
            end

            raise CommandError.new('internal_error', result[:errors].join('; '))
          end

          stringify(result)
        end

        private

        def stringify(obj)
          case obj
          when Hash then obj.each_with_object({}) { |(k, v), h| h[k.to_s] = stringify(v) }
          when Array then obj.map { |v| stringify(v) }
          else obj
          end
        end
      end

      class ListFurniture
        NAME = 'list_furniture'

        def call(_params, model)
          Helpers.require_model!(model)
          { 'items' => Helpers.furniture_groups(model).map { |g| Helpers.describe(g) } }
        end
      end

      class DeleteFurniture
        NAME = 'delete_furniture'

        def call(params, model)
          Helpers.require_model!(model)
          id = params['persistent_id']
          raise CommandError.new('invalid_params', 'Thiếu "persistent_id"') unless id.is_a?(Integer)

          group = Helpers.furniture_groups(model).find { |g| g.persistent_id == id }
          raise CommandError.new('not_found', "Không có món nội thất ##{id}") unless group

          model.start_operation('AI: Xóa nội thất', true)
          begin
            group.erase!
            model.commit_operation
          rescue StandardError
            model.abort_operation
            raise
          end
          { 'deleted' => true }
        end
      end

      # Xuất toàn bộ model đang mở ra file trong thư mục xuất CỐ ĐỊNH, trả nội dung base64.
      # Web không bao giờ gửi đường dẫn: server sinh gốc tên an toàn, ở đây kiểm lại
      # (regex + đường dẫn cuối phải nằm đúng trong thư mục xuất), đuôi file gắn theo format.
      class ExportModel
        NAME = 'export_model'
        EXTENSIONS = { 'skp' => '.skp', 'dae' => '.dae', 'png' => '.png' }.freeze
        # Tuỳ chọn COLLADA cố định (Model#export): cả model, không hình ẩn, không ghi tác giả,
        # không kèm texture (nội thất chỉ tô màu; texture_maps: true sinh thư mục ảnh cạnh .dae
        # mà tải về qua web chỉ có một file → thiếu ảnh). Cần texture thì xuất .skp.
        DAE_OPTIONS = {
          triangulated_faces: true,
          doublesided_faces: true,
          edges: false,
          author_attribution: false,
          texture_maps: false,
          selectionset_only: false,
          preserve_instancing: true,
          hidden_geometry: false
        }.freeze
        IMAGE_WIDTH = 1920
        IMAGE_HEIGHT = 1080
        FILENAME = /\A[a-z0-9]+(?:-[a-z0-9]+)*\z/.freeze
        MAX_FILENAME = 80
        MAX_BYTES = 20 * 1024 * 1024
        MAX_SUFFIX = 99
        DEFAULT_DIR = File.join(Dir.home, 'Documents', 'AI-Furniture', 'exports').freeze

        class << self
          # Test và cầu nối giả lập gán thư mục khác; trong SketchUp luôn là DEFAULT_DIR.
          attr_writer :export_dir

          def export_dir
            @export_dir || DEFAULT_DIR
          end
        end

        def call(params, model)
          Helpers.require_model!(model)
          format = params['format']
          unless EXTENSIONS.key?(format)
            raise CommandError.new('invalid_params', "format phải là một trong: #{EXTENSIONS.keys.join(', ')}")
          end

          stem = valid_stem!(params['filename'])
          require_furniture!(model)
          path = target_path(stem, EXTENSIONS[format])
          check_written!(write(format, model, path), path)
          read_result(format, path)
        end

        private

        def valid_stem!(stem)
          unless stem.is_a?(String) && stem.size <= MAX_FILENAME && FILENAME.match?(stem)
            raise CommandError.new('invalid_params', 'filename không hợp lệ (chỉ a-z, 0-9, dấu gạch, tối đa 80 ký tự)')
          end

          stem
        end

        def require_furniture!(model)
          return unless Helpers.top_level_furniture_groups(model).empty?

          raise CommandError.new('empty_model', 'Model chưa có món nội thất nào: bấm "Dựng trong SketchUp" trước')
        end

        def check_written!(ok, path)
          return if ok && File.file?(path) && File.size(path).positive?

          raise CommandError.new('export_failed', "SketchUp không xuất được file #{File.basename(path)}")
        end

        def target_path(stem, ext)
          dir = File.expand_path(self.class.export_dir)
          FileUtils.mkdir_p(dir)
          if File.symlink?(dir)
            raise CommandError.new('export_failed', 'Thư mục xuất là symlink: không ghi file để tránh ghi ra ngoài')
          end
          (1..MAX_SUFFIX).each do |n|
            name = n == 1 ? "#{stem}#{ext}" : "#{stem}-#{n}#{ext}"
            path = File.expand_path(name, dir)
            # Phòng thủ thêm: regex đã chặn "/" và "..", vẫn kiểm đường dẫn cuối nằm đúng trong thư mục.
            raise CommandError.new('invalid_params', 'filename không hợp lệ') unless File.dirname(path) == dir
            # symlink? bắt cả symlink hỏng (File.exist? trả false) để không ghi xuyên qua nó.
            return path unless File.exist?(path) || File.symlink?(path)
          end
          raise CommandError.new('export_failed', 'Thư mục xuất đã có quá nhiều file trùng tên')
        end

        def write(format, model, path)
          case format
          when 'skp' then model.save_copy(path) # save_copy: model đang mở giữ đường dẫn cũ
          when 'dae' then model.export(path, DAE_OPTIONS.dup)
          when 'png'
            # Khung nhìn hiện tại, không đổi camera của người dùng.
            model.active_view.write_image(filename: path, width: IMAGE_WIDTH, height: IMAGE_HEIGHT,
                                          antialias: true, transparent: false)
          end
        end

        def read_result(format, path)
          bytes = File.size(path)
          raise CommandError.new('too_large', too_large_message(path)) if bytes > self.class::MAX_BYTES

          {
            'format' => format,
            'filename' => File.basename(path),
            'bytes' => bytes,
            'saved_to' => path,
            'data_base64' => [File.binread(path)].pack('m0')
          }
        end

        def too_large_message(path)
          "File xuất lớn hơn #{MAX_BYTES / 1024 / 1024} MiB, không gửi qua cầu nối được. Bản sao nằm ở #{path}"
        end
      end

      # Chụp khung nhìn hiện tại (PNG 1280 × 720) để gửi AI xem. Dùng lại mọi kiểm tra của ExportModel
      # (gốc tên do server sinh, thư mục cố định, không ghi xuyên symlink, model rỗng); khác ở chỗ:
      # chỉ nhận "filename" (kích thước / định dạng cố định), ảnh ghi tạm vào exports/captures/
      # và luôn bị xoá ngay sau khi đọc, trần 5 MiB.
      class CaptureView < ExportModel
        NAME = 'capture_view'
        IMAGE_WIDTH = 1280
        IMAGE_HEIGHT = 720
        MAX_BYTES = 5 * 1024 * 1024

        def self.export_dir
          File.join(ExportModel.export_dir, 'captures')
        end

        def call(params, model)
          Helpers.require_model!(model)
          stem = valid_stem!(params['filename'])
          require_furniture!(model)
          path = target_path(stem, '.png')
          begin
            # Khung nhìn hiện tại, không đổi camera của người dùng.
            ok = model.active_view.write_image(filename: path, width: IMAGE_WIDTH, height: IMAGE_HEIGHT,
                                               antialias: true, transparent: false)
            check_written!(ok, path)
            read_result('png', path).reject { |key, _| key == 'saved_to' }
          ensure
            File.delete(path) if File.file?(path) && !File.symlink?(path)
          end
        end

        private

        def too_large_message(_path)
          "Ảnh chụp lớn hơn #{MAX_BYTES / 1024 / 1024} MiB, không gửi được"
        end
      end

      ALL = [Ping, ModelInfo, BuildFurniture, ListFurniture, DeleteFurniture, ExportModel, CaptureView].freeze
    end
  end
end
