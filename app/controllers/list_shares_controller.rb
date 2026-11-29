# Your list's share link, on My list: turn it on (or make a new one, which
# cancels the old), or stop sharing. See SharedListsController.
class ListSharesController < ApplicationController
  before_action :authenticate_user!

  def create
    new_link = current_user.sharing_list?
    current_user.share_list!
    redirect_to wishes_path, notice: new_link ? "Made a new link. The old one doesn't work any more." : "Anyone with the link can see your list now."
  end

  def destroy
    current_user.stop_sharing_list!
    redirect_to wishes_path, notice: "Your list isn't shared any more. The link doesn't work now.", status: :see_other
  end
end
