# frozen_string_literal: true

require 'json'
require 'sequel'
require 'time'
require_relative 'workshop_repository'

module AIFurniture
  module Repositories
    # Lưu thiết kế (spec hiện tại) và lịch sử chỉnh sửa (revisions).
    # Spec truyền vào phải đã hợp lệ — route kiểm tra bằng FurnitureFactory trước.
    class DesignRepository
      REVISION_FIELDS = %i[source prompt model input_tokens output_tokens].freeze

      def initialize(db)
        @db = db
      end

      # `q`: tìm trong tên, không phân biệt hoa thường; `%` và `_` là ký tự thường, không phải ký tự đại diện.
      def list(template: nil, workshop_id: nil, type: nil, q: nil)
        dataset = with_workshop.order(Sequel.desc(Sequel[:designs][:updated_at]), Sequel.desc(Sequel[:designs][:id]))
        dataset = dataset.where(Sequel[:designs][:is_template] => template) unless template.nil?
        dataset = dataset.where(Sequel[:designs][:workshop_id] => workshop_id) unless workshop_id.nil?
        dataset = dataset.where(Sequel[:designs][:furniture_type] => type) unless type.nil?
        dataset = dataset.where(Sequel.ilike(Sequel[:designs][:name], "%#{escape_like(q)}%")) unless q.nil?
        dataset.all.map { |row| present(row) }
      end

      def find(id)
        row = with_workshop.where(Sequel[:designs][:id] => id).first
        return nil unless row

        revisions = @db[:design_revisions].where(design_id: id).order(Sequel.desc(:id)).all
        present(row).merge(revisions: revisions.map { |r| present_revision(r) })
      end

      def create(name:, spec:, revision:, is_template: false, workshop_id: nil)
        @db.transaction do
          id = @db[:designs].insert(
            name: name, furniture_type: spec['type'], spec: Sequel.pg_jsonb(spec), is_template: is_template,
            workshop_id: workshop_id || WorkshopRepository.new(@db).active![:id]
          )
          add_revision(id, spec, revision)
          find(id)
        end
      end

      def update(id, name: nil, spec: nil, is_template: nil, revision: nil)
        @db.transaction do
          row = @db[:designs].where(id: id).for_update.first
          return nil unless row

          changes = { updated_at: Sequel.function(:clock_timestamp) }
          changes[:name] = name unless name.nil?
          changes[:is_template] = is_template unless is_template.nil?
          if spec && plain(row[:spec]) != spec
            changes[:spec] = Sequel.pg_jsonb(spec)
            changes[:furniture_type] = spec['type']
            add_revision(id, spec, revision || { source: 'manual' })
          end
          @db[:designs].where(id: id).update(changes)
          find(id)
        end
      end

      def delete(id)
        @db[:designs].where(id: id).delete.positive?
      end

      private

      def escape_like(text)
        text.gsub(/[\\%_]/) { |c| "\\#{c}" }
      end

      # designs kèm tên xưởng (một truy vấn, không N+1).
      def with_workshop
        @db[:designs].join(:workshops, id: :workshop_id)
                     .select_all(:designs).select_append(Sequel[:workshops][:name].as(:workshop_name))
      end

      def add_revision(design_id, spec, revision)
        fields = revision.select { |k, _| REVISION_FIELDS.include?(k) }
        @db[:design_revisions].insert(fields.merge(design_id: design_id, spec: Sequel.pg_jsonb(spec)))
      end

      def present(row)
        {
          id: row[:id], name: row[:name], furniture_type: row[:furniture_type],
          is_template: row[:is_template], workshop_id: row[:workshop_id],
          workshop: { id: row[:workshop_id], name: row[:workshop_name] }, spec: plain(row[:spec]),
          created_at: iso(row[:created_at]), updated_at: iso(row[:updated_at])
        }
      end

      def present_revision(row)
        REVISION_FIELDS.each_with_object(id: row[:id], spec: plain(row[:spec]), created_at: iso(row[:created_at])) do |k, h|
          h[k] = row[k]
        end
      end

      # ISO 8601: Date.parse của mọi trình duyệt đọc được (Time#to_s thì chỉ Chromium).
      def iso(time)
        time&.iso8601(3)
      end

      # JSONBHash của Sequel → Hash thường (so sánh và JSON.generate dễ đoán).
      def plain(value)
        JSON.parse(JSON.generate(value))
      end
    end
  end
end
