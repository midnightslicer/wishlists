# Wishlists

One place for a family's Christmas and birthday wishlists. Everyone gets an
account (invite-only, no open signup) and keeps their own list: a name and a
price for each wish, plus a link and how many they'd like if they want.

Anyone else in the family can mark a wish **I bought this**, and everyone
sees it except the person whose list it is. So nobody buys the same gift
twice, and the surprise survives. No more "where's Sarah's link?", broken
Google Docs links, or printed lists with photos sent to everyone but the
person whose list it is.

Each family has its own **space**. People only ever see the lists in theirs.
The admin who sets up the server can make spaces for other families and invite
someone to each one, who can then invite the rest of their family.

Sign-in supports passkeys (Face ID, fingerprint, device PIN), an emailed
sign-in link, passwords, and optional two-step verification with an
authenticator app. Invitations, sign-in links and password resets go out by
email over SMTP; without it, invitations and resets are links you send
yourself. Sign-in comes from the
[Hearth Auth](https://github.com/midnightslicer/hearth-auth) gem.

Built with Rails 8.1 and SQLite. Styling is plain CSS. Ships as one Docker
container; deploy it with Docker Compose or Kamal.

## How it works

- **My list** is yours: add, change, or take things off, and drag wishes
  into order (favourites first). Everyone sees your list in that order. It never shows what's
  been bought, so it can't spoil anything. Got something already? Tap **Got it**
  so nobody buys it twice: it moves to your archive, with who gave it to you
  if you want to note that.
- **Everyone** shows a card for each person in your space. Tap one to see
  their list, split into *Up for grabs* and *Already bought*, with who bought
  what. Wishes with a quantity can be bought by more than one person ("2 of 3
  still to get").
- **I bought this** marks a wish; **Never mind** takes it back. If the wish
  changes after you bought it, you'll see "Changed since you bought it";
  tap it to see what changed.
- **Shopping** has a link to everyone else's list at the top, then
  everything you've bought, by person, with totals. If
  someone takes a wish you bought off their list, it stays on your shopping
  list (marked) until you tap Never mind.
- **Add what you paid** on Shopping, if it wasn't the list price: your totals
  use it, so you can see what you're really spending on each person. Only you
  see it, there and in your archive.
- **Given**, the last step on Shopping, takes a gift off their list and moves
  it to an archive: yours on Shopping, and theirs on My list with your name on
  it. It's the only thing a buyer can show the person they bought for, so it
  asks first. Nobody else sees either archive.
- Forgot to? Gifts bought November 1 to December 25 are marked given on
  January 31, and gifts bought in the 60 days before someone's birthday
  30 days after it. If both fit, the later date counts. The birthday is the
  one on file when the gift was bought; changing it later moves nothing. Anything still In cart
  is left alone.
- **Invite someone** sits at the top of Everyone for your space's organizers,
  with who's still to join on the same page.
- Birthdays (optional, on your account page) show on your card for the month
  before, so the shoppers see them coming.

### Who can do what

| Role | Can |
| --- | --- |
| Everyone | Keep their list, see and buy from everyone else's in their space |
| Organizer | Also invite people into their own space (and make them organizers) |
| Admin | Run the server: make spaces for other families, invite into any space, manage accounts, email settings and backups. Admins see who is in each space, never their lists or purchases |

## Run it on a server in two minutes

With Docker installed:

```sh
git clone <this repo> wishlists && cd wishlists
docker compose up -d --build
docker compose logs web | grep -A2 "setup code"
```

Open http://localhost:3000 (or the machine's address), enter the setup code
from the log, then name your family's space and create your account (or, moving
from another server, restore its backup zip instead: see [Backups](#backups)).
That's all the configuration there is: secrets are generated on first boot and
kept in the `storage` volume with the database.

Then invite people with **Invite someone** on the Everyone page. Each invite is a
single-use link that lasts a week; if email isn't set up you get the link to
send by text or chat instead.

Optional settings go in a `.env` file next to `compose.yml`:

| Variable | What it does |
| --- | --- |
| `APP_URL` | Public address used in email links, e.g. `https://wishlists.example.com`; its host is then the only one accepted (plus `APP_HOSTS`) |
| `FORCE_SSL=true` | Set when a reverse proxy serves the app over https. Compose defaults to `false` (plain http on a LAN, so cookies aren't https-only) |
| `APP_HOSTS` | Extra hostnames to accept (comma separated), e.g. a LAN name. With neither this nor `APP_URL` set, any Host header is accepted |
| `SMTP_HOST`, `SMTP_PORT`, `SMTP_USER`, `SMTP_PASSWORD`, `SMTP_FROM` | Email, if you'd rather not enter it in Admin > Settings |
| `TRUSTED_PROXIES` | Only behind a proxy or CDN on a public address (Cloudflare, say): its IP ranges, comma separated, so sign-in rate limits count each visitor rather than the proxy. Not needed for Docker or a LAN proxy; `config/deploy.yml` already lists Cloudflare's |
| `APP_NAME` | The app's name before an admin changes it (default "Wishlists") |

**https matters.** Passkeys and the copy buttons only work over https (or on
`http://localhost`). On plain http over a LAN the app still works with
passwords; put Caddy, Traefik or Tailscale in front to get the rest.

### Email

Admin > Settings takes any SMTP server (your email provider, Resend, Postmark,
Mailgun...) and has a **Send test email** button. Email is used for invitations, sign-in links and password resets, and to remind people to update
their list 60 days before Christmas and 60 days before their birthday. Nobody is ever emailed about
purchases. Without SMTP, invitations give you a link to pass on, and an admin
can make a password reset link from Admin > People.

### Deploy with Kamal (a VPS with a domain)

You need Docker and the Ruby from `.ruby-version` on your machine
(`bundle install` gets Kamal), SSH access to the server, and a container
registry account.

1. Point a DNS name at the server.
2. Copy the example settings and fill them in. `config/deploy.yml` reads
   them, so you don't need to edit it.

   ```sh
   cp .env.kamal.example .env.kamal
   chmod 600 .env.kamal
   ```

   | Variable | What it is |
   | --- | --- |
   | `DEPLOY_SERVER` | The server's hostname or IP, as you'd SSH to it |
   | `DEPLOY_DOMAIN` | The DNS name from step 1, without `https://`. Sets the certificate, `APP_URL` and Host header checking |
   | `KAMAL_REGISTRY_USERNAME` | Your registry user; the image is `<user>/wishlists` |
   | `KAMAL_REGISTRY_PASSWORD` | A registry token (on GitHub, a classic token with `write:packages`) |

   Optional: `DEPLOY_SSH_USER` (default `root`), `DEPLOY_ARCH` (`amd64`, or
   `arm64` for a Raspberry Pi or ARM VPS), `KAMAL_REGISTRY_SERVER` (default
   `ghcr.io`).

3. Deploy:

   ```sh
   source .env.kamal
   bin/kamal setup     # first time: installs Docker on the server, gets a certificate
   bin/kamal deploy    # every time after
   bin/kamal setup-code
   ```

   Then open `https://<your domain>/setup` and enter the code.

`bin/kamal logs`, `bin/kamal console` and `bin/kamal backup` are there too.

## Backups

Everything lives in the `storage` volume: the SQLite database, profile photos
and the generated secret. **Admin > Backup** downloads it all as one zip
(`bin/rails backup:create` does the same from a shell).

To move servers, set up the new one fresh and choose **Restore a backup** on
its setup page instead of creating an account. Everyone signs in with their
usual email and password. Passkeys keep working only if the address is the
same, and two-step verification needs setting up again on a server with a
different secret.

To roll a server in use back to a backup, use **Restore a backup** at the
bottom of **Admin > Backup**. It overwrites the whole database (every space,
account, wish, purchase and photo), so it asks you to type `RESTORE` and
confirm, checks the zip first, and saves a copy of what was there in
`storage/backups/before-restore-*.zip` in case it was a mistake. You're
signed out afterwards; everyone signs in with the accounts from the backup.
The server keeps its own address for emailed links, even if the backup came
from somewhere else.
`bin/rails "backup:restore[path/to/backup.zip]"` only works on a server with
no accounts.

A backup holds every list *and who bought what*, so it spoils every surprise.
Keep it somewhere as safe as the server itself (the `before-restore` copies
too).

## Develop

```sh
bin/setup          # gems, npm packages, database; then starts bin/dev
PORT=3200 bin/dev  # Rails on :3200 and esbuild watching app/javascript
bin/rails test     # the test suite
bin/ci             # rubocop, bundler-audit, npm audit, brakeman, tests, seeds
```

In development there's no setup code, and email opens in your browser
(letter_opener). `bin/rails db:seed` on an empty development database makes
a demo family to click around in (accounts and password are in
`db/seeds.rb`). See [AGENTS.md](AGENTS.md) for how the code fits together.
