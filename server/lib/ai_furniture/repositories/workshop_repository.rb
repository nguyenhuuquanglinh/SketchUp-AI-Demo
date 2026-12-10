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

      class NoActiveWorkshop < StandardError; end

      MATERIAL_KEYS = %w[name color thickness sheet_length sheet_width is_default note].freeze
      FIELDS = %w[name back_thickness door_gap drawer_slide_gap drawer_slide_length edge_banding].freeze

      # Mọi xưởng kèm số thiết kế, sắp theo tên.
      def list
        counts = @db[:designs].group_and_count(:workshop_id).to_hash(:workshop_id, :count)
        @db[:workshops].order(:name, :id).all.map { |row| present(row, counts.fetch(row[:id], 0)) }
      end

      def find(id)
        row = @db[:workshops][id: id]
        row && present(row, design_count(id))
      end

      # Xưởng đang dùng (nil nếu chưa có xưởng nào được bật).
      # `count: false` bỏ truy vấn đếm (design_count = nil) cho đường áp spec chỉ cần cấu hình xưởng.
      def active(count: true)
        row = @db[:workshops][is_active: true]
        row && present(row, count ? design_count(row[:id]) : nil)
      end

      # Như `active` nhưng báo lỗi rõ ràng khi không có xưởng nào đang dùng.
      def active!(count: true)
        active(count: count) || raise(NoActiveWorkshop, 'Chưa có xưởng nào đang dùng; hãy bật một xưởng trước khi tạo thiết kế')
      end

      # attrs khoá String như body API; không tự kiểm tra, route gọi WorkshopValidator trước.
      def create(attrs)
        find(@db[:workshops].insert(columns(attrs)))
      end

      def update(id, attrs)
        return nil unless @db[:workshops].where(id: id).update(columns(attrs).merge(updated_at: Sequel.function(:clock_timestamp))).positive?

        find(id)
      end

      # Tắt xưởng cũ rồi bật xưởng mới trong một transaction (chỉ mục duy nhất cho phép đúng một xưởng bật).
      def activate(id)
        @db.transaction do
          return nil unless @db[:workshops][id: id]

          @db[:workshops].where(is_active: true).update(is_active: false)
          @db[:workshops].where(id: id).update(is_active: true)
          find(id)
        end
      end

      # Chuyển thiết kế sang `move_to` (nếu có) rồi xoá. Còn thiết kế mà không chuyển thì khoá ngoại từ chối.
      def delete(id, move_to: nil)
        @db.transaction do
          @db[:designs].where(workshop_id: id).update(workshop_id: move_to) if move_to
          @db[:workshops].where(id: id).delete.positive?
        end
      end

      def names_except(id)
        @db[:workshops].exclude(id: id).select_map(:name)
      end

      def design_count(id)
        @db[:designs].where(workshop_id: id).count
      end

      private

      def columns(attrs)
        attrs.slice(*FIELDS).transform_keys(&:to_sym).merge(
          materials: Sequel.pg_jsonb(whitelist(attrs['materials']))
        )
      end

      # Chỉ giữ khoá vật liệu đã biết để khoá lạ không vào JSONB.
      def whitelist(materials)
        Array(materials).map { |m| m.is_a?(Hash) ? m.slice(*MATERIAL_KEYS) : m }
      end

      def present(row, design_count)
        {
          id: row[:id], name: row[:name], is_active: row[:is_active], design_count: design_count,
          materials: JSON.parse(JSON.generate(row[:materials])).map { |m| m.transform_keys(&:to_sym) },
          back_thickness: row[:back_thickness], door_gap: row[:door_gap],
          drawer_slide_gap: row[:drawer_slide_gap], drawer_slide_length: row[:drawer_slide_length],
          edge_banding: row[:edge_banding]
        }
      end
    end
  end
end
