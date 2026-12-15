require "test_helper"

class TrackingTest < ActiveSupport::TestCase
  test "carrier numbers become the carrier's tracking page" do
    ups = Tracking.new(Tracking.normalize(" 1z999aa1 0123456784 "))
    assert_equal "1Z999AA10123456784", ups.text
    assert_equal "UPS 1Z999AA10123456784", ups.label
    assert_equal "https://www.ups.com/track?tracknum=1Z999AA10123456784", ups.url

    usps = Tracking.new(Tracking.normalize("9400 1000 0000 0000 0000 00"))
    assert_equal "USPS", usps.carrier.name
    assert_match %r{\Ahttps://tools\.usps\.com/.*tLabels=9400100000000000000000\z}, usps.url

    assert_equal "FedEx", Tracking.new("123456789012").carrier.name
  end

  test "a number we don't know is kept as typed, without a link" do
    other = Tracking.new(Tracking.normalize("tba-123 456"))
    assert_equal "TBA123456", other.label
    assert_nil other.url
    assert_nil other.problem
  end

  test "links keep what was pasted, and get https:// when it's left off" do
    assert_equal "https://track.example.com/abc?x=1", Tracking.normalize("track.example.com/abc?x=1")
    link = Tracking.new("https://www.ups.com/track?tracknum=1Z")
    assert link.link?
    assert_equal "ups.com", link.label
    assert_equal "https://www.ups.com/track?tracknum=1Z", link.url
  end

  test "only web links" do
    assert_match(/http/, Tracking.new("javascript:alert(1)").problem)
    assert_match(/http/, Tracking.new("ftp://example.com/x").problem)
    assert_match(/web address/, Tracking.new("https://nope/x").problem)
    assert_match(/too long/, Tracking.new("1" * 61).problem)
  end
end
