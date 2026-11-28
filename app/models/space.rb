# One family's wishlists. Everyone belongs to exactly one space and only
# ever sees the people, lists and purchases in it; an admin can make more
# spaces for other families (Admin > Spaces).
class Space < ApplicationRecord
  has_many :users, dependent: :destroy
  has_many :invitations, dependent: :delete_all
  has_many :wishes, through: :users

  validates :name, presence: true, length: { maximum: 80 }

  normalizes :name, with: ->(name) { name.strip }

  def members_by_name
    users.order(:display_name)
  end

  # For a shopper: how many wishes each other person has with some left to
  # buy, by user id. Never call it to show anyone their own list's state.
  def open_wish_counts(viewer:)
    listed = Wish.listed.where(user_id: users.where.not(id: viewer.id).select(:id))
    bought = Purchase.joins(:wish).merge(listed).group(:wish_id).sum(:quantity)
    counts = Hash.new(0)
    listed.pluck(:id, :user_id, :quantity).each do |id, user_id, quantity|
      counts[user_id] += 1 if bought.fetch(id, 0) < quantity
    end
    counts
  end
end
