require "test_helper"

# How many queries the main pages take, however many people, wishes and
# purchases there are. If one goes over, look for a query in a loop, or people
# loaded again that current_space.people already has (Space#introduce).
class QueryCountTest < ActionDispatch::IntegrationTest
  setup do
    @sarah = users(:sarah)
    fill_space
    sign_in @sarah
    get root_path # the first request warms up what's only read once
  end

  test "the main pages stay at a handful of queries" do
    {
      root_path => 7, wishes_path => 6, person_path(users(:member)) => 6, shopping_path => 9,
      account_root_path => 4, shared_list_path(users(:member).share_token) => 5
    }.each do |path, most|
      queries = capture_sql { get path }
      assert_response :success, path
      assert_operator queries.size, :<=, most, "#{path}:\n#{queries.join("\n")}"
    end
  end

  test "a photo and a wreath each take a couple" do
    [ photo_path(@sarah, @sarah.reload.avatar_version), wreath_path(Wreath::VERSION, @sarah.id, format: :svg) ].each do |path|
      queries = capture_sql { get path }
      assert_response :success, path
      assert_operator queries.size, :<=, 3, "#{path}:\n#{queries.join("\n")}"
    end
  end

  private

  # Eight more people with photos and wishes, everyone buying from everyone,
  # and a few gifts already given.
  def fill_space
    more = Array.new(8) { |i| spaces(:smiths).users.create!(display_name: "P#{i}", email: "p#{i}@example.com", password: "password123") }
    everyone = more + [ @sarah, users(:member), users(:admin) ]
    everyone.each_with_index do |person, i|
      person.avatar.attach(io: file_fixture("avatar.png").open, filename: "a.png", content_type: "image/png")
      3.times { |n| person.wishes.create!(name: "Wish #{i}.#{n}", price: "10", quantity: 5) }
    end
    everyone.each_with_index do |buyer, i|
      everyone.without(buyer).each { |owner| Purchase.create!(wish: owner.wishes.last, user: buyer) if (owner.id + i).even? || buyer == @sarah }
    end
    more.first(4).each do |person|
      Gift.create!(user: @sarah, giver: person, name: "Got", price_cents: 100, given_on: Date.current, bought: true)
      Gift.create!(user: person, giver: @sarah, name: "Gave", price_cents: 100, given_on: Date.current, bought: true)
    end
    users(:member).share_list!
  end
end
