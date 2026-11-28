# A Christmas wreath for one person, drawn from a seed (their id), so
# everyone has their own and always the same one. Shown round avatars in
# Christmas mode (WreathsController serves it; application.css hangs it on
# .person-avatar::after).
#
# Rings of leaves round a hole the avatar fills, in a green of its own; berry
# clusters, and for some gold baubles or pinecones too; a bow somewhere along
# the bottom in one of a handful of ribbon colours. The greens, counts,
# angles and placements are all picked from continuous ranges, so no two
# seeds come out alike.
#
# The SVG is 100x100: the avatar's disc is radius 32 in the middle (the
# wreath is drawn 1.56 times the avatar's size).
class Wreath
  # Part of the URL: bump it when the drawing changes, so browsers that
  # kept the old picture (cached for a year) ask again.
  VERSION = 1

  LEAF = "M0 -8 C4 -4 4 4 0 8 C-4 4 -4 -4 0 -8 Z".freeze
  # Ribbon, its shadow, the knot. Red is the classic, so it comes up most.
  BOWS = [
    %w[#c1121f #a10e1a #e5383b], %w[#c1121f #a10e1a #e5383b], %w[#c1121f #a10e1a #e5383b],
    %w[#d4a017 #b8860b #f2c94c], %w[#b5179e #8f1279 #e05ac4], %w[#e9ecef #ced4da #ffffff],
    %w[#1d4ed8 #1e3a8a #60a5fa], %w[#7b2cbf #5a189a #9d4edd], %w[#2b9348 #1e6f35 #55a630]
  ].freeze

  def initialize(seed)
    @random = Random.new(seed.to_i * 7919 + 17)
  end

  def to_svg
    shapes = leaves + trimmings + [ bow ]
    %(<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 100 100">#{shapes.join}</svg>\n)
  end

  private

  def between(low, high) = low + @random.rand * (high - low)
  def num(value) = format("%.1f", value)

  # A green of its own: hue from yellow-green to blue-spruce, in four
  # shades of it so the leaves read as layered.
  def greens
    @greens ||= begin
      hue = between(95, 170)
      saturation = between(35, 62)
      lightness = between(24, 34)
      [ -6, 0, 5, 10 ].map { |step| "hsl(#{hue.round}, #{saturation.round}%, #{(lightness + step).round}%)" }
    end
  end

  def leaves
    rings = [ [ 40, @random.rand(20..30), 0 ], [ 37, @random.rand(20..30), 0.5 ], [ 43, @random.rand(16..26), @random.rand ] ]
    rings.flat_map do |radius, count, offset|
      Array.new(count) do |k|
        angle = (k + offset).to_f / count * 2 * Math::PI
        r = radius + between(-1.5, 1.5)
        tilt = angle * 180 / Math::PI + between(15, 65)
        %(<path d="#{LEAF}" fill="#{greens.sample(random: @random)}" transform="translate(#{num(50 + r * Math.cos(angle))} #{num(50 + r * Math.sin(angle))}) rotate(#{tilt.round}) scale(#{format('%.2f', between(0.7, 1.05))})"/>)
      end
    end
  end

  def bow_angle
    @bow_angle ||= 90 + between(-40, 40) # degrees; 90 is straight down
  end

  # Berry clusters round the ring, leaving room for the bow; some wreaths
  # mix in gold baubles or pinecones.
  def trimmings
    extra = [ nil, :bauble, :cone ].sample(random: @random)
    clusters = @random.rand(4..7)
    start = @random.rand
    (0...clusters).flat_map do |k|
      angle = (k.to_f / clusters + start) * 2 * Math::PI
      degrees = angle * 180 / Math::PI
      next [] if ((degrees - bow_angle + 180) % 360 - 180).abs < 32

      x = 50 + 40 * Math.cos(angle)
      y = 50 + 40 * Math.sin(angle)
      case (extra && k.even? ? extra : :berries)
      when :berries then berries(x, y)
      when :bauble then [ %(<circle cx="#{num(x)}" cy="#{num(y)}" r="3.4" fill="#e0b021"/><circle cx="#{num(x - 1)}" cy="#{num(y - 1)}" r="1" fill="#fff3c4"/>) ]
      when :cone then [ pinecone(x, y, degrees + 90) ]
      end
    end
  end

  def berries(x, y)
    [ [ 0, 0 ], [ 3, 1.5 ], [ 0.8, 3.4 ], [ -2.6, 2 ] ].sample(@random.rand(2..3), random: @random).map do |dx, dy|
      bx = x + dx - 1.5
      by = y + dy - 1.5
      %(<circle cx="#{num(bx)}" cy="#{num(by)}" r="2.3" fill="#d62828"/><circle cx="#{num(bx - 0.7)}" cy="#{num(by - 0.7)}" r="0.7" fill="#ff9b9b"/>)
    end
  end

  def pinecone(x, y, rotation)
    %(<g transform="translate(#{num(x)} #{num(y)}) rotate(#{rotation.round})"><ellipse rx="3" ry="4.6" fill="#7a4a23"/>) +
      %(<path d="M-2.6 -1.5 H2.6 M-2.8 1 H2.8 M-2 3.2 H2" stroke="#5a3415" stroke-width="0.8"/></g>)
  end

  def bow
    ribbon, shadow, knot = BOWS.sample(random: @random)
    radians = bow_angle * Math::PI / 180
    %(<g transform="translate(#{num(50 + 40 * Math.cos(radians))} #{num(50 + 40 * Math.sin(radians))}) rotate(#{(bow_angle - 90).round})">) +
      %(<path d="M0 0 C-5 -8 -15 -8 -14 -1 C-13 4 -5 3 0 0 Z" fill="#{ribbon}"/>) +
      %(<path d="M0 0 C5 -8 15 -8 14 -1 C13 4 5 3 0 0 Z" fill="#{ribbon}"/>) +
      %(<path d="M-1 1 L-6 10 L-3 9.5 L-1.5 11 L1 2 Z" fill="#{shadow}"/><path d="M1 1 L6 10 L3 9.5 L1.5 11 L-1 2 Z" fill="#{shadow}"/>) +
      %(<circle r="3" fill="#{knot}"/></g>)
  end
end
