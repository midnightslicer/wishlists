# A typed price, read: "25", "$25.99", "1,200.50".
module Price
  # What a price box accepts, for its `pattern`.
  PATTERN = "\\$?\\s*[0-9][0-9,]*(\\.[0-9]{0,2})?|\\$?\\s*\\.[0-9]{1,2}"

  # Cents; nil when it's blank, :unreadable when it isn't a price.
  def self.read(text)
    cleaned = text.to_s.delete("$, \u00a0")
    if cleaned.empty? then nil
    elsif cleaned.match?(/\A\d+(\.\d{0,2})?\z|\A\.\d{1,2}\z/) then (BigDecimal(cleaned.sub(/\A\./, "0.")) * 100).to_i
    else :unreadable
    end
  end
end
