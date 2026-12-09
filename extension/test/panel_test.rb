# frozen_string_literal: true

require 'minitest/autorun'
require_relative '../ai_cabinet/core/furniture_factory'

class PanelTest < Minitest::Test
  include AICabinet::Core

  def panels_of(spec)
    result = FurnitureFactory.build(spec)
    assert_empty result.errors
    result.panels
  end

  def test_panel_with_nine_args_has_no_edges_and_is_cut
    panel = Panel.new('Tấm', :side, 0, 0, 0, 10, 20, 30, 'carcass')
    assert_nil panel.edges
    assert_nil panel.cut
    assert panel.cut?
    assert_nil panel.to_h[:edges]
    assert_equal true, panel.to_h[:cut]
  end

  def test_to_h_outputs_edges_as_string_and_cut_flag
    panel = Panel.new('Cánh', :door, 0, 0, 0, 10, 20, 30, 'door', :all, false)
    assert_equal 'all', panel.to_h[:edges]
    assert_equal false, panel.to_h[:cut]
    refute panel.cut?
  end

  def test_default_wardrobe_edges_by_role
    panels = panels_of('type' => 'wardrobe')
    sides = panels.select { |p| p.role == :side }
    doors = panels.select { |p| p.role == :door }
    refute_empty sides
    refute_empty doors
    assert(sides.all? { |p| p.edges == :front })
    assert(doors.all? { |p| p.edges == :all })
    assert(panels.select { |p| p.role == :back }.all? { |p| p.edges.nil? })
    assert(panels.all?(&:cut?))
  end

  def test_cabinet_roles_front_edges_and_countertop_none
    spec = { 'type' => 'wardrobe', 'cabinet' => { 'countertop' => true } }
    panels = panels_of(spec)
    %i[top bottom].each do |role|
      assert(panels.select { |p| p.role == role }.all? { |p| p.edges == :front }, role.to_s)
    end
    assert(panels.select { |p| p.role == :countertop }.all? { |p| p.edges.nil? })
  end

  def test_default_bed_edges_and_mattress_not_cut
    panels = panels_of('type' => 'bed')
    mattress = panels.find { |p| p.role == :mattress }
    refute mattress.cut?
    assert_equal false, mattress.to_h[:cut]
    %i[headboard footboard side_rail].each do |role|
      assert(panels.select { |p| p.role == role }.all? { |p| p.edges == :front }, role.to_s)
    end
    assert(panels.select { |p| p.role == :ledger }.all? { |p| p.edges.nil? })
    assert(panels.select { |p| p.role == :slat }.all? { |p| p.edges.nil? })
    assert(panels.reject { |p| p.role == :mattress }.all?(&:cut?))
  end
end
