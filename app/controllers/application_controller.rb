class ApplicationController < ActionController::Base
  # The oldest browsers the app works in: color-mix() (Safari 16.2, Chrome
  # 111, Firefox 113), :has() (Firefox 121) and canvas roundRect (Safari 16).
  # Rails's :modern (Safari 17.2+) shut out every iPhone 8/X and older iPad,
  # which can't go past iOS 16, often the grandparents' devices. Popovers
  # (Safari 17, Firefox 125) degrade to an open box (application.css).
  SUPPORTED_BROWSERS = { safari: 16.4, chrome: 111, firefox: 121, opera: 97, ie: false }.freeze
  allow_browser versions: SUPPORTED_BROWSERS

  # Until the first account exists, every page leads to /setup.
  include HearthAuth::SetupGate

  before_action :set_current_context

  helper_method :current_space, :app_name

  private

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
end
