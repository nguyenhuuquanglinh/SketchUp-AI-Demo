# frozen_string_literal: true

require_relative 'test_helper'
require 'csv'
require 'zip'
require 'stringio'

class CutListExportTest < Minitest::Test
  Export = AIFurniture::Services::CutListExport

  def cut_list
    @cut_list ||= begin
      result = AICabinet::Core::FurnitureFactory.build('type' => 'wardrobe')
      AICabinet::Core::CutList.call(result.spec, result.panels)
    end
  end

  def zip_entry(binary, name)
    Zip::File.open_buffer(StringIO.new(binary)) { |zip| return zip.read(name).dup.force_encoding('UTF-8') }
  end

  def test_csv_starts_with_bom_and_header
    csv = Export.to_csv(cut_list)
    assert csv.start_with?("﻿")
    assert_equal Encoding::UTF_8, csv.encoding
    header = 'STT,Tên,Vật liệu,Dày (mm),Dài (mm),Rộng (mm),Số lượng,Dán cạnh,Mét chỉ,Ghi chú'
    assert_equal header, csv.delete_prefix("﻿").lines.first.chomp
  end

  def test_csv_has_one_line_per_row
    parsed = CSV.parse(Export.to_csv(cut_list).delete_prefix("﻿"))
    assert_equal cut_list[:rows].size + 1, parsed.size
    assert(parsed.any? { |line| line[1] == 'Hông × 2' })
    assert_equal '1', parsed[1][0]
  end

  def test_csv_edge_metres_is_edge_length_over_1000
    row = cut_list[:rows].find { |r| r[:edge_length_mm].to_f.positive? }
    parsed = CSV.parse(Export.to_csv(cut_list).delete_prefix("﻿"))
    line = parsed.find { |l| l[1] == row[:name] }
    assert_equal format('%.2f', row[:edge_length_mm] / 1000.0), line[8]
  end

  def test_csv_warning_goes_to_notes_column
    list = cut_list.merge(rows: [cut_list[:rows].first.merge(warning: 'Vượt khổ ván')])
    parsed = CSV.parse(Export.to_csv(list).delete_prefix("﻿"))
    assert_equal 'Vượt khổ ván', parsed[1][9]
  end

  def test_xlsx_is_zip_with_three_sheets
    xlsx = Export.to_xlsx(cut_list, title: 'Tủ áo')
    assert xlsx.start_with?('PK')
    workbook = zip_entry(xlsx, 'xl/workbook.xml')
    ['Bảng cắt', 'Tổng hợp', 'Gỗ thanh'].each { |name| assert_includes workbook, %(name="#{name}") }
    assert_includes zip_entry(xlsx, 'xl/sharedStrings.xml'), 'Hông × 2'
  end

  def test_xlsx_numbers_are_numeric_cells_and_empty_solid_wood_has_header
    xlsx = Export.to_xlsx(cut_list, title: 'Tủ áo')
    sheet1 = zip_entry(xlsx, 'xl/worksheets/sheet1.xml')
    assert_match(/<c [^>]*t="n"[^>]*><v>\d/, sheet1)
    assert_includes zip_entry(xlsx, 'xl/sharedStrings.xml'), 'Tiết diện'
  end

  def test_xlsx_includes_countertop_section
    list = cut_list.merge(countertop: [{ name: 'Mặt bàn đá', length: 2000, depth: 600, thickness: 20, quantity: 1 }])
    strings = zip_entry(Export.to_xlsx(list, title: 'Bếp'), 'xl/sharedStrings.xml')
    assert_includes strings, 'Mặt bàn đá'
  end

  HARDWARE = [
    { name: 'Bản lề', unit: 'cái', quantity: 8, detail: '2 cánh × 4' },
    { name: 'Ray hộc kéo 350 mm', unit: 'cặp', quantity: 2, detail: '1 cặp / hộc' },
    { name: 'Tay nắm', unit: 'cái', quantity: 4, detail: '2 cánh + 2 mặt hộc' }
  ].freeze

  def test_xlsx_with_hardware_has_hardware_sheet
    xlsx = Export.to_xlsx(cut_list, title: 'Tủ áo', hardware: HARDWARE)
    assert_includes zip_entry(xlsx, 'xl/workbook.xml'), 'name="Phụ kiện"'
    sheet = zip_entry(xlsx, 'xl/worksheets/sheet4.xml')
    assert_equal 4, sheet.scan('<row ').size
    strings = zip_entry(xlsx, 'xl/sharedStrings.xml')
    ['Tên', 'Quy cách', 'Đơn vị', 'Số lượng', 'Bản lề', '2 cánh × 4', 'Ray hộc kéo 350 mm'].each do |text|
      assert_includes strings, text
    end
  end

  def test_xlsx_without_hardware_has_no_hardware_sheet
    refute_includes zip_entry(Export.to_xlsx(cut_list, title: 'Tủ áo'), 'xl/workbook.xml'), 'Phụ kiện'
    refute_includes zip_entry(Export.to_xlsx(cut_list, title: 'Tủ áo', hardware: []), 'xl/workbook.xml'), 'Phụ kiện'
  end

  def test_csv_has_no_hardware
    refute_includes Export.to_csv(cut_list), 'Bản lề'
  end
end
