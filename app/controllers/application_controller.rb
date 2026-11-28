class ApplicationController < ActionController::Base
  # The oldest browsers the app works in: color-mix() (Safari 16.2, Chrome
  # 111, Firefox 113), :has() (Firefox 121) and canvas roundRect (Safari 16).
  # Rails's :modern (Safari 17.2+) shut out every iPhone 8/X and older iPad,
  # which can't go past iOS 16, often the grandparents' devices. Popovers
  # (Safari 17, Firefox 125) degrade to an open box (application.css).
  SUPPORTED_BROWSERS = { safari: 16.4, chrome: 111, firefox: 121, opera: 97, ie: false }.freeze
  allow_browser versions: SUPPORTED_BROWSERS

  before_action :require_setup
  before_action :set_current_context

  helper_method :current_space, :app_name

  private

  # First-run gate: until the first account exists, every page leads to the
  # setup wizard.
  def require_setup
    redirect_to setup_path unless User.exists?
  rescue ActiveRecord::NoDatabaseError, ActiveRecord::ConnectionNotEstablished, ActiveRecord::StatementInvalid
    redirect_to setup_path
  end

  # Everyone is in exactly one space, and every page works inside it.
  def set_current_context
    Current.user = current_user
    Current.space = current_user&.space
  end

  def current_space
    Current.space
  end

  def app_name
    AppSettings.app_name
  end

  # Not there, or not yours to see: the 404 page (public/404.html) for a
  # browser, a bare 404 for anything else (fetch, Turbo Stream, JSON).
  # Someone in another space gets this too, never a 403, so a space can't
  # be probed for who's in it.
  def not_found
    if request.format == :html # not html?, which a Turbo Stream request also passes
      render file: Rails.public_path.join("404.html"), status: :not_found, layout: false, content_type: "text/html"
    else
      head :not_found
    end
  end

  def require_admin!
    head :forbidden unless current_user&.admin?
  end

  # Passkey ceremonies: the relying party is whatever origin the person is
  # actually on, which is also what their browser will bind the passkey to.
  def relying_party
    WebAuthn::RelyingParty.new(id: request.host, origin: request.base_url, name: app_name)
  end

  # Ceremony state lives in the session for a few minutes: the challenge the
  # browser must sign, plus anything else the ceremony needs.
  CEREMONY_TTL = 5.minutes

  def start_ceremony(key, **data)
    challenge = WebAuthn::RelyingParty.challenge
    session[key] = data.transform_keys(&:to_s).merge("challenge" => challenge, "at" => Time.current.to_i)
    challenge
  end

  def finish_ceremony(key)
    state = session.delete(key)
    raise WebAuthn::Error, "passkey request expired; please try again" unless state.is_a?(Hash) &&
      Time.at(state["at"].to_i) > CEREMONY_TTL.ago
    state
  end

  # The credential arrives either as a JSON body field or, from a regular
  # form post, as a JSON string in a hidden field.
  def credential_param(key = :credential)
    value = params[key]
    credential =
      if value.is_a?(String) then JSON.parse(value)
      elsif value.respond_to?(:to_unsafe_h) then value.to_unsafe_h
      end
    raise WebAuthn::Error, "missing passkey response" unless credential.is_a?(Hash)

    credential
  rescue JSON::ParserError
    raise WebAuthn::Error, "malformed passkey response"
  end

  def render_json_error(message, status: :unprocessable_content)
    render json: { error: message }, status: status
  end

  def rate_limited_json
    render_json_error("Too many attempts. Wait a minute and try again.", status: :too_many_requests)
  end
end
