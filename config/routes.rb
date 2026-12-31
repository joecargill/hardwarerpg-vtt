Rails.application.routes.draw do
  get "up" => "rails/health#show", as: :rails_health_check

  if Rails.env.development? || Rails.env.test?
    get "styleguide", to: "styleguides#show"
  end

  resource :session, only: %i[ new create destroy ]
  resource :demo_session, only: :create
  resource :registration, only: %i[ new create ]
  resource :profile, only: %i[ edit update ]
  resources :passwords, param: :token, only: %i[ new create edit update ]

  resources :invites, controller: "party_invites", param: :token, only: :show do
    resource :acceptance, only: :create, module: :party_invites
  end

  root "parties#index"

  resources :parties, only: %i[ index show create update ] do
    resource :gold, only: %i[ edit update ], module: :parties
    resource :invite, only: %i[ create destroy ], module: :parties
    resource :management, only: :show, module: :parties
    resource :trash, only: %i[ show destroy ], module: :parties
    resources :memberships, only: :destroy, module: :parties
    resources :characters, only: %i[ new create destroy ]
    resources :containers, only: %i[ new create edit update destroy ]
  end

  resources :characters, only: %i[ index show edit update ] do
    resource :assignment, only: %i[ new create destroy ], module: :characters
    resource :cyberware_installation, only: %i[ new create ], module: :characters
    resource :gold, only: %i[ edit update ], module: :characters
    resources :stats, only: :update, module: :characters, param: :name
    resources :conditions, only: %i[ new show create update destroy ], module: :characters
    resources :fatigues, only: %i[ show create destroy ], module: :characters
    resource :recovery, only: %i[ new create ], module: :characters
    resource :deprivation, only: %i[ create destroy ], module: :characters
    resource :notes, only: %i[ edit update ], module: :characters
    resource :traits, only: %i[ edit update ], module: :characters
    resource :bonds, only: %i[ edit update ], module: :characters
    resources :bonds, only: :show, module: :characters do
      resource :value, only: :update, controller: :bond_values
    end
  end

  resources :containers, only: [] do
    resources :items, only: %i[ new create ]
  end

  resources :items, only: %i[ show edit update destroy ] do
    resource :equipping, only: :update, module: :items
    resource :move, only: %i[ edit update ], module: :items
    resource :trashing, only: %i[ create destroy ], module: :items
    resource :uninstall, only: %i[ new create ], module: :items
    resource :uses, only: :update, module: :items
  end
end
