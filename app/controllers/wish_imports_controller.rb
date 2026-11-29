# My list > Import: add wishes from a spreadsheet saved as CSV (WishImport).
# Only ever into your own list.
class WishImportsController < ApplicationController
  before_action :authenticate_user!

  def new
  end

  def create
    @import = WishImport.new(current_user, params[:file])
    if @import.save
      redirect_to wishes_path, notice: "Added #{helpers.pluralize(@import.wishes.size, 'wish', plural: 'wishes')} to your list."
    else
      render :new, status: :unprocessable_content
    end
  end
end
