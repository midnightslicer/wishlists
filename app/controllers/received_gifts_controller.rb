# "I got this", on your own list, for gifts from people who don't use the
# app or didn't mark it given. It goes to your archive, with who gave it if you
# care to say. If someone had bought it, nothing here lets on.
class ReceivedGiftsController < ApplicationController
  before_action :authenticate_user!

  # POST /wishes/:wish_id/received. `giver` is blank (not saying), the id of
  # someone in your space, or "name" with `giver_name` typed in.
  def create
    wish = current_user.listed_wishes.find_by(id: params[:wish_id]) or return not_found
    quantity = params[:quantity].presence&.to_i || 1
    return refuse("Pick how many you got.") unless quantity.between?(1, wish.quantity)

    giver = name = nil
    case (choice = params[:giver].to_s)
    when "" then nil
    when "name"
      name = params[:giver_name].to_s.squish.presence or return refuse("Type who gave it to you.")
    else
      giver = current_space.users.where.not(id: current_user.id).find_by(id: choice) or return not_found
    end

    Gift.receive!(wish, quantity:, giver:, giver_name: name)
    redirect_to wishes_path, notice: "Lucky you! #{wish.name} is in your archive.", status: :see_other
  rescue ActiveRecord::RecordInvalid => error
    refuse(error.record.errors.full_messages.to_sentence)
  end

  # DELETE /received_gifts/:id: "Put it back", for one you said you got. One a
  # buyer gave you isn't yours to undo.
  def destroy
    gift = current_user.gifts_received.find_by(id: params[:id], received: true) or return not_found
    gift.put_back!
    redirect_to wishes_path, notice: "#{gift.name} is back on your list.", status: :see_other
  end

  private

  def refuse(message)
    redirect_to wishes_path, alert: message, status: :see_other
  end
end
