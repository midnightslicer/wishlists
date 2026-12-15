# What a buyer typed in to follow a gift's delivery: a link they pasted
# ("https://www.ups.com/track?..."), or a number. Numbers from carriers we
# can recognise get a link to the carrier's tracking page; anything else is
# shown as typed, to copy.
#
#   Tracking.new("1Z999AA10123456784").url     # => "https://www.ups.com/track?tracknum=1Z999AA10123456784"
#   Tracking.new("1Z999AA10123456784").label   # => "UPS 1Z999AA10123456784"
#   Tracking.new("amazon.com/progress-tracker/x").label # => "amazon.com"
class Tracking
  Carrier = Data.define(:name, :pattern, :url)

  # Only patterns that can't be mistaken for another carrier's.
  CARRIERS = [
    Carrier.new(name: "UPS", pattern: /\A1Z[0-9A-Z]{16}\z/, url: "https://www.ups.com/track?tracknum=%s"),
    Carrier.new(name: "USPS", pattern: /\A(?:9[1-5]\d{18,24}|[A-Z]{2}\d{9}US)\z/,
                url: "https://tools.usps.com/go/TrackConfirmAction?tLabels=%s"),
    Carrier.new(name: "FedEx", pattern: /\A(?:\d{12}|\d{15})\z/, url: "https://www.fedex.com/fedextrack/?trknbr=%s")
  ].freeze

  # A link has a scheme ("https:") or starts with a site ("ups.com/...").
  LINKISH = %r{\A(?:[a-z][a-z0-9+.\-]*:|[^\s/]+\.[a-z]{2,}(?:[/?#]|\z))}i

  # How it's stored: a link as given (https:// added when left off), a
  # number without the spaces people paste with it, upper case.
  def self.normalize(text)
    text = text.to_s.strip.presence or return nil
    if text.match?(LINKISH)
      text.match?(/\A[a-z][a-z0-9+.\-]*:/i) ? text : "https://#{text.delete_prefix("//")}"
    else
      text.gsub(/[\s-]+/, "").upcase
    end
  end

  attr_reader :text

  def initialize(text)
    @text = text.to_s
  end

  def link?
    text.match?(%r{\Ahttps?://}i)
  end

  # Why it can't be saved, or nil.
  def problem
    if text.length > 2000
      "is too long"
    elsif text.match?(/\A[a-z][a-z0-9+.\-]*:/i)
      uri = URI.parse(text)
      if !%w[http https].include?(uri.scheme&.downcase)
        "link must start with http:// or https://"
      elsif !Wish::WEB_HOST.match?(uri.host.to_s)
        "link doesn't look like a web address"
      end
    elsif text.length > 60
      "number is too long (paste a link instead?)"
    end
  rescue URI::InvalidURIError
    "isn't a link we can open"
  end

  def carrier
    CARRIERS.find { |carrier| carrier.pattern.match?(text) } unless link?
  end

  # Where to follow it, or nil for a number we don't recognise.
  def url
    if link? then text
    elsif carrier then format(carrier.url, ERB::Util.url_encode(text))
    end
  end

  # "ups.com", "UPS 1Z999…", or the number as typed.
  def label
    if link? then URI.parse(text).host.to_s.delete_prefix("www.")
    elsif carrier then "#{carrier.name} #{text}"
    else text
    end
  end
end
