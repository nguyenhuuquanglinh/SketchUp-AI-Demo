# frozen_string_literal: true

require 'sketchup.rb'
require_relative 'version'
require_relative 'ui/dialog'

module AICabinet
  # Nạp lại toàn bộ code Ruby của extension mà không cần khởi động lại SketchUp.
  # Gõ trong Ruby Console:  AICabinet.reload
  def self.reload
    original_verbose = $VERBOSE
    $VERBOSE = nil
    Dir.glob(File.join(__dir__, '**', '*.rb')).sort.each { |f| load f }
    Dialog.instance_variable_set(:@instance, nil) # dialog mở lại sẽ dùng code mới
    puts "AICabinet: đã nạp lại #{AICabinet::VERSION}"
  ensure
    $VERBOSE = original_verbose
  end

  unless file_loaded?(__FILE__)
    menu = UI.menu('Extensions').add_submenu('AI Furniture')
    menu.add_item('Mở trình tạo nội thất…') { Dialog.instance.show }

    toolbar = UI::Toolbar.new('AI Furniture')
    cmd = UI::Command.new('AI Furniture') { Dialog.instance.show }
    cmd.tooltip = 'Tạo nội thất bằng AI'
    cmd.status_bar_text = 'Mở cửa sổ AI Furniture'
    toolbar.add_item(cmd)
    toolbar.restore

    file_loaded(__FILE__)
  end
end
