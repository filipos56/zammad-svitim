# Copyright (C) 2012-2026 Zammad Foundation, https://zammad-foundation.org/

module Gql::Queries
  class Tickets::ByOverview < BaseQuery
    include Gql::Queries::Tickets::Concerns::ReturnsTicketTypeConnectionType

    description 'Fetch tickets of a given ticket overview'

    argument :overview_id, GraphQL::Types::ID, loads: Gql::Types::OverviewType, description: 'Overview ID'
    argument :order_by, String, required: false, description: 'Set a custom order by'
    argument :order_direction, Gql::Types::Enum::OrderDirectionType, required: false, description: 'Set a custom order direction'
    # Svitim pro tebe (fork, 22. 10. 2026): zaskrtavatka skupin i v mobilu (Podpora / osobni).
    argument :svitim_group_ids, [Integer], required: false, description: 'Show only tickets of these groups (fork)'

    def resolve(overview:, order_by: nil, order_direction: nil, svitim_group_ids: nil)
      # This will fetch tickets with 'overview' permissions, which logically include 'read' permissions.
      tickets = ::Ticket::Overviews.tickets_for_overview(overview, context.current_user, order_by: order_by, order_direction: order_direction)
      svitim_group_ids.nil? ? tickets : tickets&.where(group_id: svitim_group_ids)
    end
  end
end
