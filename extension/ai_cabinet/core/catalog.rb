# frozen_string_literal: true

require_relative 'defaults'
require_relative 'furniture_factory'

module AICabinet
  module Core
    # Danh mục loại nội thất: nguồn sự thật cho loại, nhãn hiển thị và spec mặc định.
    # UI và API đọc từ đây. Thêm loại mới: thêm nhãn ở LABELS, mặc định ở
    # Defaults::BY_TYPE, generator ở FurnitureFactory::REGISTRY và enum trong
    # shared/schema/furniture_spec.schema.json (test catalog_test kiểm tra khớp).
    module Catalog
      LABELS = {
        'wardrobe' => 'Tủ quần áo',
        'kitchen_base' => 'Tủ bếp dưới',
        'kitchen_wall' => 'Tủ bếp trên',
        'bookshelf' => 'Kệ sách',
        'shoe_cabinet' => 'Tủ giày',
        'nightstand' => 'Tủ đầu giường',
        'desk' => 'Bàn học',
        'bed' => 'Giường',
        'bed_drawers' => 'Giường có ngăn kéo'
      }.freeze

      module_function

      def types
        FurnitureFactory::REGISTRY.keys
      end

      def label(type)
        LABELS.fetch(type, type)
      end

      def entries
        types.map do |type|
          { 'type' => type, 'label' => label(type), 'default_spec' => Defaults.apply('type' => type) }
        end
      end
    end
  end
end
