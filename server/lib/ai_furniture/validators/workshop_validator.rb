# frozen_string_literal: true

require_relative '../core'
require_relative '../../../../extension/ai_cabinet/core/spec_validator'

module AIFurniture
  module Validators
    # Kiểm tra xưởng trước khi lưu. Khoảng giá trị lấy từ SpecValidator để mọi xưởng
    # hợp lệ đều cho ra spec hợp lệ. Trả Hash {tên trường => thông báo}; rỗng là hợp lệ.
    class WorkshopValidator
      Spec = AICabinet::Core::SpecValidator
      LIMITS = Spec::LIMITS

      def self.call(attrs, others:)
        new(attrs, others).call
      end

      def initialize(attrs, others)
        @attrs = attrs.is_a?(Hash) ? attrs : {}
        @others = others.map { |n| normalize(n) }
        @errors = {}
      end

      def call
        check_name
        check_materials
        check_range('back_thickness', 'Độ dày hậu', LIMITS['material.back_thickness'])
        check_range('door_gap', 'Khe cửa', LIMITS['production.door_gap'])
        check_range('drawer_slide_gap', 'Khe ray ngăn kéo', LIMITS['production.drawer_slide_gap'])
        check_slide_length
        check_edge_banding
        @errors
      end

      private

      def normalize(name)
        name.to_s.strip.downcase
      end

      def fail_on(field, message)
        @errors[field] ||= message
      end

      def number?(value)
        value.is_a?(Numeric)
      end

      def in_range?(value, limits)
        number?(value) && value >= limits[0] && value <= limits[1]
      end

      def check_name
        name = normalize(@attrs['name'])
        if name.empty?
          fail_on('name', 'Tên xưởng không được để trống')
        elsif @others.include?(name)
          fail_on('name', 'Tên xưởng đã có')
        end
      end

      def check_range(field, label, limits)
        return if in_range?(@attrs[field], limits)

        fail_on(field, "#{label} phải từ #{limits[0]} đến #{limits[1]} mm")
      end

      def check_slide_length
        limits = LIMITS['production.drawer_slide_length']
        value = @attrs['drawer_slide_length']
        label = 'Chiều dài ray'
        if !in_range?(value, limits)
          fail_on('drawer_slide_length', "#{label} phải từ #{limits[0]} đến #{limits[1]} mm")
        elsif (value % Spec::SLIDE_LENGTH_STEP) != 0
          fail_on('drawer_slide_length', "#{label} phải là bội của #{Spec::SLIDE_LENGTH_STEP} mm")
        end
      end

      def check_edge_banding
        return if Spec::EDGE_BANDING_MODES.include?(@attrs['edge_banding'])

        fail_on('edge_banding', "Dán cạnh chỉ hỗ trợ: #{Spec::EDGE_BANDING_MODES.join(', ')}")
      end

      def check_materials
        materials = @attrs['materials']
        unless materials.is_a?(Array) && !materials.empty?
          return fail_on('materials', 'Cần ít nhất một vật liệu')
        end

        seen = []
        materials.each_with_index do |m, i|
          m = {} unless m.is_a?(Hash)
          check_material(m, i, seen)
        end
        defaults = materials.count { |m| m.is_a?(Hash) && m['is_default'] == true }
        fail_on('materials', 'Cần đúng một vật liệu mặc định') unless defaults == 1
      end

      def check_material(material, index, seen)
        prefix = "materials[#{index}]"
        check_material_name(material, prefix, seen)
        unless Spec::HEX_COLOR.match?(material['color'].to_s)
          fail_on("#{prefix}.color", 'Màu phải có dạng #RRGGBB')
        end
        check_material_range(material, prefix, 'thickness', 'Độ dày', LIMITS['material.thickness'])
        check_material_range(material, prefix, 'sheet_length', 'Chiều dài khổ ván', LIMITS['material.sheet_length'])
        check_material_range(material, prefix, 'sheet_width', 'Chiều rộng khổ ván', LIMITS['material.sheet_width'])
        return unless number?(material['sheet_length']) && number?(material['sheet_width']) &&
                      material['sheet_width'] > material['sheet_length']

        fail_on("#{prefix}.sheet_width", 'Chiều rộng khổ ván không được lớn hơn chiều dài')
      end

      def check_material_name(material, prefix, seen)
        name = normalize(material['name'])
        if name.empty?
          fail_on("#{prefix}.name", 'Tên vật liệu không được để trống')
        elsif seen.include?(name)
          fail_on("#{prefix}.name", 'Tên vật liệu đã có trong xưởng')
        end
        seen << name
      end

      def check_material_range(material, prefix, key, label, limits)
        return if in_range?(material[key], limits)

        fail_on("#{prefix}.#{key}", "#{label} phải từ #{limits[0]} đến #{limits[1]} mm")
      end
    end
  end
end
