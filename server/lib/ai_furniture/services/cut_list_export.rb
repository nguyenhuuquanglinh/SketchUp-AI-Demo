# frozen_string_literal: true

require 'csv'
require 'axlsx'

module AIFurniture
  module Services
    # Bảng cắt → CSV (UTF-8 có BOM để Excel đọc đúng tiếng Việt) hoặc xlsx (3 sheet, thêm sheet Phụ kiện khi có).
    module CutListExport
      BOM = "﻿"
      CUT_HEADER = ['STT', 'Tên', 'Vật liệu', 'Dày (mm)', 'Dài (mm)', 'Rộng (mm)', 'Số lượng', 'Dán cạnh',
                    'Mét chỉ', 'Ghi chú'].freeze
      SUMMARY_HEADER = ['Vật liệu', 'Dày (mm)', 'Diện tích (m²)', 'Mét chỉ'].freeze
      COUNTERTOP_HEADER = ['Tên', 'Dài (mm)', 'Sâu (mm)', 'Dày (mm)', 'Số lượng'].freeze
      HARDWARE_HEADER = ['Tên', 'Quy cách', 'Đơn vị', 'Số lượng'].freeze
      SOLID_WOOD_HEADER = ['Tên', 'Dài (mm)', 'Tiết diện', 'Số lượng'].freeze

      module_function

      def to_csv(cut_list)
        body = CSV.generate do |csv|
          csv << CUT_HEADER
          cut_rows(cut_list).each { |line| csv << line.each_with_index.map { |v, i| i == 8 ? format('%.2f', v) : v } }
        end
        "#{BOM}#{body}"
      end

      # title: tên thiết kế (caxlsx không có thuộc tính tiêu đề tài liệu nên chưa ghi vào file).
      def to_xlsx(cut_list, title:, hardware: []) # rubocop:disable Lint/UnusedMethodArgument
        package = Axlsx::Package.new(use_shared_strings: true)
        workbook = package.workbook
        workbook.add_worksheet(name: 'Bảng cắt') do |sheet|
          sheet.add_row CUT_HEADER
          cut_rows(cut_list).each { |line| sheet.add_row line }
        end
        workbook.add_worksheet(name: 'Tổng hợp') { |sheet| fill_summary(sheet, cut_list) }
        workbook.add_worksheet(name: 'Gỗ thanh') do |sheet|
          sheet.add_row SOLID_WOOD_HEADER
          cut_list[:solid_wood].each do |w|
            sheet.add_row [w[:name], w[:length], w[:section], w[:quantity]]
          end
        end
        add_hardware_sheet(workbook, hardware)
        package.to_stream.read
      end

      def add_hardware_sheet(workbook, hardware)
        return if hardware.empty?

        workbook.add_worksheet(name: 'Phụ kiện') do |sheet|
          sheet.add_row HARDWARE_HEADER
          hardware.each { |h| sheet.add_row [h[:name], h[:detail], h[:unit], h[:quantity]] }
        end
      end

      def cut_rows(cut_list)
        cut_list[:rows].each_with_index.map do |r, i|
          [i + 1, r[:name], r[:material], r[:thickness], r[:length], r[:width], r[:quantity], r[:edges],
           (r[:edge_length_mm].to_f / 1000).round(2), r[:warning]]
        end
      end

      def fill_summary(sheet, cut_list)
        sheet.add_row SUMMARY_HEADER
        summary = cut_list[:summary]
        summary.each { |s| sheet.add_row [s[:material], s[:thickness], s[:area_m2], s[:edge_banding_m]] }
        sheet.add_row ['Tổng', nil, summary.sum { |s| s[:area_m2].to_f }.round(2),
                       summary.sum { |s| s[:edge_banding_m].to_f }.round(2)]
        return if cut_list[:countertop].empty?

        sheet.add_row []
        sheet.add_row ['Mặt bàn']
        sheet.add_row COUNTERTOP_HEADER
        cut_list[:countertop].each do |c|
          sheet.add_row [c[:name], c[:length], c[:depth], c[:thickness], c[:quantity]]
        end
      end
    end
  end
end
