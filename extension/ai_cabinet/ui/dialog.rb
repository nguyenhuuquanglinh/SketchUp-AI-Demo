# frozen_string_literal: true

require 'json'
require_relative '../core/furniture_factory'
require_relative '../sketchup/furniture_builder'

module AICabinet
  # Cửa sổ HtmlDialog chứa UI React (build sẵn trong ai_cabinet/html/).
  #
  # Giao tiếp JS → Ruby:  window.sketchup.<callback>(chuỗi JSON)
  # Giao tiếp Ruby → JS:  window.AICabinetBridge.receive(<object JSON>)
  #
  # Chế độ dev: tạo file ai_cabinet/.dev_url chứa URL của Vite dev server
  # (vd http://localhost:5173) để có hot reload thay vì đọc html/index.html.
  class Dialog
    PREF_KEY = 'AICabinet'
    DEFAULT_BACKEND = 'http://localhost:4567'

    def self.instance
      @instance ||= new
    end

    def show
      @dialog = create_dialog unless @dialog&.visible?
      @dialog.show
      @dialog.bring_to_front
    end

    private

    def create_dialog
      dialog = UI::HtmlDialog.new(
        dialog_title: 'AI Furniture',
        preferences_key: "#{PREF_KEY}.dialog",
        scrollable: true,
        resizable: true,
        width: 460,
        height: 820,
        style: UI::HtmlDialog::STYLE_DIALOG
      )
      dev_url = read_dev_url
      if dev_url
        dialog.set_url(dev_url)
      else
        dialog.set_file(File.join(__dir__, '..', 'html', 'index.html'))
      end
      register_callbacks(dialog)
      dialog
    end

    def read_dev_url
      path = File.join(__dir__, '..', '.dev_url')
      return nil unless File.exist?(path)

      url = File.read(path).strip
      url.empty? ? nil : url
    end

    def register_callbacks(dialog)
      dialog.add_action_callback('ready') do |_ctx|
        send_to_js(dialog, 'config', config_payload)
      end

      dialog.add_action_callback('preview') do |_ctx, spec_json|
        handle_json(dialog, 'preview', spec_json) do |spec|
          result = Core::FurnitureFactory.build(spec)
          { ok: result.ok?, errors: result.errors, spec: result.spec,
            panels: result.panels.map(&:to_h), bounds_mm: result.bounds }
        end
      end

      dialog.add_action_callback('build') do |_ctx, spec_json|
        handle_json(dialog, 'build', spec_json) do |spec|
          SketchupBridge::FurnitureBuilder.new(Sketchup.active_model).build(spec)
        end
      end

      dialog.add_action_callback('set_backend_url') do |_ctx, url|
        Sketchup.write_default(PREF_KEY, 'backend_url', url.to_s)
        send_to_js(dialog, 'config', config_payload)
      end
    end

    def handle_json(dialog, event, json)
      spec = JSON.parse(json.to_s)
      send_to_js(dialog, event, yield(spec))
    rescue JSON::ParserError => e
      send_to_js(dialog, event, ok: false, errors: ["JSON không hợp lệ: #{e.message}"])
    rescue StandardError => e
      send_to_js(dialog, event, ok: false, errors: ["Lỗi: #{e.message}"])
    end

    def config_payload
      {
        version: AICabinet::VERSION,
        sketchup_version: Sketchup.version,
        backend_url: Sketchup.read_default(PREF_KEY, 'backend_url', DEFAULT_BACKEND),
        defaults: Core::FurnitureFactory.defaults
      }
    end

    def send_to_js(dialog, event, payload)
      message = JSON.generate(event: event, payload: payload)
      dialog.execute_script("window.AICabinetBridge && window.AICabinetBridge.receive(#{message})")
    end
  end
end
