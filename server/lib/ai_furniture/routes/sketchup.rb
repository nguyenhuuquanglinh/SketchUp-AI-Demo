# frozen_string_literal: true

module AIFurniture
  module Routes
    # Chuyển lệnh sang cầu nối trong SketchUp.
    module Sketchup
      def self.registered(app)
        app.get '/api/v1/sketchup/status' do
          ping = sketchup('ping', {}, read_timeout: Helpers::STATUS_TIMEOUT)
          info = sketchup('model_info', {}, read_timeout: Helpers::STATUS_TIMEOUT)
          json(ok: true, connected: true, version: ping['version'],
               sketchup_version: ping['sketchup_version'], model: info)
        end

        app.post '/api/v1/sketchup/build' do
          result = spec_for_request!(require_param('spec', Hash), json_body['design_id'])
          json(sketchup('build_furniture', { 'spec' => result.spec }).merge('ok' => true))
        end

        app.get '/api/v1/sketchup/furniture' do
          json(sketchup('list_furniture').merge('ok' => true))
        end

        app.delete '/api/v1/sketchup/furniture/:id' do
          error_json(400, 'id phải là số') unless params['id'].match?(/\A\d+\z/)
          json(sketchup('delete_furniture', { 'persistent_id' => params['id'].to_i }).merge('ok' => true))
        end
      end
    end
  end
end
