# frozen_string_literal: true

module AIFurniture
  module Routes
    # /health, /catalog, /preview — không cần SketchUp.
    module Core
      def self.registered(app)
        app.get '/api/v1/health' do
          sketchup_status =
            begin
              ping = settings.sketchup_client.call('ping', {}, read_timeout: Helpers::STATUS_TIMEOUT)
              { connected: true, version: ping['version'], sketchup_version: ping['sketchup_version'] }
            rescue Services::SketchupClient::Unavailable
              { connected: false, message: Helpers::SKETCHUP_UNAVAILABLE }
            rescue Services::SketchupClient::Unauthorized
              { connected: false, message: Helpers::SKETCHUP_UNAUTHORIZED }
            end
          json(ok: true, sketchup: sketchup_status, db: db_status)
        end

        app.get '/api/v1/catalog' do
          json(types: AICabinet::Core::Catalog.entries)
        end

        app.post '/api/v1/preview' do
          result = spec_for_request!(require_param('spec', Hash), json_body['design_id'])
          json(ok: true, spec: result.spec, panels: result.panels.map(&:to_h), bounds_mm: result.bounds,
               cut_list: AICabinet::Core::CutList.call(result.spec, result.panels),
               hardware: AICabinet::Core::Hardware.call(result.spec, result.panels),
               notes: result.spec['notes'])
        end
      end
    end
  end
end
