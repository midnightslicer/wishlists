Rails.application.routes.draw do
  # Reveal health status on /up that returns 200 if the app boots with no exceptions, otherwise 500.
  # Can be used by load balancers and uptime monitors.
  get "up" => "rails/health#show", as: :rails_health_check

  # First-run setup (also the target of the first-run gate)
  get  "setup",                 to: "setup#show",            as: :setup
  post "setup",                 to: "setup#create"
  post "setup/unlock",          to: "setup#unlock",          as: :setup_unlock
  post "setup/passkey_options", to: "setup#passkey_options", as: :setup_passkey_options
  post "setup/restore",         to: "setup#restore",         as: :setup_restore

  # Sign-in: Devise password flow (no public sign-up), then an optional
  # authenticator-code step; or a passkey.
  devise_for :users, skip: :registrations,
                     controllers: { sessions: "users/sessions", passwords: "users/passwords" }
  get  "users/two_factor",        to: "users/two_factor#show",            as: :user_two_factor
  post "users/two_factor",        to: "users/two_factor#create"
  post "users/passkey/options",   to: "users/passkey_sessions#options",   as: :user_passkey_options
  post "users/passkey",           to: "users/passkey_sessions#create",    as: :user_passkey_session

  # Public invitation join flow: the token is the credential.
  get  "invitations/:token",                 to: "invitations#show",            as: :invitation
  post "invitations/:token/join",            to: "invitations#join",            as: :join_invitation
  post "invitations/:token/passkey_options", to: "invitations#passkey_options", as: :invitation_passkey_options

  # Someone's list for anyone with its secret link (no sign-in, view-only).
  get "list/:token", to: "shared_lists#show", as: :shared_list

  # Everything below needs sign-in, and stays inside your own space.
  root to: "home#show"

  # Your own list (index), which never shows what's been bought, and adding
  # to it from a spreadsheet.
  resource :wish_import, only: [ :new, :create ], path: "wishes/import"
  # Your list's public, view-only link: on, a new one, or off.
  resource :list_share, only: [ :create, :destroy ], path: "wishes/share"
  resources :wishes, except: :show do
    patch :order, on: :collection, to: "wishes#reorder"
    # "I bought this" / "Never mind", on someone else's wish.
    resource :purchase, only: [ :create, :destroy ]
  end
  # Someone else's list, with what's been bought.
  resources :people, only: :show
  # Everything you've bought, by person.
  get "shopping", to: "purchases#index", as: :shopping
  # Christmas mode: everyone's own wreath round their avatar (Wreath).
  get "wreaths/:version/:id", to: "wreaths#show", as: :wreath, format: true,
                              constraints: { version: /\d+/, id: /\d+/, format: :svg }

  # Organizers invite more people into their space (the button on Everyone).
  scope :space, as: :space do
    resources :invitations, only: [ :new, :create, :show, :destroy ], controller: "space_invitations" do
      post :resend, on: :member
    end
  end

  # Everyone's own account: profile, password, passkeys, two-step verification
  namespace :account do
    root to: "profiles#show"
    resource :profile, only: :update
    resource :password, only: :update
    resources :passkeys, only: [ :create, :update, :destroy ] do
      post :options, on: :collection
    end
    resource :two_factor, only: [ :new, :create, :destroy ], controller: "two_factor"
    resource :recovery_codes, only: :create
  end

  # Admin namespace (admin check in Admin::BaseController)
  namespace :admin do
    root to: "spaces#index", as: :root
    resources :spaces, only: [ :index, :create, :edit, :update, :destroy ]
    resources :invitations, only: [ :index, :new, :create, :show, :destroy ] do
      post :resend, on: :member
    end
    resources :users, only: [ :index, :update, :destroy ] do
      post :reset_security, on: :member
      post :password_link, on: :member
    end
    resource :settings, only: [ :show, :update ] do
      post :test_email, on: :collection
    end
    # The whole app as a zip (Backup). Restoring is on a fresh server's setup
    # page, or here over everything.
    resource :backup, only: [ :show, :create ]
    post "backup/restore", to: "backups#restore", as: :backup_restore
  end
end
