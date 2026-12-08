# frozen_string_literal: true

require_relative '../settings'

module AICabinet
  # Cửa sổ trong SketchUp hiển thị chính giao diện web (chạy trong Docker).
  # Không có callback JS↔Ruby: UI chỉ nói chuyện với backend, backend điều
  # khiển SketchUp qua cầu nối TCP.
  module Dialog
    module_function

    def show
      @dialog = create unless @dialog&.visible?
      @dialog.set_url(Settings.web_url)
      @dialog.show
      @dialog.bring_to_front
    end

    def reset
      @dialog&.close
      @dialog = nil
    end

    def create
      UI::HtmlDialog.new(
        dialog_title: 'AI Furniture',
        preferences_key: 'AICabinet.dialog',
        scrollable: true,
        resizable: true,
        width: 1100,
        height: 820,
        style: UI::HtmlDialog::STYLE_DIALOG
      )
    end
  end
end
