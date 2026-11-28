# GET /wreaths/:version/:id.svg: one person's Christmas wreath (Wreath), for
# avatars in Christmas mode. Drawn from the number alone, so it says nothing
# about anyone; signed in only, like everything else. A wreath never changes
# for a given version, so the browser keeps it for a year.
class WreathsController < ApplicationController
  before_action :authenticate_user!

  def show
    return not_found unless params[:version].to_i == Wreath::VERSION

    expires_in 1.year, public: false, immutable: true
    render plain: Wreath.new(params[:id].to_i).to_svg, content_type: "image/svg+xml"
  end
end
