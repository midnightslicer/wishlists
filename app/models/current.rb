class Current < ActiveSupport::CurrentAttributes
  # space: the signed-in person's space (every query is scoped to it).
  attribute :space, :user, :settings
end
