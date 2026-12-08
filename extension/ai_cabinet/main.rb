# frozen_string_literal: true

require 'sketchup.rb'
require_relative 'version'
require_relative 'settings'
require_relative 'bridge/controller'
require_relative 'ui/dialog'

module AICabinet
  # Nạp lại toàn bộ code Ruby mà không cần khởi động lại SketchUp.
  # Gõ trong Ruby Console:  AICabinet.reload
  def self.reload
    Bridge::Controller.stop
    Dialog.reset
    original_verbose = $VERBOSE
    $VERBOSE = nil
    Dir.glob(File.join(__dir__, '**', '*.rb')).sort.each { |f| load f }
    Bridge::Controller.start
    puts "AICabinet: đã nạp lại #{AICabinet::VERSION} — cầu nối: #{Bridge::Controller.status_text}"
  ensure
    $VERBOSE = original_verbose
  end

  def self.edit_settings
    prompts = ['Cổng cầu nối', 'Token (SKETCHUP_BRIDGE_TOKEN trong .env)', 'URL giao diện web']
    values = [Settings.port.to_s, Settings.token, Settings.web_url]
    input = UI.inputbox(prompts, values, 'AI Furniture — Cài đặt kết nối')
    return unless input

    errors = Settings.update(port: input[0], token: input[1], web_url: input[2])
    return UI.messagebox(errors.join("\n")) unless errors.empty?

    error = Bridge::Controller.restart
    UI.messagebox(error || "Đã lưu. Cầu nối: #{Bridge::Controller.status_text}")
  end

  def self.toggle_bridge
    if Bridge::Controller.running?
      Bridge::Controller.stop
    else
      error = Bridge::Controller.start
      UI.messagebox(error) if error
    end
  end

  unless file_loaded?(__FILE__)
    menu = UI.menu('Extensions').add_submenu('AI Furniture')
    menu.add_item('Mở giao diện trong SketchUp') { Dialog.show }
    menu.add_item('Mở trong trình duyệt') { UI.openURL(Settings.web_url) }
    menu.add_separator
    menu.add_item('Cài đặt kết nối…') { edit_settings }
    toggle = menu.add_item('Bật / tắt cầu nối') { toggle_bridge }
    menu.set_validation_proc(toggle) { Bridge::Controller.running? ? MF_CHECKED : MF_UNCHECKED }
    menu.add_item('Trạng thái cầu nối') { UI.messagebox("Cầu nối: #{Bridge::Controller.status_text}") }

    toolbar = UI::Toolbar.new('AI Furniture')
    cmd = UI::Command.new('AI Furniture') { Dialog.show }
    cmd.tooltip = 'Tạo nội thất bằng AI'
    cmd.status_bar_text = 'Mở giao diện AI Furniture'
    toolbar.add_item(cmd)
    toolbar.restore

    # Tự bật cầu nối nếu đã có token; chưa có thì im lặng chờ người dùng cài đặt.
    Bridge::Controller.start unless Settings.token.empty?

    file_loaded(__FILE__)
  end
end
