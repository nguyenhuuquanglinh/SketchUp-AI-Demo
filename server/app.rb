# frozen_string_literal: true

require 'sinatra/base'
require 'json'
require_relative 'lib/ai_furniture/core'
require_relative 'lib/ai_furniture/config'
require_relative 'lib/ai_furniture/helpers'
require_relative 'lib/ai_furniture/services/sketchup_client'
require_relative 'lib/ai_furniture/services/design_service'
require_relative 'lib/ai_furniture/services/design_options_service'
require_relative 'lib/ai_furniture/services/view_review_service'
require_relative 'lib/ai_furniture/services/rate_limiter'
require_relative 'lib/ai_furniture/services/cut_list_export'
require_relative 'lib/ai_furniture/services/workshop_profile'
require_relative 'lib/ai_furniture/drawing/geometry'
require_relative 'lib/ai_furniture/drawing/dimensions'
require_relative 'lib/ai_furniture/drawing/text_metrics'
require_relative 'lib/ai_furniture/drawing/labels'
require_relative 'lib/ai_furniture/drawing/layout'
require_relative 'lib/ai_furniture/drawing/pdf_renderer'
require_relative 'lib/ai_furniture/db'
require_relative 'lib/ai_furniture/repositories/design_repository'
require_relative 'lib/ai_furniture/repositories/workshop_repository'
require_relative 'lib/ai_furniture/validators/workshop_validator'
require_relative 'lib/ai_furniture/routes/core'
require_relative 'lib/ai_furniture/routes/design'
require_relative 'lib/ai_furniture/routes/sketchup'
require_relative 'lib/ai_furniture/routes/designs'
require_relative 'lib/ai_furniture/routes/workshops'
require_relative 'lib/ai_furniture/routes/cut_list'
require_relative 'lib/ai_furniture/routes/drawing'

module AIFurniture
  # Backend: UI web (qua proxy của Vite) → API này → Claude / PostgreSQL / SketchUp.
  # Danh sách route: xem lib/ai_furniture/routes/*.rb.
  class App < Sinatra::Base
    configure do
      set :show_exceptions, false
      # Mặc định Sinatra chỉ "drop_session" khi Origin lạ (API không có session → vẫn cho qua).
      # :deny trả 403 cho request có Origin khác Host (UI đi qua proxy Vite giữ Host = Origin).
      set :protection, reaction: :deny
      set :raise_errors, false
      set :sketchup_client, Services::SketchupClient.new(
        host: Config.sketchup_host, port: Config.sketchup_port, token: Config.bridge_token
      )
      set :design_service, Services::DesignService.new(model: Config.claude_model, effort: Config.claude_effort)
      set :design_options_service,
          Services::DesignOptionsService.new(model: Config.claude_model, effort: Config.claude_effort)
      set :view_review_service, Services::ViewReviewService.new(model: Config.claude_model, effort: Config.claude_effort)
      set :review_limiter, Services::RateLimiter.new(interval: Routes::Sketchup::REVIEW_INTERVAL)
    end

    helpers Helpers

    before { content_type :json }

    register Routes::Core
    register Routes::Design
    register Routes::Sketchup
    register Routes::Designs
    register Routes::Workshops
    register Routes::CutList
    register Routes::Drawing

    helpers do
      def db_status
        DB.healthy? ? { connected: true } : { connected: false, message: 'Không kết nối được PostgreSQL' }
      end
    end

    error Helpers::BadRequest do
      halt 400, JSON.generate(ok: false, errors: [env['sinatra.error'].message])
    end

    # Giữ nội dung của error_json(404, ...); chỉ đường dẫn không tồn tại mới dùng thông báo mặc định.
    not_found do
      next body unless body.nil? || Array(body).join.empty?

      JSON.generate(ok: false, errors: ['Không có đường dẫn này'])
    end

    error Repositories::WorkshopRepository::NoActiveWorkshop do
      halt 409, JSON.generate(ok: false, errors: [env['sinatra.error'].message])
    end

    error do
      JSON.generate(ok: false, errors: ["Lỗi máy chủ: #{env['sinatra.error'].message}"])
    end
  end
end
