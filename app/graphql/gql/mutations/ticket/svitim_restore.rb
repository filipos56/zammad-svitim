# Copyright (C) 2012-2026 Zammad Foundation, https://zammad-foundation.org/

# Svitim pro tebe (fork, Filip 10. 12. 2026): „Obnovit“ ticket z kose (slozka „Smazané“).
module Gql::Mutations
  class Ticket::SvitimRestore < BaseMutation
    description 'Svitim fork: restore a ticket from the trash.'

    argument :ticket_id, GraphQL::Types::ID, loads: Gql::Types::TicketType, description: 'Ticket to restore'

    field :success, Boolean, null: false, description: 'Was the ticket restored?'

    requires_permission 'ticket.agent'

    def resolve(ticket:)
      Pundit.authorize(context.current_user, ticket, :update?)
      Svitim::Kos.obnovit(ticket, context.current_user.id)

      { success: true }
    end
  end
end
