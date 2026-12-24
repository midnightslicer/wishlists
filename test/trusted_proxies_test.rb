require "test_helper"

# Who a request is from (rate limits count by it), with the proxies
# config/deploy.yml trusts: Cloudflare, then kamal-proxy and Thruster on
# private addresses. Each adds the address that connected to it at the end of
# X-Forwarded-For.
class TrustedProxiesTest < ActiveSupport::TestCase
  VISITOR = "203.0.113.7".freeze
  KAMAL_PROXY = "172.18.0.2".freeze

  test "through Cloudflare, it's the visitor" do
    [ "173.245.48.10", "104.16.5.5", "2606:4700::1111" ].each do |edge|
      assert_equal VISITOR, remote_ip("#{VISITOR}, #{edge}, #{KAMAL_PROXY}"), edge
    end
    assert_equal "2001:db8::7", remote_ip("2001:db8::7, 2606:4700::1111, #{KAMAL_PROXY}")
  end

  test "through Cloudflare, a made-up address in front is ignored" do
    assert_equal VISITOR, remote_ip("1.2.3.4, #{VISITOR}, 104.16.5.5, #{KAMAL_PROXY}")
  end

  test "straight to the server, it's whoever connected, whatever they claim" do
    assert_equal VISITOR, remote_ip("#{VISITOR}, #{KAMAL_PROXY}")
    assert_equal VISITOR, remote_ip("1.2.3.4, #{VISITOR}, #{KAMAL_PROXY}")
    assert_equal VISITOR, remote_ip("1.2.3.4, 104.16.5.5, #{VISITOR}, #{KAMAL_PROXY}")
  end

  test "kamal-proxy is told to pass the address on" do
    assert_equal true, deploy.dig("proxy", "forward_headers")
  end

  private

  def deploy
    @deploy ||= begin
      env = Hash.new { |_, key| key.downcase }
      source = Rails.root.join("config/deploy.yml").read.gsub("ENV.fetch", "env.fetch_or")
      env.define_singleton_method(:fetch_or) { |key, default = key.downcase| default }
      YAML.safe_load(ERB.new(source).result_with_hash(env:))
    end
  end

  # As config/environments/production.rb reads it.
  def proxies
    ranges = deploy.dig("env", "clear", "TRUSTED_PROXIES").split(",").map { |range| IPAddr.new(range.strip) }
    ActionDispatch::RemoteIp::TRUSTED_PROXIES + ranges
  end

  # Thruster runs beside Puma, so the connection itself is from this machine.
  def remote_ip(forwarded_for)
    ip = nil
    app = ActionDispatch::RemoteIp.new(->(env) { ip = env["action_dispatch.remote_ip"].to_s; [ 200, {}, [] ] }, true, proxies)
    app.call(Rack::MockRequest.env_for("/", "REMOTE_ADDR" => "127.0.0.1", "HTTP_X_FORWARDED_FOR" => forwarded_for))
    ip
  end
end
