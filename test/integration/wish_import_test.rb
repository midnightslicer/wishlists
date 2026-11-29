require "test_helper"

class WishImportTest < ActionDispatch::IntegrationTest
  setup do
    @sarah = users(:sarah)
    sign_in @sarah
  end

  test "My list links to the import page, which renders" do
    get wishes_path
    assert_select "a[href=?]", new_wish_import_path
    get new_wish_import_path
    assert_response :success
    assert_select "input[type=file][name=file]"
  end

  test "a spreadsheet with a header row adds every wish, in order, to your own list" do
    csv = "\xEF\xBB\xBFItem,Notes,Cost,URL,Qty\r\nFuzzy slippers,size 9,$25,amazon.com/slippers,\r\n,,,,\r\n\"Kite, red\",,\"1,039.99\",,2\r\n"
    assert_difference -> { @sarah.wishes.count }, 2 do
      post wish_import_path, params: { file: upload(csv) }
    end
    assert_redirected_to wishes_path
    assert_equal "Added 2 wishes to your list.", flash[:notice]

    slippers, kite = @sarah.listed_wishes.last(2)
    assert_equal [ "Fuzzy slippers", 2500, "https://amazon.com/slippers", 1 ], [ slippers.name, slippers.price_cents, slippers.link, slippers.quantity ]
    assert_equal [ "Kite, red", 103_999, nil, 2 ], [ kite.name, kite.price_cents, kite.link, kite.quantity ]
    assert_operator kite.position, :>, slippers.position
  end

  test "without a header row the columns are name, price, link, quantity" do
    post wish_import_path, params: { file: upload("Puzzle,12.50\nScarf,30,etsy.com/scarf,3\n") }
    assert_redirected_to wishes_path
    assert_equal [ [ "Puzzle", 1250, nil, 1 ], [ "Scarf", 3000, "https://etsy.com/scarf", 3 ] ],
                 @sarah.listed_wishes.last(2).map { |w| [ w.name, w.price_cents, w.link, w.quantity ] }
  end

  test "one bad row adds nothing and says which rows to fix, by spreadsheet row number" do
    csv = "Name,Price,Link\nGood one,10,\n\nNo price,,\nBad link,5,hello\n"
    assert_no_difference -> { Wish.count } do
      post wish_import_path, params: { file: upload(csv) }
    end
    assert_response :unprocessable_content
    assert_select ".flash-alert li", text: /\ARow 4: Price can't be blank/
    assert_select ".flash-alert li", text: /\ARow 5: Link doesn't look like a web address/
    assert_select ".flash-alert li", count: 2
  end

  test "a header row without name and price columns, an empty file, or no file is turned away" do
    { "Notes,Link\nhi,x.com\n" => /needs a name column/, "\n\n" => /empty/ }.each do |csv, message|
      post wish_import_path, params: { file: upload(csv) }
      assert_response :unprocessable_content
      assert_select ".flash-alert li", text: message
    end
    post wish_import_path
    assert_response :unprocessable_content
    assert_select ".flash-alert li", text: /Choose a CSV file/
  end

  test "a file that isn't CSV, or a Windows-1252 one, is handled" do
    post wish_import_path, params: { file: upload("Name,Price\n\"unclosed,5\n") }
    assert_response :unprocessable_content
    assert_select ".flash-alert li", text: /doesn't look like a CSV file/

    post wish_import_path, params: { file: upload("Name,Price\nCaf\xE9 mug,8\n".b) }
    assert_redirected_to wishes_path
    assert_equal "Café mug", @sarah.listed_wishes.last.name
  end

  test "signed out, there's no importing" do
    sign_out @sarah
    post wish_import_path, params: { file: upload("Kite,5\n") }
    assert_redirected_to new_user_session_path
  end

  private

  def upload(text)
    file = Tempfile.new([ "wishes", ".csv" ], binmode: true)
    file.write(text.b)
    file.rewind
    Rack::Test::UploadedFile.new(file.path, "text/csv")
  end
end
