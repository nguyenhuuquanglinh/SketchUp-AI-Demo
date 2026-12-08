# frozen_string_literal: true

require 'json'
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

        def furniture_groups(model)
          model.active_entities.to_a.select do |e|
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

      ALL = [Ping, ModelInfo, BuildFurniture, ListFurniture, DeleteFurniture].freeze
    end
  end
end
