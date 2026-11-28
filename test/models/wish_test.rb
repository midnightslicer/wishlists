require "test_helper"

class WishTest < ActiveSupport::TestCase
  def wish(**attrs) = Wish.new(user: users(:sarah), name: "Kite", price: "10", **attrs)

  test "prices are read the way people type them" do
    { "25" => 2500, "$24.99" => 2499, "1,249.5" => 124_950, " 0.99 " => 99, ".5" => 50, "0" => 0 }.each do |typed, cents|
      assert_equal cents, wish(price: typed).tap(&:validate).price_cents, typed
    end
  end

  test "a price that isn't a number is an error, not zero" do
    [ "twenty", "12.345", "-5", "1e3" ].each do |typed|
      record = wish(price: typed)
      assert_not record.valid?, typed
      assert record.errors.include?(:price) || record.errors.include?(:price_cents), typed
    end
  end

  test "name and price are required; quantity defaults to one; link is optional but must be a web address" do
    assert_not Wish.new(user: users(:sarah)).valid?
    record = wish(quantity: "")
    assert record.valid?
    assert_equal 1, record.quantity
    assert_nil record.link
    assert_not wish(link: "javascript:alert(1)").valid?
    assert_not wish(link: "ftp://example.com/x").valid?
    assert wish(link: "https://shop.example.com/kite?id=1").valid?
    assert_not wish(quantity: 0).valid?
  end

  test "changing what's asked for is stamped; other saves aren't" do
    socks = wishes(:socks)
    socks.touch
    assert_nil socks.changed_at
    socks.update!(quantity: 4)
    assert socks.changed_at
  end

  test "a link typed without https:// gets it" do
    { "amazon.com/kite" => "https://amazon.com/kite", " www.example.com " => "https://www.example.com",
      "example.com:8080/x" => "https://example.com:8080/x", "//example.com/x" => "https://example.com/x",
      "http://example.com" => "http://example.com", "HTTPS://example.com" => "HTTPS://example.com" }.each do |typed, saved|
      record = wish(link: typed)
      assert_equal saved, record.link, typed
      assert record.valid?, typed
    end
    assert_nil wish(link: "  ").link
    assert_not wish(link: "javascript:alert(1)").valid?
    assert_not wish(link: "not a link").valid?
  end

  test "a link has to look like one" do
    [ "hello", "https://hello", "hello.", "localhost:3000", "example.c0m", "1.2.3.4", "-x.com" ].each do |typed|
      assert_not wish(link: typed).valid?, typed
    end
    [ "shop.example.co.uk/kite?id=1", "xn--bcher-kva.de", "my-shop.example.com" ].each do |typed|
      assert wish(link: typed).valid?, typed
    end
  end

  test "the link's site, for showing" do
    assert_equal "example.com", wishes(:slippers).link_host
  end

  test "new wishes go at the end; arrange puts them in the owner's order" do
    member = users(:member)
    kite = member.wishes.create!(name: "Kite", price: "20")
    assert_equal [ wishes(:slippers), wishes(:socks), kite ], member.listed_wishes.to_a

    # Someone else's id is ignored; one left out keeps its place after.
    Wish.arrange(member, [ kite.id, wishes(:olivias_book).id, wishes(:slippers).id ])
    assert_equal [ kite, wishes(:slippers), wishes(:socks) ], member.reload.listed_wishes.to_a
    assert_equal 0, wishes(:olivias_book).reload.position
    assert_nil wishes(:slippers).reload.changed_at, "reordering isn't a change buyers are told about"
  end
end
