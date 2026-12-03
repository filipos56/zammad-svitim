# Copyright (C) 2012-2026 Zammad Foundation, https://zammad-foundation.org/

# Svitim pro tebe (fork, 3. 12. 2026): udaje o pozvance na schuzku (priloha .ics) pro panel v ticketu.
module Gql::Queries
  class Ticket::SvitimInvitation < BaseQuery
    description 'Svitim fork: meeting invitation details from a calendar attachment.'

    argument :store_internal_id, Integer, description: 'Internal ID of the calendar attachment'

    type GraphQL::Types::JSON, null: true

    requires_permission 'ticket.agent'

    def resolve(store_internal_id:)
      store, clanek = Svitim::PozvankyPristup.priloha!(store_internal_id, context.current_user, :show?)
      Svitim::Pozvanky.info(store, context.current_user, clanek)
    rescue Svitim::Pozvanky::Chyba, Icalendar::Parser::ParseError
      nil
    end
  end
end
