Rails.application.routes.draw do
  get "up" => "rails/health#show", as: :rails_health_check

  root "parties#index"

  resources :parties, only: %i[ index show create ] do
    resource :gold, only: :update, module: :parties
    resources :characters, only: %i[ create destroy ]
    resources :containers, only: %i[ create destroy ]
  end

  resources :characters, only: :show do
    resource :gold, only: :update, module: :characters
    resources :stats, only: :update, module: :characters, param: :name
    resources :fatigues, only: %i[ create destroy ], module: :characters
  end

  resources :containers, only: [] do
    resources :items, only: :create
  end

  resources :items, only: %i[ update destroy ] do
    resource :move, only: :update, module: :items
    resource :trashing, only: %i[ create destroy ], module: :items
  end
end
