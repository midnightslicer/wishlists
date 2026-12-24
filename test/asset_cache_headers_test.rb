require "test_helper"
require Rails.root.join("lib/middleware/asset_cache_headers")

# Digested assets are kept for good; a missing one is never kept.
class AssetCacheHeadersTest < ActiveSupport::TestCase
  SHORT = "public, max-age=3600".freeze
  FOREVER = "public, max-age=31536000, immutable".freeze

  test "a digested asset is kept for good, whole, in part or unchanged" do
    [ 200, 206, 304 ].each { |status| assert_equal FOREVER, cache_control("/assets/application-4b3bd749.css", status) }
    [ "/assets/christmas/pattern-e4293529.svg", "/assets/application-4b3bd749.js.map",
      "/assets/chunk-Q7K2ABCD.digested.js" ].each { |path| assert_equal FOREVER, cache_control(path), path }
  end

  test "an asset without a digest keeps the server's short time" do
    [ "/assets/application.css", "/assets/turbo.min.js", "/assets/some-controller.js" ].each { |path| assert_equal SHORT, cache_control(path), path }
  end

  test "a missing or failing asset is never kept" do
    [ 404, 500, 302 ].each { |status| assert_equal "no-store", cache_control("/assets/application-4b3bd749.css", status) }
  end

  test "everything else is left alone" do
    assert_equal SHORT, cache_control("/icon.png")
    assert_equal SHORT, cache_control("/wishes-4b3bd749.css", 404)
  end

  private

  def cache_control(path, status = 200)
    app = AssetCacheHeaders.new(->(_env) { [ status, { "cache-control" => SHORT }, [] ] })
    app.call(Rack::MockRequest.env_for(path))[1]["cache-control"]
  end
end
