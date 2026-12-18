# frozen_string_literal: true

require_relative 'panel'
require_relative 'defaults'
require_relative 'drawer_slide'
require_relative 'spec_validator'
require_relative 'generators/cabinet_generator'
require_relative 'generators/bed_generator'
require_relative 'generators/desk_generator'

module AICabinet
  module Core
    # Điểm vào của phần lõi: spec (Hash hoặc JSON) → danh sách Panel.
    #
    #   result = FurnitureFactory.build(spec)
    #   result.ok?     # => true / false
    #   result.errors  # => ["cabinet.width = 9000 nằm ngoài ..."]
    #   result.panels  # => [Panel, ...]
    #
    # Thêm loại mới: viết generator có hàm .call(spec, slide_length: nil) → [Panel] rồi đăng ký vào REGISTRY
    # (slide_length: chiều dài ray đã tính bằng DrawerSlide.fit; nil thì generator tự tính).
    module FurnitureFactory
      REGISTRY = {
        'wardrobe' => Generators::CabinetGenerator,
        'kitchen_base' => Generators::CabinetGenerator,
        'kitchen_wall' => Generators::CabinetGenerator,
        'bookshelf' => Generators::CabinetGenerator,
        'shoe_cabinet' => Generators::CabinetGenerator,
        'nightstand' => Generators::CabinetGenerator,
        'desk' => Generators::DeskGenerator,
        'bed' => Generators::BedGenerator,
        'bed_drawers' => Generators::BedGenerator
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

      # Lỗi kiểu khi trộn mặc định / kiểm tra: spec là JSON hợp lệ nhưng sai cấu trúc
      # (vd "cabinet": "abc"). Trả về lỗi thay vì để exception lọt ra (API sẽ thành 500).
      SHAPE_ERRORS = [TypeError, NoMethodError, ArgumentError, IndexError, KeyError].freeze

      def build(spec)
        begin
          spec = Defaults.apply(spec)
          errors = SpecValidator.validate(spec)
        rescue *SHAPE_ERRORS
          return Result.new(spec, [], ['Spec sai cấu trúc: kiểm tra kiểu dữ liệu của từng trường ' \
                                       '(object, mảng, số) theo shared/schema/furniture_spec.schema.json'])
        end
        return Result.new(spec, [], errors) unless errors.empty?

        kept = spec['notes'].reject { |n| DrawerSlide.note?(n) }
        spec['notes'] = kept
        # Ray tính một lần ở đây rồi truyền cho generator.
        slide_length, note = DrawerSlide.fit(spec)
        note = nil unless DrawerSlide.drawers?(spec)
        panels = REGISTRY.fetch(spec['type']).call(spec, slide_length: slide_length)
        # Ghi chú rút ray chỉ khi có ít nhất một hộp hộc (có ray); đứng trước ghi chú hộc của generator.
        if note && panels.any? { |p| p.role == :drawer_bottom }
          spec['notes'] = kept + [note] + spec['notes'].drop(kept.size)
        end
        Result.new(spec, panels, [])
      end
    end
  end
end
