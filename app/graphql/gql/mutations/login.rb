# Copyright (C) 2012-2026 Zammad Foundation, https://zammad-foundation.org/

module Gql::Mutations
  class Login < BaseMutation
    include Gql::Mutations::Concerns::HandlesAuthentication

    description 'Performs a user login to create a session'

    argument :input, Gql::Types::Input::LoginInputType, 'Login input fields.'

    field :session, Gql::Types::SessionType, description: 'The current session, if the login was successful.'
    field :two_factor_required, Gql::Types::User::LoginTwoFactorMethodsType, description: 'Two factor authentication methods available for the user about to log-in.'

    allow_public_access!

    def resolve(input:)
      args = input.to_h
      # Svitim pro tebe (fork): overeni Cloudflare Turnstile pred overenim hesla.
      turnstile_error = Svitim::Turnstile.error_for(args.delete(:turnstile_token), Svitim::Turnstile.remote_ip(context[:controller].request))
      return error_response({ message: turnstile_error }) if turnstile_error

      authenticate(**args)
    end
  end
end
