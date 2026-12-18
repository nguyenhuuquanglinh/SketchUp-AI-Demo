# frozen_string_literal: true

# Chạy: cd server && bundle exec ruby -Itest test/prompt_test.rb
require 'minitest/autorun'
require_relative '../lib/ai_furniture/services/prompt'

class PromptTest < Minitest::Test
  PROMPT = AIFurniture::Services::SYSTEM_PROMPT

  # Gợi ý cho bàn học phải khớp ràng buộc chỗ để chân của SpecValidator (cao − dày − 450).
  def test_desk_prompt_states_drawer_height_rule
    assert_includes PROMPT, 'drawers × drawer_height ≤ cao − dày ván − 450'
    refute_match(/drawers 0-2 \(hộc treo bên phải\), drawer_height 120-150,/, PROMPT)
  end

  def test_general_drawer_rule_excepts_desk
    assert_includes PROMPT, 'trừ desk: hộc treo xếp từ trên xuống'
  end

  # Ray hộc ngắn nhất 250 mm (SpecValidator chặn tủ quá nông có hộc kéo).
  def test_prompt_states_minimum_depth_for_drawers
    assert_includes PROMPT, 'ray ngắn nhất 250 mm'
    assert_includes PROMPT, 'cabinet.depth ≥ 260 + back_thickness'
  end
end
