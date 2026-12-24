class User < ApplicationRecord
  # Devise, passkeys, two-step verification and sign-in links. No
  # :registerable: accounts come only from setup and invitations.
  include HearthAuth::Authenticatable

  PALETTE = %w[
    #6366f1 #8b5cf6 #ec4899 #f43f5e #ef4444 #f97316 #f59e0b #eab308
    #84cc16 #22c55e #10b981 #14b8a6 #06b6d4 #0ea5e9 #3b82f6 #64748b
    #a8a29e #d97706 #9333ea #0f766e
  ].freeze

  include SmallPhoto

  small_photo :avatar

  # Everyone with their photo, in one query. Only which photo it is: the
  # page needs its address, not the file's record (PhotosController).
  scope :with_photo, -> { eager_load(:avatar_attachment) }

  # The signed-in person, on every request (Devise finds them by the id in
  # the session): with their space and photo, which every page shows, in the
  # same query.
  def self.serialize_from_session(...)
    eager_load(:space, :avatar_attachment).scoping { super }
  end

  belongs_to :space
  # Purchases on this person's wishes go with the wishes (Wish).
  has_many :wishes, dependent: :destroy
  has_many :listed_wishes, -> { listed.in_list_order }, class_name: "Wish", inverse_of: :user
  has_many :purchases, dependent: :delete_all
  # Gifts this person marked as bought by someone else ("Nana bought this").
  has_many :purchases_recorded, class_name: "Purchase", foreign_key: :recorded_by_id,
                                inverse_of: :recorded_by, dependent: :nullify
  # The archive (Gift): what they got, and what they gave.
  has_many :gifts_received, class_name: "Gift", inverse_of: :user, dependent: :delete_all
  has_many :gifts_given, class_name: "Gift", foreign_key: :giver_id, inverse_of: :giver, dependent: :nullify
  has_many :invitations_sent, class_name: "Invitation", foreign_key: :invited_by_id, dependent: :nullify

  validates :display_name, presence: true, length: { maximum: 60 }
  validates :color, format: { with: /\A#[0-9a-fA-F]{6}\z/, message: "must be a 6-digit hex color" }
  validate :birthday_not_in_future

  # The colour picker's "Custom color" box. It has its own name so it can't
  # override the palette swatch (both used to post user[color], and the box,
  # prefilled with the old colour, came last and won). Filled in, it wins.
  attr_accessor :custom_color

  # Nothing's new to someone who just joined (AppVersion).
  before_create { self.last_seen_version ||= AppVersion::CURRENT }

  before_validation :apply_custom_color
  before_validation :normalize_color

  # A colour from the palette nobody in the space is using yet, so new
  # people get a distinct card without having to pick one.
  def self.suggested_color(space = nil)
    taken = space ? space.users.pluck(:color) : []
    (PALETTE - taken).sample || PALETTE.sample
  end

  # Can invite people into their own space. Admins can invite anywhere.
  def can_invite?
    organizer? || admin?
  end

  # Days until their next birthday (0 on the day), or nil without one.
  def days_to_birthday(today = Date.current)
    (next_birthday(today) - today).to_i if birthday
  end

  # Their next birthday, counting today, or nil without one.
  def next_birthday(today = Date.current)
    return unless birthday

    this_year = birthday_in(today.year)
    this_year < today ? birthday_in(today.year + 1) : this_year
  end

  # Sharing your list with anyone who has the link (SharedListsController).
  # The link holds a random secret, never your id, so it can't be changed
  # into someone else's; a new one cancels the old link.
  SHARE_TOKEN = /\A[A-Za-z0-9_-]{22}\z/

  def self.find_by_share_token(token)
    find_by(share_token: token) if token.is_a?(String) && token.match?(SHARE_TOKEN)
  end

  def sharing_list?
    share_token.present?
  end

  def share_list!
    update_column(:share_token, SecureRandom.urlsafe_base64(16))
  end

  def stop_sharing_list!
    update_column(:share_token, nil)
  end

  private

  def birthday_in(year)
    Date.new(year, birthday.month, birthday.day)
  rescue Date::Error # 29 February in a common year
    Date.new(year, 3, 1)
  end

  def apply_custom_color
    self.color = custom_color if custom_color.present?
  end

  def birthday_not_in_future
    errors.add(:birthday, "can't be in the future") if birthday && birthday > Date.current
  end

  def normalize_color
    self.color = color.to_s.strip.downcase.presence || PALETTE.first
    self.color = "##{color}" unless color.start_with?("#")
  end
end
