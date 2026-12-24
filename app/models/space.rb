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

  # Everyone in it, by name, with their photos, in one query for the page.
  # Records that point at someone here can take them from it (`introduce`)
  # rather than load them again.
  def people
    @people ||= members_by_name.with_photo.to_a
  end

  # Fills in belongs_to people (`:user`, `:giver`) on loaded records from
  # `people`. Anyone not in it is left to load as usual.
  def introduce(records, *associations)
    by_id = people.index_by(&:id)
    records.each do |record|
      associations.each do |name|
        association = record.association(name)
        person = by_id[record[association.reflection.foreign_key]]
        association.target = person if person
      end
    end
  end

  # How many wishes someone has, and how many have some left to buy.
  ListCount = Data.define(:wishes, :open)

  # For a shopper: every other person's ListCount, by user id. The viewer is
  # never in it (asking is a KeyError), since what's left on your own list
  # says what's been bought.
  def list_counts(viewer:)
    others = users.where.not(id: viewer.id)
    bought = "(SELECT COALESCE(SUM(purchases.quantity), 0) FROM purchases WHERE purchases.wish_id = wishes.id)"
    rows = others.left_joins(:listed_wishes).group("users.id")
                 .pluck("users.id", Arel.sql("COUNT(wishes.id)"), Arel.sql("COALESCE(SUM(wishes.quantity > #{bought}), 0)"))
    rows.to_h { |id, wishes, open| [ id, ListCount.new(wishes:, open:) ] }
  end
end
