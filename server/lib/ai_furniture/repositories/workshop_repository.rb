# frozen_string_literal: true

require 'json'
require 'sequel'

module AIFurniture
  module Repositories
    # Xưởng sản xuất: vật liệu, khổ ván, hậu, khe hở, dán cạnh.
    class WorkshopRepository
      def initialize(db)
        @db = db
      end

      # Xưởng đang dùng (luôn có đúng một).
      def active
        row = @db[:workshops][is_active: true]
        row && present(row)
      end

      private

      def present(row)
        {
          id: row[:id], name: row[:name], is_active: row[:is_active],
          materials: JSON.parse(JSON.generate(row[:materials])).map { |m| m.transform_keys(&:to_sym) },
          back_thickness: row[:back_thickness], door_gap: row[:door_gap],
          drawer_slide_gap: row[:drawer_slide_gap], drawer_slide_length: row[:drawer_slide_length],
          edge_banding: row[:edge_banding]
        }
      end
    end
  end
end
