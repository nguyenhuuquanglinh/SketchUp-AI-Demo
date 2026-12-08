# frozen_string_literal: true

require_relative 'panel'
require_relative 'defaults'
require_relative 'spec_validator'
require_relative 'generators/cabinet_generator'
require_relative 'generators/bed_generator'

module AICabinet
  module Core
    # Điểm vào của phần lõi: spec (Hash hoặc JSON) → danh sách Panel.
    #
    #   result = FurnitureFactory.build(spec)
    #   result.ok?     # => true / false
    #   result.errors  # => ["cabinet.width = 9000 nằm ngoài ..."]
    #   result.panels  # => [Panel, ...]
    #
    # Thêm loại mới: viết generator có hàm .call(spec) → [Panel] rồi đăng ký vào REGISTRY.
    module FurnitureFactory
      REGISTRY = {
        'wardrobe' => Generators::CabinetGenerator,
        'kitchen_base' => Generators::CabinetGenerator,
        'kitchen_wall' => Generators::CabinetGenerator,
        'bookshelf' => Generators::CabinetGenerator,
        'bed' => Generators::BedGenerator
      }.freeze

      Result = Struct.new(:spec, :panels, :errors) do
        def ok?
          errors.empty?
        end

        def bounds
          return nil if panels.empty?

          {
            min: [panels.map(&:x).min, panels.map(&:y).min, panels.map(&:z).min],
            max: [panels.map(&:max_x).max, panels.map(&:max_y).max, panels.map(&:max_z).max]
          }
        end
      end

      module_function

      # { 'wardrobe' => spec đầy đủ mặc định, ... } — UI dùng khi đổi loại nội thất.
      def defaults
        REGISTRY.keys.each_with_object({}) { |type, h| h[type] = Defaults.apply('type' => type) }
      end

      def build(spec)
        spec = Defaults.apply(spec)
        errors = SpecValidator.validate(spec)
        return Result.new(spec, [], errors) unless errors.empty?

        generator = REGISTRY.fetch(spec['type'])
        Result.new(spec, generator.call(spec), [])
      end
    end
  end
end
