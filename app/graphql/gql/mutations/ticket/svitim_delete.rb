# Copyright (C) 2012-2026 Zammad Foundation, https://zammad-foundation.org/

# Svitim pro tebe (fork): ikona „Smazat“ (koš) v prehledu i detailu ticketu.
# Od 10. 12. 2026 (Filip): ticket se nemaze, ale presune do kose (slozka „Smazané“, 30 dni, pak
#   natrvalo) -- viz lib/svitim/kos.rb. Smi kazdy operator, ktery smi ticket menit.
module Gql::Mutations
  class Ticket::SvitimDelete < BaseMutation
    description 'Svitim fork: move a ticket to the trash (folder Smazané, deleted for good after 30 days).'

    argument :ticket_id, GraphQL::Types::ID, loads: Gql::Types::TicketType, description: 'Ticket to delete'

    field :success, Boolean, null: false, description: 'Was the ticket moved to the trash?'

    requires_permission 'ticket.agent'

    def resolve(ticket:)
      Pundit.authorize(context.current_user, ticket, :update?)
      Svitim::Kos.smazat(ticket, context.current_user)

      { success: true }
    end
  end
end
