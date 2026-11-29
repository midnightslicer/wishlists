# Someone's list for anyone with its link, signed in or not: view-only, and
# like the owner's own page it never looks at purchases, so it can't give
# away what's been bought. The link is a secret (User#share_token), not an
# id; a wrong or cancelled one is a plain 404.
class SharedListsController < ApplicationController
  def show
    @person = User.find_by_share_token(params[:token]) or return not_found
    @wishes = @person.listed_wishes.to_a

    # Keep the secret link out of search engines and out of the Referer
    # sent to shops when someone follows a wish's link.
    response.headers["X-Robots-Tag"] = "noindex, nofollow"
    response.headers["Referrer-Policy"] = "no-referrer"
  end
end
