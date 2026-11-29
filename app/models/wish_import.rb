require "csv"

# Wishes from a spreadsheet (a CSV file), added to someone's own list in one
# go: every row goes on, or none do and #errors says which rows to fix.
#
# A header row names the columns, in any order and with everyday words
# ("Item", "Cost", "URL", "Qty"...); columns it doesn't know are ignored, so
# an export from somewhere else works as long as it has a name and a price.
# With no header row the columns are taken as name, price, link, quantity.
# Each row goes through Wish, so it's checked (and the link and price read)
# exactly like the Add a wish form.
class WishImport
  MAX_BYTES = 1.megabyte
  MAX_ROWS = 500

  COLUMNS = {
    name: %w[name item wish gift title what product thing description],
    price: %w[price cost amount about how_much price_usd],
    link: %w[link url web website where],
    quantity: %w[quantity qty how_many count]
  }.freeze
  NO_HEADER_ORDER = %i[name price link quantity].freeze

  attr_reader :errors, :wishes

  def initialize(user, file)
    @user = user
    @file = file
    @errors = []
    @wishes = []
  end

  # True when it added every row; false (having added nothing) otherwise.
  def save
    rows = read_rows or return false
    @wishes = rows.map { |number, attributes| [ number, @user.wishes.new(attributes) ] }
    @wishes.each do |number, wish|
      @errors << "Row #{number}: #{wish.errors.full_messages.to_sentence}." unless wish.valid?
    end
    return false if @errors.any?

    Wish.transaction { @wishes.each { |_, wish| wish.save! } }
    @wishes = @wishes.map(&:last)
    true
  end

  private

  # [[row number as a spreadsheet shows it, wish attributes], ...], or nil
  # with @errors filled in.
  def read_rows
    return fail_with("Choose a CSV file to import.") unless @file.respond_to?(:read)
    return fail_with("That file is too big. Keep it under 1 MB.") if @file.size > MAX_BYTES

    # Numbered as a spreadsheet numbers them, blank rows left out.
    table = CSV.parse(text).each_with_index.map { |row, index| [ row, index + 1 ] }.reject { |row, _| row.all?(&:blank?) }
    return fail_with("That file is empty.") if table.empty?

    columns, first_row = header_columns(table.first.first)
    return fail_with("The header row needs a name column (like \"Name\" or \"Item\") and a price column.") if columns == :incomplete

    rows = table.drop(first_row).map do |row, number|
      [ number, columns.to_h { |field, at| [ field, row[at]&.strip ] }.compact ]
    end
    return fail_with("That file has a header row but no wishes under it.") if rows.empty?
    return fail_with("That's more than #{MAX_ROWS} wishes. Split it into smaller files.") if rows.size > MAX_ROWS

    rows
  rescue CSV::MalformedCSVError => error
    fail_with("That doesn't look like a CSV file (#{error.message.sub(/\.\z/, '')}).")
  end

  # The file's text as UTF-8: spreadsheets save with a byte order mark, and
  # older ones in Windows-1252.
  def text
    raw = @file.read.to_s.b.delete_prefix("\xEF\xBB\xBF".b)
    utf8 = raw.dup.force_encoding(Encoding::UTF_8)
    utf8.valid_encoding? ? utf8 : raw.force_encoding(Encoding::Windows_1252).encode(Encoding::UTF_8, invalid: :replace, undef: :replace)
  end

  # Which column holds what: { name: 0, price: 2, ... } and the index of the
  # first wish row. A first row naming any known column is a header.
  def header_columns(first)
    found = {}
    first.each_with_index do |cell, at|
      key = cell.to_s.downcase.strip.gsub(/[^a-z0-9]+/, "_").delete_prefix("_").delete_suffix("_")
      field = COLUMNS.find { |_, words| words.include?(key) }&.first
      found[field] ||= at if field
    end
    return [ NO_HEADER_ORDER.each_with_index.to_h, 0 ] if found.empty?
    return [ :incomplete, nil ] unless found.key?(:name) && found.key?(:price)

    [ found, 1 ]
  end

  def fail_with(message)
    @errors << message
    nil
  end
end
