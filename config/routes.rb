Rails.application.routes.draw do
  # Define your application routes per the DSL in https://guides.rubyonrails.org/routing.html

  # Reveal health status on /up that returns 200 if the app boots with no exceptions, otherwise 500.
  # Can be used by load balancers and uptime monitors to verify that the app is live.
  get "up" => "rails/health#show", as: :rails_health_check

  # Render dynamic PWA files from app/views/pwa/* (remember to link manifest in application.html.erb)
  # get "manifest" => "rails/pwa#manifest", as: :pwa_manifest
  # get "service-worker" => "rails/pwa#service_worker", as: :pwa_service_worker

  # Defines the root path route ("/")
  resources :securities, only: [ :index, :show, :new, :create, :destroy ] do
    collection do
      get :search
      post :import
      get :price
    end
  end
  resources :portfolios do
    member do
      get :rebalance_preview
      get :drift_preview
      get :breakdown
      post :rebalance
      post :simulate_prices
      post :backfill_simulated
      get :performance
    end
    resources :rebalancing_events, only: [ :index, :show ] do
      member do
        get :rerun_preview
      end
    end
    resources :portfolio_contributions, only: [ :create, :destroy ]
    resources :portfolio_holdings, only: [ :create, :destroy ] do
      collection do
        post :sell
      end
    end
  end
  resources :robo_strategies do
    resources :robo_allocations, only: [ :create, :destroy ]
  end
  root "securities#index"
end
