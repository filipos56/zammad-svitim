# Copyright (C) 2012-2026 Zammad Foundation, https://zammad-foundation.org/

# Svitim pro tebe (fork, 30. 11. 2026): klik na prouzek v prehledu oznaci ticket zpet jako
# neprecteny (Filip). Prectene = zaznam v recent_views novejsi nez posledni zprava zakaznika
# (viz SvitimSeen), takze staci zaznam operatora smazat.
module Gql::Mutations
  class Ticket::SvitimUnseen < BaseMutation
    description 'Svitim fork: mark a ticket as unread for the current agent.'

    argument :ticket_id, GraphQL::Types::ID, loads: Gql::Types::TicketType, description: 'The ticket to mark as unread'

    field :success, Boolean, null: false, description: 'Was the ticket marked as unread?'

    requires_permission 'ticket.agent'

    def resolve(ticket:)
      ::RecentView.where(created_by_id: context.current_user.id, o_id: ticket.id,
                         recent_view_object_id: ::ObjectLookup.by_name('Ticket')).delete_all

      ::SvitimTicketSeen.unmark(context.current_user.id, ticket.id)

      { success: true }
    end
  end
end
