require "test_helper"

class WreathTest < ActiveSupport::TestCase
  test "everyone's wreath is their own, and always the same" do
    wreaths = (1..200).map { |id| Wreath.new(id).to_svg }
    assert_equal wreaths.size, wreaths.uniq.size
    assert_equal Wreath.new(7).to_svg, Wreath.new(7).to_svg
  end

  test "it's a well-formed SVG of leaves and a bow" do
    svg = Nokogiri::XML(Wreath.new(42).to_svg) { |config| config.strict }
    assert_equal "svg", svg.root.name
    assert_operator svg.css("path").size, :>, 50
    assert_empty svg.css("script")
  end
end
