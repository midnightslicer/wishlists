# AGENTS.md

Guide for AI assistants and humans working in this repo.

## What this is

**Wishlists**: family wishlists on Rails 8.1 + SQLite. Each person has their
own Devise account; accounts join **only via invitation** (no open signup).
Everyone keeps one list of wishes (name and price required; link optional;
quantity defaults to 1). Anyone else in the same **space** can mark a wish
bought ("Bought" / "Never mind"), and that is shown to everyone in the
space **except the wish's owner**. A space is one family; everyone belongs to
exactly one. An admin can make spaces for other families.

Sign-in, first-run setup and invitation links come from the
[Hearth Auth](https://github.com/midnightslicer/hearth-auth) gem: the
sign-in page offers a passkey, an emailed sign-in link or a password, with
optional TOTP two-step verification. Change sign-in there, not here; this
app keeps only its own parts (see "Sign-in (Hearth Auth)" below). Deploy:
Docker + Kamal.

Stack: Rails 8.1, propshaft (raw CSS, no CSS framework), esbuild via
jsbundling (`npm run build`), SQLite at `storage/production.sqlite3`, Puma
behind Thruster, Solid Queue (inside Puma) for email, Solid Cache for rate
limits, letter_opener in dev, SMTP from Settings (or `SMTP_*` env) in
production.

This app was started from `../whereabouts` and keeps its design language and
technical decisions (minimal gems, Hearth Auth for sign-in, tokens-only
theming, setup code, backups), minus what a wishlist doesn't need: **no PWA
(no manifest or service worker), no push notifications, no Action Cable /
live updates.** Don't add them back without being asked.
Pages that forms redirect back to (My list, someone's list, Shopping) declare
`turbo_refreshes_with method: :morph, scroll: :preserve`, so buying or adding
a wish patches the page in place instead of repainting it. That's an ordinary
redirect, not a live update. application.js also morphs the fresh page into
a cached preview; its `keepPermanentElementsSingle` stops Turbo leaving a copy
of each `data-turbo-permanent` element (the snow) behind on every such visit.
My list > Import (`WishImport`, `WishImportsController`) adds wishes from a CSV
to your own list, all rows or none, each checked through `Wish`.
Sharing a list (`ListSharesController` on My list, `SharedListsController` at
`/list/:token`): opt-in, public and view-only. The link is a random
`User#share_token`, never an id; a new one cancels the old. The page must
never load purchases, and shows initials only (photos and wreaths need
sign-in and name the id: `person_avatar(..., public: true)`).

The version is `AppVersion::CURRENT`, shown at the foot of the account page,
which opens "What's new" (`config/changelog.yml`, `layouts/_changelog`). For a
release, bump it and add an entry at the top of the changelog in plain family
words: everyone gets the popup once, until they close it
(`users.last_seen_version`). Everyone reads the same words, so never write
anything there that depends on, or hints at, anyone's gifts.

## Running locally

```sh
bin/rails db:prepare        # create/migrate the database
PORT=3200 bin/dev           # npm run build --watch + rails server on :3200
```

**Always run the dev server on port 3200** (http://localhost:3200); other
Hearth apps use other ports (3100 is taken). The dev database's `app_url`
setting is `http://localhost:3200` so email links point there; if it's
missing, set it with
`bin/rails runner 'Setting.set("app_url", "http://localhost:3200")'`.

First visit redirects to `/setup` (Hearth Auth's `SetupGate`): one page
that names the first space (the admin's family) and creates the first admin
(also an organizer of that space). Outside development it first asks for a
setup code printed in the server log at boot (`bin/rails setup:code` prints
it again). The setup page can instead restore a backup zip.

Email works in development: letter_opener opens each message, and sign-in
links are offered there even without SMTP. Seeded people sign in with the
password `wishlists-dev-123`.

## Where things live

- `app/models/`:
  - `Space` (a family: `users`, `invitations`).
  - `User` (`HearthAuth::Authenticatable` (Devise, passkeys, two-step) + `space_id`, `display_name`, `color`, `birthday`,
    `admin` (whole server), `organizer` (invites into their own space),
    TOTP fields, `webauthn_id`, `session_token`: see Security model; photo via
    `small_photo :avatar`). `listed_wishes` is their list in order.
  - `Wish` (`name`, `price_cents`, `link`, `quantity`, `changed_at` (stamped
    when name/price/link/quantity change, so buyers see "Changed since you
    bought it"), `removed_at`). The form's `price` reads "$1,249.50" style
    input; unreadable input is an error, never $0. A `link` typed without a scheme
    ("amazon.com/kite") gets `https://`, and its site must look like one (a dot and a
    real ending, `Wish::WEB_HOST`, so "hello" is refused); the form uses a text field so the
    browser doesn't refuse it first. `take_off_list!` deletes it,
    or, if anyone bought it, sets `removed_at` so it lives on in their shopping
    list only. `Wish.listed` is what the owner's list shows.
  - `Purchase` (one row per buyer per wish, with `quantity` and `seen_*`
    copies of the wish as it was when bought, for "what changed"; validates not
    your own wish and same space). The buyer is `user` (an account) or just
    `buyer_name`, typed in for someone without one ("Nana"; `user_id` is
    then nil: use `buyer_display_name`). "Bought" opens a popover (Me /
    anyone else in the space / a typed name; `buyer_choice_controller.js`)
    and adds that many to what the buyer has. For anyone but you,
    `recorded_by` is you: it's not on your Shopping at all (it's on the
    buyer's, if they have an account), and you can take it back from their
    list (`DELETE` with `purchase_id`, only purchases you recorded).
    `progress` (enum: `in_cart`, `ordered`, `arrived`, `wrapped`) is how far
    along the gift is, for the buyer's own keeping track; buying more of it
    resets it to `in_cart`. Moving it along saves with `touch: false` and
    doesn't re-copy the `seen_*` details, so "Changed since you bought it"
    survives. `tracking` is a number or link to follow its delivery, also
    the buyer's only: `Tracking` reads it (links stay as pasted, https
    added; UPS, USPS and FedEx numbers get the carrier's page; anything
    else is shown to copy). Saving one on a gift still in the cart moves
    it to `ordered`. `paid_cents` (optional) is what they paid for each one,
    the buyer's only too: `cost_cents` uses it over the list price in their
    totals, and it's copied to `Gift` for their archive (never render it on
    the receiver's).
  - `Gift` (the archive: a copy of a wish that's been given, `user` got it,
    `giver`/`giver_name` gave it). Made by `Gift.give!` (the buyer's **Given**
    on Shopping, or `GiveDueGiftsJob` on `Purchase#gives_itself_on`: January 31
    for Christmas, 30 days after a birthday (`birthday_on`, kept when it's
    bought: the owner can edit the one on their profile), whichever is
    later; never while it's `in_cart`, unless the buyer is a typed name,
    which has no steps) and `Gift.receive!` (the owner's **Got it** on My list). Both
    remove the purchase and call `Wish#got!`, which lowers the quantity or
    takes the wish off. `bought` marks ones really bought by `giver` here;
    only those show in the giver's archive, since who the owner says it's
    from is their private note. `received` marks the owner's own "Got it",
    which `put_back!` undoes (bringing back `used_purchase`); a gift a buyer
    gave can't be undone, since the receiver has seen it.
  - `WishStatus` (a buyer's view of one wish: bought, remaining, `mine`,
    `max_for_viewer`). It **raises if built for the wish's owner**.
  - `Invitation` (`HearthAuth::Invitable` with `invitation_group :space`:
    SHA-256 token digest, 7-day expiry, atomic `accept!`; optional email (not
    one that already has an account), `organizer` flag), `Setting` (encrypted key/value, cached per request in
    `Current`), `AppSettings` (app name/URL, Christmas mode (admin-only switch: `body.christmas` gets the icon pattern, avatar wreaths (everyone their own: `Wreath` draws one from the user id, `WreathsController` serves it at `/wreaths/:version/:id.svg`, `person_avatar` sets `--wreath`), nav lights, and snow that piles up; art in `app/assets/images/christmas`), SMTP, setup code; Setting then
    ENV), `ColorTheme` (OKLCH: a person's colour as accent tokens),
    `ProfileUpdate`, `Backup` (see Backups).
- Sign-in (Hearth Auth): the gem has the sign-in pages, passkeys
  (`Passkey`, `HearthAuth::WebAuthn`), two-step (`HearthAuth::Totp`, QR
  codes), password reset, emailed sign-in links, the setup and invitation
  pages and the account page's security sections. This app keeps:
  - `SetupController` and `InvitationsController`, subclasses of the gem's
    that make the first space, put new people in the invitation's space
    (`accept_signed_in? = false`: an account can't move spaces) and restore
    backups;
  - its parts of the gem's pages in `app/views/hearth_auth/` (the space
    name and restore card on setup, the colour picker on sign-up, the
    invitation intro, the "already signed in" page, the invitation email);
  - `config/initializers/hearth_auth.rb` (app name, email, sign-up fields)
    and `config/locales/hearth_auth.en.yml` (the words Wishlists says
    differently).
- Controllers:
  - `PhotosController` (`/photos/:user_id/:version`): a profile photo, for
    their space and admins. See "Speed and caching".
  - `HomeController` (`/`): a card per person. Your own card counts wishes
    only; other people's also count what's still up for grabs.
  - `WishesController` (`/wishes`): your own list. Never reads purchases.
    Only `current_user.listed_wishes`, so anyone else's wish is a 404.
    `PATCH /wishes/order` saves a drag (`sortable_controller.js`: the card
    lifts and follows the pointer over a gap, others slide aside (FLIP);
    touch picks up from the grip, or press-and-hold elsewhere so swipes
    still scroll; arrow keys on the grip; Escape puts it back) through
    `Wish.arrange`, which
    ignores ids that aren't yours and doesn't touch `changed_at`.
    `Wish#position` is the owner's order; buyers see it too.
  - `PeopleController#show` (`/people/:id`): someone else's list in your
    space (your own redirects to `/wishes`; another space's is a 404).
  - `PurchasesController`: `POST/DELETE /wishes/:wish_id/purchase` (`buyer`, `buyer_name`,
    and how many more they got), `PATCH` (`progress`, `tracking` or `paid`, your
    own purchase only) and `GET /shopping` (what you've bought, under a row of links to
    everyone else's list and a count of gifts at each step; each card has
    the In cart / Ordered / Arrived / Wrapped steps).
    `set_wish` only finds wishes in your space that aren't yours.
    `POST .../purchase/give` marks yours given.
  - `ReceivedGiftsController` (`POST /wishes/:wish_id/received`): "Got it" on
    your own wish. Says the same whether or not anyone had bought it.
  - `SpaceInvitationsController` (`/space/invitations`, organizers and
    admins, always `current_space`): the invite form with "Waiting to join"
    under it. Organizers reach it from "Invite someone" on Everyone. There's
    no page listing the space's members: Everyone is that.
  - `InvitationsController` and `SetupController` (see Sign-in above),
    `Account::*` (profile; email and the security sections are the gem's),
    `Admin::*` (spaces, invitations into any space, users and
    roles, settings, backup: `BackupsController#restore` restores over
    everything, behind a typed `RESTORE`, a `data-turbo-confirm` and a rate
    limit, then signs the admin out).
  - `HearthAuth::SendsInvitations` (from the gem) makes and re-sends links
    and emails them, for organizers and admins.
- `config/initializers/mailer.rb` + `app/mailers/app_mail_delivery.rb`: SMTP
  is read at send time (`:app_smtp` delivery method), so settings changes
  apply without a restart; email links use `AppSettings.url_options`. The
  settings page never renders the saved SMTP password. Email is only sent
  for invitations, sign-in links, password resets (Devise, `deliver_later`),
  the admin's test email, and `NudgeMailer` (`NudgeWishlistsJob`: update your
  list, 60 days before Christmas and your birthday; `users.*_nudged_on` keeps
  it to once each). Both daily jobs run from `config/recurring.yml`, in
  production only; previews are at `/rails/mailers`. Sign-in links and resets only ever go to
  addresses with an account. **Never email anyone about a purchase.**
- `app/assets/stylesheets/application.css`: only Wishlists' own styles,
  loaded after `hearth.css` (the `hearth_ui` gem). A change every Hearth
  app should have goes in the gem. Everything that moves has a
  reduced-motion version (a fade, or still) at the end of the file;
  `ReducedMotionTest` finds what's missing. The class vocabulary of the two together
  is the contract with the views; reuse it rather than inventing classes:
  - shell: `nav`/`nav-inner`/`nav-brand`/`nav-links`/`nav-user`, the account
    menu `user-menu` (closed by the `menu` controller), `container`,
    `page-header`, `page-intro`; on a phone (< 720px) `nav-links` give way to
    the `tab-bar` (`layouts/_tab_bar`; both come from `nav_pages`), which the
    `tab-bar` controller slides away while you scroll down.
  - messages: `flash-stack` in the fixed `overlay-stack`, `flash-notice
    toast` / `flash-alert toast` (`flash_message`; the `toast` controller
    dismisses them).
  - forms: `form-card`, `form-field`, `form-row`, `form-actions`, `btn` +
    `btn-primary`/`btn-danger`/`btn-quiet`/`btn-small`/`btn-icon`,
    `money-field` (the $ inside the price box), `danger-zone`, `copy-field`.
  - wishes: `wish-layout` (add form beside the list), `wish-list` >
    `wish-card` (`is-mine`, `is-bought`, `is-removed`) > `wish-main`
    (`wish-name`, `wish-meta` with `wish-price`/`wish-qty`/`wish-link`,
    `wish-status` chips) + `wish-actions` (`buy-form`, `qty-select`);
    `secret-note` (the eye-off reassurance line).
  - people: `dashboard-grid` > `person-card person-card-link` (`is-me`) >
    `person-identity` > `person-avatar` (`person_avatar` helper) +
    `person-meta` > `person-name`, `birthday-hint`; `person-stats`;
    `member-list` > `member-row`; `profile-header`; `shopping-group` >
    `shopping-person` + `shopping-subtotal`; `progress-summary` and
    `progress-steps` > `progress-step` (`is-done`, `aria-pressed`),
    `tracking-line` (`tracking-link`, `tracking-copy`, `tracking-popover`; `paid-line` and `paid-popover` for what you paid) on Shopping.
  - shared: `status-chip status-planned|in_progress|undone|completed`,
    `empty-state`, `empty-hint`, `section-title`, `table-wrap`,
    `table-actions`, `admin-tabs`, backups (`restore-card` on the setup
    page, `backup-notes`, `restore-over`: Admin > Backup's stacked
    `danger-zone` with a `flash-alert` warning), `account-section`, photo picker (`avatar-picker`, `crop-dialog`).
  `button_to` renders a `<form>`; inside a flex row the wrapping form is set
  to `display: contents` (add new action rows to that selector list).
- **Theming is tokens only.** Every colour a component uses comes from a
  custom property on `:root`; light and dark differ solely in the values,
  inside `@media (prefers-color-scheme: dark)`. Never hard-code a hex outside
  the token block. Each person's colour themes the app for them
  (`ColorTheme`, printed by `ThemeHelper#theme_tokens_tag`); per-person
  colour on cards is inline `--user-color` / `--user-fg`.
- Icons: `icon(:name)` / `icon_label(:name, "Text")` from `IconsHelper`
  (inline Lucide SVG; add new ones to `ICONS`). `public/icon.svg` is the app
  icon source; `icon.png` and `apple-touch-icon.png` are rendered from it
  once (`rsvg-convert`) and committed.
- `entrypoint.sh` / `Dockerfile` / `compose.yml` / `config/deploy.yml`:
  production shipping (Kamal 2, Thruster on 3000 in front of Puma on 3001,
  Solid Queue inside Puma). The entrypoint generates
  `storage/.secret_key_base` on first boot when neither `SECRET_KEY_BASE` nor
  `RAILS_MASTER_KEY` is set, then runs `bin/rails db:prepare`.
  `config/deploy.yml` takes every deployment-specific value from the
  environment (`.env.kamal`, ignored): never hard-code a server or domain.

## The surprise rule

The one thing this app must never get wrong: **nothing the owner of a wish
can see may depend on its purchases.** That covers their list, their home
card, the edit form, flash messages, ordering, page titles, emails, and
whether a removed wish is deleted or kept (`take_off_list!` says the same
either way). In practice:

- Only `PeopleController` (other people's lists) and `PurchasesController`
  (your own shopping) load purchases, through `WishStatus`, which refuses the
  owner. Don't render `wish.purchases` anywhere else.
- The one exception is a gift that's been **given**: it's a `Gift`, a copy, so
  My list can show it without reading purchases. Only the receiver and the
  buyer see it, never anyone else looking at the list.
- `HomeController` counts what's up for grabs for other people only.
- Admin pages show who's in a space, never lists or purchases.
- `test/integration/surprise_test.rb` checks every page the owner can reach;
  extend it when you add one.

## Speed and caching

- People come from `current_space.people` (by name, with photos, one query a
  request); `Space#introduce` fills in `user`/`giver` on loaded records from it
  instead of loading them again. `User.serialize_from_session` loads the
  signed-in person with their space and photo in one query.
  `test/integration/query_count_test.rb` holds the main pages to their counts.
- `Space#list_counts(viewer:)` counts wishes and what's up for grabs for
  everyone but the viewer. Your own count is a separate query that never
  touches purchases.
- **No page, fragment or count is cached, and no page answers 304**, on
  purpose: pages carry CSRF tokens and flashes, and a key or ETag that moves
  when something's bought would tell the owner. Don't add `touch: true` to a
  purchase, or key anything an owner gets on a wish's `updated_at`.
- Photos are `private`, kept a year by the browser: a new photo has a new
  address (`avatar_version`). Never make them `public`.
- `/assets` files with a digest are kept for good and a missing one never is
  (`lib/middleware/asset_cache_headers.rb`); the rest of `public/` is kept an
  hour. Refer to images in CSS as `url("/christmas/...")`: Propshaft adds the digest.
- `application.js` imports Turbo itself, not `@hotwired/turbo-rails`, whose
  entry brings Action Cable. Source maps are for `bin/dev` only.

## Conventions

- **Space scoping is mandatory.** Every query for people, wishes, purchases
  and invitations goes through `current_space` or `current_user`. Anything in
  another space is a 404 (`not_found` in ApplicationController, which
  renders `public/404.html` for browsers), never a 403.
- **Invitations are the only join path.** Devise `:registerable` is off. An
  invitation's space and organizer flag come from the invitation, never the
  form. Accounts come from invitations, the setup page (first admin only), or
  a restored backup (onto a server with no accounts, or by an admin over
  everything from Admin > Backup).
- Fun, plain language: "Never mind" (not Cancel), "Bought", "Take it
  off my list", "Up for grabs". Say what will happen.
- **Never interpolate user text into HTML strings**; build markup with
  `tag`/`content_tag` or partials.
- Prices are integer cents; show them with `money(cents)`.
- Checkboxes and radios are drawn by CSS (`appearance: none`).

## Security model

- Open without sign-in, on purpose: `/up`; `/setup` (first run only, behind
  the setup code outside development); Hearth Auth's sign-in pages, emailed
  sign-in links and password reset (rate limited; no sign-up route);
  `/users/two_factor` (only with a pending password step); passkey sign-in;
  `/invitations/:token`. Everything else,
  Active Storage included, needs sign-in. Pages send `noindex` and
  `robots.txt` disallows everything; `<meta name=referrer content=same-origin>`
  keeps shop links from learning where they were clicked (and wish links add
  `rel=noreferrer`). Not `no-referrer`: that makes a plain form post send
  `Origin: null`, which Rails's CSRF origin check rejects, and leaves
  `redirect_back` without a Referer.
- Signing out empties Turbo's page cache (`application.js`, on any page whose
  `<body>` lacks `data-signed-in`), so Back can't repaint the last person's
  pages on a shared device.
- Rate limits are per IP; behind a public-IP proxy or CDN set `TRUSTED_PROXIES`.
  `config/deploy.yml` sets it to Cloudflare's ranges, with `forward_headers`
  on so the visitor's address gets here; `test/trusted_proxies_test.rb`
  checks it can't be faked. Update the list if Cloudflare's changes.
  Organizers' invitations are limited too (20 an hour each): "already has an
  account" says that an address has one, in any space.
- Sessions: `User#authenticatable_salt` adds `session_token` to the password
  salt, so `sign_out_everywhere!` ends every session and remembered device.
  Admin "Reset sign-in" (`reset_sign_in_security!`) calls it.
- **Two-factor must not be bypassable.** Hearth Auth's password sign-in
  skips `set_current_context` (`config.skip_before_password_sign_in`,
  which defaults to `[:set_current_context]`): Devise enables params
  authentication for that action, so an early `current_user` call would
  sign the person in before the TOTP check. Any new filter that calls
  `current_user` goes in that list (set it in
  `config/initializers/hearth_auth.rb`).
- Rate limits live in Solid Cache in production.
- Photos need sign-in and the same space (`PhotosController`); Active
  Storage's own links, which nothing renders, need sign-in too, and direct
  uploads are closed (`config/initializers/active_storage.rb`). They're shrunk and
  cropped in the browser (`photo_upload_controller.js`, which strips EXIF);
  `SmallPhoto` accepts only JPEG/PNG/WebP up to 2 MB, sniffed.
- Production: `FORCE_SSL` defaults to true; `APP_URL` and/or `APP_HOSTS` turn
  on host authorization. `SECRET_KEY_BASE` (or `storage/.secret_key_base`)
  must persist: it signs sessions and derives the encryption keys.

## Backups

`Backup.write(path)` / `Backup.restore(path)`: a zip with `manifest.json`,
`database.sqlite3` (SQLite's online backup API) and `files/<blob key>` for
every photo. Restore runs with no users (the setup page, the rake task), or
over a server in use with `replace: true` (Admin > Backup), which first
writes what's here to `storage/backups/before-restore-*.zip`
(`Backup.safety_dir`, `Result#safety_copy`). Both restore pages then set
`app_url` to this server's address (unless `APP_URL` is set). Either way it checks the zip
before touching anything, copies the database in, migrates, then clears
encrypted values it can't read (TOTP secrets, the SMTP password).
`Result#summary` is the notice both pages show: counts only, never lists or
purchases. A new encrypted column needs handling in
`clear_unreadable_secrets`. `bin/rails backup:create[path]` /
`backup:restore[path]`.

## Gotchas

- The colour picker's swatches post `user[color]`; the custom hex box posts
  `user[custom_color]`, which wins when filled. Never name the box `color`.
- Active Record encryption keys come from credentials if present, otherwise
  they're derived from `SECRET_KEY_BASE` (`config/application.rb`), so
  `config/master.key` is optional.
- Action Cable isn't loaded (`config/application.rb` requires each framework
  but it). Pages update by redirecting back after each action; Turbo makes it
  feel instant.
- Passkeys and the clipboard need a secure context; on LAN http the UI hides
  passkeys and falls back to passwords. Passkeys are bound to the hostname.
- SQLite + one container: run a single app instance.
- JS controllers are registered by hand in
  `app/javascript/controllers/index.js` (esbuild, no import map).
- `bin/rails` runs under the Ruby in `.ruby-version` (mise); the system Ruby
  may be older.

## Testing

```sh
bin/rails test              # the whole suite
bin/ci                      # rubocop, bundler-audit, npm audit, brakeman, tests, seeds
docker compose up --build   # smoke: setup page on localhost:3000, code in the logs
```

Tests live in `test/models`, `test/integration` and `test/mailers`. Fixtures: two
spaces (`smiths`, `garcias`), `admin`/`member`/`sarah` in the Smiths and
`outsider` (an organizer) in the Garcias; `member` owns `slippers` and
`socks` (3 wanted, Sarah bought 1). Hearth Auth's test helpers (`HearthAuth::Test::FakeAuthenticator`, a
software passkey that signs real WebAuthn responses; `register_passkey` /
`sign_in_with_passkey`) drive the endpoints with it. The gem tests its own
sign-in code; tests here cover this app's hooks and pages.
`test/integration/backup_test.rb` runs without transactions (a restore
replaces the whole database).
