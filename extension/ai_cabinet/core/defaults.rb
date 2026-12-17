# frozen_string_literal: true

require_relative 'production_defaults'

module AICabinet
  module Core
    # Thông số mặc định cho từng loại nội thất. Spec người dùng / AI gửi lên
    # được trộn (deep merge) lên trên mặc định, nên có thể gửi spec thiếu trường.
    module Defaults
      MATERIAL = ProductionDefaults.material.freeze

      SECTION = {
        'width_ratio' => 1,
        'shelves' => 0,
        'doors' => 0,
        'drawers' => 0,
        'drawer_height' => 180
      }.freeze

      BY_TYPE = {
        'wardrobe' => {
          'name' => 'Tủ quần áo',
          'cabinet' => {
            'width' => 1200, 'height' => 2000, 'depth' => 580,
            'plinth_height' => 80, 'countertop' => false,
            'sections' => [{ 'shelves' => 3, 'doors' => 2 }]
          },
          'bed' => nil
        },
        'kitchen_base' => {
          'name' => 'Tủ bếp dưới',
          'cabinet' => {
            'width' => 800, 'height' => 720, 'depth' => 560,
            'plinth_height' => 100, 'countertop' => true,
            'sections' => [{ 'shelves' => 1, 'doors' => 2 }]
          },
          'bed' => nil
        },
        'kitchen_wall' => {
          'name' => 'Tủ bếp trên',
          'cabinet' => {
            'width' => 800, 'height' => 700, 'depth' => 330,
            'plinth_height' => 0, 'countertop' => false,
            'sections' => [{ 'shelves' => 1, 'doors' => 2 }]
          },
          'bed' => nil
        },
        'bookshelf' => {
          'name' => 'Kệ sách',
          'cabinet' => {
            'width' => 800, 'height' => 1800, 'depth' => 300,
            'plinth_height' => 50, 'countertop' => false,
            'sections' => [{ 'shelves' => 4, 'doors' => 0 }]
          },
          'bed' => nil
        },
        'shoe_cabinet' => {
          'name' => 'Tủ giày',
          'cabinet' => {
            'width' => 1000, 'height' => 1000, 'depth' => 350,
            'plinth_height' => 50, 'countertop' => false,
            'sections' => [{ 'shelves' => 3, 'doors' => 2 }]
          },
          'bed' => nil
        },
        'nightstand' => {
          'name' => 'Tủ đầu giường',
          'cabinet' => {
            'width' => 450, 'height' => 550, 'depth' => 400,
            'plinth_height' => 50, 'countertop' => false,
            'sections' => [{ 'drawers' => 2, 'drawer_height' => 230, 'doors' => 0, 'shelves' => 0 }]
          },
          'bed' => nil
        },
        'desk' => {
          'name' => 'Bàn học',
          'cabinet' => {
            'width' => 1200, 'height' => 750, 'depth' => 600,
            'plinth_height' => 0, 'countertop' => false,
            'sections' => [{ 'drawers' => 1, 'drawer_height' => 140, 'doors' => 0, 'shelves' => 0 }]
          },
          'bed' => nil
        },
        'bed' => {
          'name' => 'Giường',
          'cabinet' => nil,
          'bed' => {
            'mattress_width' => 1600, 'mattress_length' => 2000,
            'frame_height' => 350, 'headboard_height' => 1000,
            'footboard_height' => 350, 'slat_count' => 12, 'show_mattress' => true,
            'drawers' => 0
          }
        },
        'bed_drawers' => {
          'name' => 'Giường có ngăn kéo',
          'cabinet' => nil,
          'bed' => {
            'mattress_width' => 1600, 'mattress_length' => 2000,
            'frame_height' => 450, 'headboard_height' => 1000,
            'footboard_height' => 450, 'slat_count' => 12, 'show_mattress' => true,
            'drawers' => 2
          }
        }
      }.freeze

      module_function

      # Trả về spec đầy đủ (Hash khóa String) = mặc định của loại + spec truyền vào.
      def apply(spec)
        spec = stringify_keys(spec || {})
        type = spec['type'].to_s
        base = BY_TYPE[type]
        return spec unless base # loại lạ: để SpecValidator báo lỗi

        merged = deep_merge(deep_dup(base), spec)
        merged['type'] = type
        merged['material'] = MATERIAL.merge(merged['material'] || {})
        # Sai kiểu (vd production là chuỗi): giữ nguyên để SpecValidator báo lỗi.
        prod = merged['production']
        merged['production'] = prod.nil? || prod.is_a?(Hash) ? ProductionDefaults::PRODUCTION.merge(prod || {}) : prod
        merged['notes'] = spec['notes'].nil? ? [] : spec['notes']
        if merged['cabinet']
          merged['cabinet'] = deep_merge(deep_dup(base['cabinet'] || {}), merged['cabinet'])
          merged['cabinet']['sections'] = Array(merged['cabinet']['sections']).map { |s| SECTION.merge(s || {}) }
        end
        merged['bed'] = deep_merge(deep_dup(base['bed']), merged['bed']) if merged['bed'] && base['bed']
        merged
      end

      def deep_merge(a, b)
        return deep_dup(b) unless a.is_a?(Hash) && b.is_a?(Hash)

        a.merge(b) do |_key, old_v, new_v|
          if new_v.nil?
            old_v.is_a?(Hash) ? nil : old_v
          else
            deep_merge(old_v, new_v)
          end
        end
      end

      def deep_dup(obj)
        case obj
        when Hash then obj.each_with_object({}) { |(k, v), h| h[k] = deep_dup(v) }
        when Array then obj.map { |v| deep_dup(v) }
        else obj
        end
      end

      def stringify_keys(obj)
        case obj
        when Hash then obj.each_with_object({}) { |(k, v), h| h[k.to_s] = stringify_keys(v) }
        when Array then obj.map { |v| stringify_keys(v) }
        else obj
        end
      end
    end
  end
end
