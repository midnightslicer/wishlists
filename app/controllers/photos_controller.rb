# GET /photos/:user_id/:version: someone's profile photo, for people in their
# space (and admins, who see every space's people). Anyone else gets a 404.
# The address changes with the photo (SmallPhoto's avatar_version), so the
# browser keeps it for a year without asking again. Private: Cloudflare and
# other shared caches never keep it.
class PhotosController < ApplicationController
  before_action :authenticate_user!

  def show
    people = current_user.admin? ? User : current_space.users
    person = people.eager_load(avatar_attachment: :blob).find_by(id: params[:user_id])
    return not_found unless person&.avatar_version == params[:version]

    expires_in 1.year, public: false, immutable: true
    return unless stale?(etag: params[:version])

    blob = person.avatar.blob
    send_data blob.download, type: blob.content_type_for_serving, disposition: :inline
  rescue ActiveStorage::FileNotFoundError # a backup restored without it
    no_store
    not_found
  end
end
