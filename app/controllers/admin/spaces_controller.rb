module Admin
  # Every family's space. An admin makes a space and invites its first
  # person (usually as its organizer, who then invites the rest). Admins
  # see who's in a space, never their lists or purchases.
  class SpacesController < BaseController
    before_action :set_space, only: [ :edit, :update, :destroy ]

    def index
      @spaces = Space.left_joins(:users)
                     .select("spaces.*, COUNT(users.id) AS members_count")
                     .group("spaces.id").order(:name)
      @space = Space.new
    end

    def create
      @space = Space.new(space_params)
      if @space.save
        redirect_to new_admin_invitation_path(space_id: @space.id, organizer: 1),
                    notice: "#{@space.name} is ready. Invite its first person; they can invite the rest."
      else
        @spaces = Space.order(:name)
        render :index, status: :unprocessable_content
      end
    end

    def edit
      @members = @space.members_by_name.with_attached_avatar.to_a
      @invitations = @space.invitations.order(created_at: :desc).select(&:pending?)
    end

    def update
      if @space.update(space_params)
        redirect_to edit_admin_space_path(@space), notice: "Saved."
      else
        @members = @space.members_by_name.to_a
        @invitations = []
        render :edit, status: :unprocessable_content
      end
    end

    # Takes every account in it with it, so not your own.
    def destroy
      if @space == current_space
        redirect_to edit_admin_space_path(@space), alert: "That's your own space. Move to another one first? (You can't, so it stays.)"
      else
        @space.destroy
        redirect_to admin_root_path, notice: "#{@space.name} and everyone's lists in it are gone.", status: :see_other
      end
    end

    private

    def set_space
      @space = Space.find(params[:id])
    end

    def space_params
      params.require(:space).permit(:name)
    end
  end
end
