# Copyright (C) 2012-2026 Zammad Foundation, https://zammad-foundation.org/

# Svitim pro tebe (fork, Filip 2. 12. 2026): ikona „Uzavřít“ v radku prehledu ticketu.
# Stejna brana stitku jako zlute tlacitko v detailu: ve skupine Podpora jde ticket uzavrit,
# az kdyz jsou vyplnene stitky (jinak vrati blocked: true a ticket zustane otevreny).
module Gql::Mutations
  class Ticket::SvitimClose < BaseMutation
    description 'Svitim fork: close ticket from the overview (respects the tag gate of group Podpora).'

    argument :ticket_id, GraphQL::Types::ID, loads: Gql::Types::TicketType, description: 'Ticket to close'

    field :success, Boolean, null: false, description: 'Was the ticket closed?'
    field :blocked, Boolean, null: false, description: 'Closing blocked because ticket labels are missing'

    requires_permission 'ticket.agent'

    SKUPINA_PODPORA = 'Podpora'.freeze
    STITKY = %w[stav_zakaznika tema dotaz_pred_nakupem typ_produktu zna_pojem typ_chytreho_osvetleni].freeze

    def resolve(ticket:)
      Pundit.authorize(context.current_user, ticket, :update?)

      if ticket.group&.name == SKUPINA_PODPORA && STITKY.any? { |pole| ticket.respond_to?(pole) && ticket.public_send(pole).blank? }
        return { success: false, blocked: true }
      end

      ticket.with_lock do
        ticket.state = ::Ticket::State.find_by(name: 'closed')
        ticket.save!
      end

      { success: true, blocked: false }
    end
  end
end
