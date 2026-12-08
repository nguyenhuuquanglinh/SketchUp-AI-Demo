# frozen_string_literal: true

module AICabinet
  module SketchupBridge
    # Tạo / lấy vật liệu SketchUp theo khóa vật liệu của Panel.
    class Materials
      FIXED_COLORS = {
        'countertop' => ['AI - Mặt bàn', '#3C3C3C'],
        'mattress' => ['AI - Nệm', '#FAFAFA'],
        'solid_wood' => ['AI - Gỗ thịt', '#B98A5A']
      }.freeze

      def initialize(model, material_spec)
        @model = model
        @spec = material_spec
        @cache = {}
      end

      # key: 'carcass' | 'door' | 'back' | 'countertop' | 'mattress' | 'solid_wood'
      def [](key)
        @cache[key] ||= fetch_or_create(*name_and_color(key))
      end

      private

      def name_and_color(key)
        return FIXED_COLORS[key] if FIXED_COLORS.key?(key)

        base = "AI - #{@spec['name']}"
        case key
        when 'back' then ["#{base} (hậu)", darken(@spec['color'], 0.9)]
        else [base, @spec['color']]
        end
      end

      def fetch_or_create(name, hex)
        material = @model.materials[name] || @model.materials.add(name)
        material.color = Sketchup::Color.new(hex)
        material
      end

      def darken(hex, factor)
        r, g, b = hex.delete('#').scan(/../).map { |c| (c.to_i(16) * factor).round.clamp(0, 255) }
        format('#%02X%02X%02X', r, g, b)
      end
    end
  end
end
