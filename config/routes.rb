Rails.application.routes.draw do
  # Reveal health status on /up that returns 200 if the app boots with no exceptions, otherwise 500.
  # Can be used by load balancers and uptime monitors.
  get "up" => "rails/health#show", as: :rails_health_check

  # Sign-in (password, passkey, email link, two-step), first-run setup,
  # invitation links and the account's security actions: Hearth Auth.
  # SetupController and InvitationsController add the space to them.
  hearth_auth_routes controllers: { setup: "setup", invitations: "invitations" }
  post "setup/restore", to: "setup#restore", as: :setup_restore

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
    # "I bought this" / "Never mind", on someone else's wish, and moving
    # your gift along (ordered, arrived, wrapped).
    resource :purchase, only: [ :create, :update, :destroy ] do
      post :give
    end
    # "I got this", on your own wish.
    resource :received_gift, only: :create, path: "received"
  end
  # "Put it back": you hadn't got it after all.
  resources :received_gifts, only: :destroy
  # Someone else's list, with what's been bought.
  resources :people, only: :show
  # Everything you've bought, by person.
  get "shopping", to: "purchases#index", as: :shopping
  # Someone's profile photo. The version changes with the photo.
  get "photos/:user_id/:version", to: "photos#show", as: :photo, constraints: { user_id: /\d+/, version: /\d+-\d+/ }
  # Christmas mode: everyone's own wreath round their avatar (Wreath).
  get "wreaths/:version/:id", to: "wreaths#show", as: :wreath, format: true,
                              constraints: { version: /\d+/, id: /\d+/, format: :svg }

  # Organizers invite more people into their space (the button on Everyone).
  scope :space, as: :space do
    resources :invitations, only: [ :new, :create, :show, :destroy ], controller: "space_invitations" do
      post :resend, on: :member
    end
  end

  # Everyone's own account: profile. Password, passkeys and two-step
  # verification come from hearth_auth_routes.
  namespace :account do
    root to: "profiles#show"
    resource :profile, only: :update
    # "What's new" was closed (AppVersion).
    resource :changelog, only: [] do
      post :seen
    end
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
