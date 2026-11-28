# Demo data for development only: `bin/rails db:seed` on an empty database
# makes a family to click around in. Every account's password is
# "wishlists-dev-123"; sign in as dana@example.test (the admin).
# Production and test stay empty: the setup page makes the first account.
return unless Rails.env.development?
return if User.exists?

password = "wishlists-dev-123"
smiths = Space.create!(name: "The Smiths")
dana = smiths.users.create!(display_name: "Dana", email: "dana@example.test", password: password,
                            color: "#ec4899", admin: true, organizer: true)
jim = smiths.users.create!(display_name: "Jim", email: "jim@example.test", password: password,
                           color: "#0ea5e9", birthday: Date.current + 12.days - 40.years)
sarah = smiths.users.create!(display_name: "Sarah", email: "sarah@example.test", password: password, color: "#22c55e")

jim.wishes.create!(name: "Cast iron skillet, 12 inch", price: "39.99", link: "https://www.example.com/skillet")
socks = jim.wishes.create!(name: "Wool hiking socks", price: "18", quantity: 3)
feeder = jim.wishes.create!(name: "Bird feeder", price: "45", link: "https://shop.example.org/feeder")
jim.wishes.create!(name: "Mystery novel by his favourite author", price: "16.50")
sarah.wishes.create!(name: "Pottery class voucher", price: "120")
headphones = dana.wishes.create!(name: "Noise-cancelling headphones", price: "249", link: "https://www.example.com/headphones")

Purchase.create!(wish: socks, user: sarah)
Purchase.create!(wish: feeder, user: sarah)
Purchase.create!(wish: headphones, user: jim) # Dana never sees this

garcias = Space.create!(name: "The Garcias")
garcias.users.create!(display_name: "Olivia", email: "olivia@example.test", password: password,
                      color: "#f97316", organizer: true)
