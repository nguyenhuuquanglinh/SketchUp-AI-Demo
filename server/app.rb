# frozen_string_literal: true

require 'sinatra/base'
require 'json'
require 'dotenv/load'
require_relative 'lib/design_service'

module AIFurnitureServer
  # Backend trung gian: giữ thông tin đăng nhập Claude, UI trong SketchUp gọi qua HTTP.
  #
  #   POST /api/design   { "prompt": "...", "current_spec": {...} | null }
  #   POST /api/validate { "spec": {...} }           (không gọi AI)
  #   GET  /api/defaults                          (spec mặc định theo loại)
  #   GET  /api/health
  class App < Sinatra::Base
    configure do
      set :port, ENV.fetch('PORT', 4567).to_i
      set :bind, ENV.fetch('BIND', '127.0.0.1')
      set :show_exceptions, false
      # HtmlDialog nạp file:// nên Origin là "null"; dev server Vite chạy ở localhost:5173.
      set :allowed_origins, ENV.fetch('ALLOWED_ORIGINS', 'null,http://localhost:5173').split(',')
    end

    before do
      content_type :json
      origin = request.env['HTTP_ORIGIN']
      if origin && settings.allowed_origins.include?(origin)
        headers 'Access-Control-Allow-Origin' => origin,
                'Access-Control-Allow-Methods' => 'GET, POST, OPTIONS',
                'Access-Control-Allow-Headers' => 'Content-Type'
      end
    end

    options('*') { 204 }

    get '/api/health' do
      JSON.generate(ok: true, model: ENV.fetch('CLAUDE_MODEL', 'claude-opus-5-5'))
    end

    get '/api/defaults' do
      JSON.generate(AICabinet::Core::FurnitureFactory.defaults)
    end

    post '/api/design' do
      body = parse_body
      result = design_service.call(prompt: body['prompt'], current_spec: body['current_spec'])
      status(result[:ok] ? 200 : 422)
      JSON.generate(result)
    rescue DesignService::Error => e
      status 502
      JSON.generate(ok: false, errors: [e.message])
    end

    post '/api/validate' do
      result = AICabinet::Core::FurnitureFactory.build(parse_body['spec'])
      JSON.generate(ok: result.ok?, errors: result.errors, spec: result.spec,
                    panels: result.panels.map(&:to_h), bounds_mm: result.bounds)
    end

    error JSON::ParserError do
      status 400
      JSON.generate(ok: false, errors: ['Body không phải JSON hợp lệ'])
    end

    private

    def parse_body
      JSON.parse(request.body.read)
    end

    def design_service
      @@design_service ||= DesignService.new # rubocop:disable Style/ClassVars
    end

    run! if app_file == $PROGRAM_NAME
  end
end
