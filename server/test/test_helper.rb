# frozen_string_literal: true

ENV['RACK_ENV'] = 'test'

require 'minitest/autorun'
require 'rack/test'
require 'json'
require_relative '../app'

# Đồ giả dùng chung cho test route.
module TestDoubles
  class FakeSketchupClient
    attr_reader :calls
    attr_accessor :error

    def initialize(responses = {})
      @responses = responses
      @calls = []
      @error = nil
    end

    def call(command, params = {}, **opts)
      @calls << (opts.empty? ? [command, params] : [command, params, opts])
      raise @error if @error

      @responses.fetch(command) { {} }
    end
  end

  class FakeDesignService
    attr_reader :calls

    def initialize(result)
      @result = result
      @calls = []
    end

    def call(prompt:, current_spec: nil, workshop: nil)
      @calls << { prompt: prompt, current_spec: current_spec, workshop: workshop }
      @result
    end
  end

  # ViewReviewService giả: result là Hash trả về, hoặc Exception để raise.
  class FakeViewReviewService
    attr_reader :calls
    attr_accessor :configured

    def initialize(result, configured: true)
      @result = result
      @configured = configured
      @calls = []
    end

    def configured?
      @configured
    end

    def call(image_png:, current_spec:, note: nil, workshop: nil)
      @calls << { image_png: image_png, current_spec: current_spec, note: note, workshop: workshop }
      raise @result if @result.is_a?(Exception)

      @result
    end
  end

  class FakeDesignOptionsService
    attr_reader :calls

    def initialize(result)
      @result = result
      @calls = []
    end

    def call(prompt:, room:, workshop:)
      @calls << { prompt: prompt, room: room, workshop: workshop }
      @result
    end
  end
end

module RouteTestHelpers
  include Rack::Test::Methods

  def app
    AIFurniture::App
  end

  def json
    JSON.parse(last_response.body)
  end

  def post_json(path, body)
    post path, body.is_a?(String) ? body : JSON.generate(body), 'CONTENT_TYPE' => 'application/json'
  end

  def patch_json(path, body)
    patch path, JSON.generate(body), 'CONTENT_TYPE' => 'application/json'
  end

  def use_sketchup(client)
    AIFurniture::App.set :sketchup_client, client
  end

  def use_design_service(service)
    AIFurniture::App.set :design_service, service
  end

  def use_design_options_service(service)
    AIFurniture::App.set :design_options_service, service
  end

  def use_view_review_service(service)
    AIFurniture::App.set :view_review_service, service
  end

  def use_review_limiter(limiter)
    AIFurniture::App.set :review_limiter, limiter
  end
end
