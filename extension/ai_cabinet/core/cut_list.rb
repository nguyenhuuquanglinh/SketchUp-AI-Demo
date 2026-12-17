# frozen_string_literal: true

module AICabinet
  module Core
    # Bảng cắt ván: danh sách Panel → các dòng gộp theo (vai trò, vật liệu, dày, dài, rộng, dán cạnh),
    # tổng hợp theo (vật liệu, dày), mục "Mặt bàn", "Gỗ thanh" và cảnh báo vượt khổ.
    #
    #   CutList.call(spec, panels) # spec đã qua Defaults.apply
    module CutList
      ROLE_LABELS = {
        'side' => 'Hông', 'top' => 'Nóc', 'bottom' => 'Đáy', 'back' => 'Hậu',
        'plinth' => 'Len chân', 'divider' => 'Vách', 'shelf' => 'Đợt',
        'door' => 'Cánh', 'drawer_front' => 'Mặt hộc',
        'drawer_side' => 'Thành hộc', 'drawer_runner' => 'Vách ray', 'drawer_back' => 'Hậu hộc', 'drawer_bottom' => 'Đáy hộc',
        'headboard' => 'Đầu giường', 'footboard' => 'Cuối giường', 'side_rail' => 'Thành giường',
        'ledger' => 'Thanh đỡ', 'slat' => 'Nan', 'center_beam' => 'Đà giữa', 'leg' => 'Chân giữa',
        'countertop' => 'Mặt bàn', 'desk_top' => 'Mặt bàn', 'modesty' => 'Vách yếm'
      }.freeze

      # Trục của cạnh được dán với tấm dán cạnh trước (:front).
      FRONT_EDGE_AXIS = {
        'side' => :z, 'divider' => :z,
        'top' => :x, 'bottom' => :x, 'shelf' => :x, 'plinth' => :x, 'modesty' => :x,
        'headboard' => :x, 'footboard' => :x,
        'side_rail' => :y
      }.freeze

      EDGE_TOLERANCE = 0.05
      EDGE_LABELS = { long: '1 dài', short: '1 ngắn', all: '4 cạnh', none: '' }.freeze

      module_function

      def call(spec, panels)
        material = spec['material'] || {}
        sheet_l = material['sheet_length']
        sheet_w = material['sheet_width']

        cut_panels = panels.select(&:cut?)
        rows = build_rows(cut_panels.reject { |p| special?(p) }, material, sheet_l, sheet_w)
        {
          rows: rows[:rows],
          summary: rows[:summary],
          countertop: build_countertop(cut_panels),
          solid_wood: build_solid_wood(cut_panels),
          warnings: rows[:warnings]
        }
      end

      def special?(panel)
        panel.material == 'solid_wood' || panel.role.to_s == 'countertop'
      end

      def label(role)
        ROLE_LABELS.fetch(role.to_s, role.to_s)
      end

      # Số làm tròn 0,1; số nguyên thì trả Integer (1886 chứ không phải 1886.0).
      def num(value)
        r = value.to_f.round(1)
        r == r.to_i ? r.to_i : r
      end

      def thickness_of(panel, material)
        if panel.material == 'back'
          material['back_thickness'].to_f
        else
          panel.cut_size[2]
        end
      end

      def edge_info(panel, length, width)
        case panel.edges
        when :all
          [:all, 2 * (length + width)]
        when :front
          axis = FRONT_EDGE_AXIS[panel.role.to_s]
          edge = axis ? panel.public_send("size_#{axis}") : length
          [(edge - length).abs <= EDGE_TOLERANCE ? :long : :short, edge]
        else
          [:none, 0.0]
        end
      end

      def build_rows(panels, material, sheet_l, sheet_w)
        groups = {}
        panels.each do |panel|
          length, width = panel.cut_size
          thickness = thickness_of(panel, material)
          kind, edge_mm = edge_info(panel, length, width)
          key = [panel.role.to_s, material['name'], thickness.to_f.round(1), length.to_f.round(1), width.to_f.round(1), kind]
          group = groups[key] ||= { panel: panel, kind: kind, quantity: 0, edge_mm: 0.0, area_mm2: 0.0,
                                    thickness: thickness, length: length, width: width }
          group[:quantity] += 1
          group[:edge_mm] += edge_mm
          group[:area_mm2] += length * width
        end

        rows = []
        warnings = []
        summary = {}
        groups.each do |key, g|
          role, name, thickness, length, width = key
          oversize = oversize?(length, width, sheet_l, sheet_w)
          row_label = label(role)
          row_label = "#{row_label} × #{g[:quantity]}" if g[:quantity] > 1
          rows << {
            name: row_label, role: role, material: name, thickness: num(thickness),
            length: num(length), width: num(width), quantity: g[:quantity],
            edges: EDGE_LABELS.fetch(g[:kind]), edge_length_mm: num(g[:edge_mm]),
            oversize: oversize,
            warning: oversize ? "Vượt khổ ván #{num(sheet_l)} × #{num(sheet_w)}" : nil
          }
          if oversize
            warnings << "#{row_label}: #{num(length)} × #{num(width)} vượt khổ ván " \
                        "#{num(sheet_l)} × #{num(sheet_w)}"
          end
          s = summary[[name, thickness]] ||= { material: name, thickness: num(thickness), area: 0.0, edge: 0.0 }
          s[:area] += g[:area_mm2]
          s[:edge] += g[:edge_mm]
        end

        {
          rows: rows,
          warnings: warnings,
          summary: summary.values.map do |s|
            { material: s[:material], thickness: s[:thickness],
              area_m2: (s[:area] / 1_000_000.0).round(2), edge_banding_m: (s[:edge] / 1000.0).round(2) }
          end
        }
      end

      def oversize?(length, width, sheet_l, sheet_w)
        return false unless sheet_l && sheet_w

        length > sheet_l || width > sheet_w
      end

      def build_countertop(panels)
        groups = {}
        panels.select { |p| p.role.to_s == 'countertop' }.each do |p|
          key = [p.size_x.to_f.round(1), p.size_y.to_f.round(1), p.size_z.to_f.round(1)]
          groups[key] = (groups[key] || 0) + 1
        end
        groups.map do |(length, depth, thickness), qty|
          { name: label('countertop'), length: num(length), depth: num(depth),
            thickness: num(thickness), quantity: qty }
        end
      end

      def build_solid_wood(panels)
        groups = {}
        panels.select { |p| p.material == 'solid_wood' }.each do |p|
          length, a, b = p.cut_size
          key = [p.role.to_s, length.to_f.round(1), a.to_f.round(1), b.to_f.round(1)]
          groups[key] = (groups[key] || 0) + 1
        end
        groups.map do |(role, length, a, b), qty|
          { name: label(role), length: num(length), section: "#{num(a)} × #{num(b)}", quantity: qty }
        end
      end
    end
  end
end
