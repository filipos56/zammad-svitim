# Copyright (C) 2012-2026 Zammad Foundation, https://zammad-foundation.org/

# Svitim pro tebe (fork, 30. 11. 2026): ikona „Smazat“ v prehledu ticketu (Filip).
# Smaze ticket natrvalo -- jen kdo smi mazat (spravce). Mail ve schrance zustava
# (Zammad ma „Keep messages on server“).
module Gql::Mutations
  class Ticket::SvitimDelete < BaseMutation
    description 'Svitim fork: delete a ticket permanently.'

    argument :ticket_id, GraphQL::Types::ID, loads: Gql::Types::TicketType, description: 'Ticket to delete'

    field :success, Boolean, null: false, description: 'Was the ticket deleted?'

    requires_permission 'ticket.agent'

    def resolve(ticket:)
      Pundit.authorize(context.current_user, ticket, :destroy?)
      ticket.destroy!

      { success: true }
    end
  end
end
