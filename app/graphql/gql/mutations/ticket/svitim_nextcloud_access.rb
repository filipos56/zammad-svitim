# Copyright (C) 2012-2026 Zammad Foundation, https://zammad-foundation.org/

# Svitim pro tebe (fork, 3. 12. 2026): operator si jednou ulozi pristup do sveho Nextcloud kalendare
# (login + heslo aplikace, sifrovane) pro odpovedi na pozvanky.
module Gql::Mutations
  class Ticket::SvitimNextcloudAccess < BaseMutation
    description 'Svitim fork: save the current agent\'s Nextcloud calendar access.'

    argument :login, String, description: 'Nextcloud login'
    argument :heslo, String, description: 'Nextcloud app password'

    field :success, Boolean, null: false, description: 'Saved and verified?'
    field :zprava, String, description: 'Error message'

    requires_permission 'ticket.agent'

    def resolve(login:, heslo:)
      Svitim::Pozvanky.ulozit_pristup(context.current_user, login, heslo)
      { success: true }
    rescue Svitim::Pozvanky::Chyba => e
      { success: false, zprava: e.message }
    end
  end
end
