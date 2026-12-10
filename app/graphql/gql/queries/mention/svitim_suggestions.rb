# Copyright (C) 2012-2026 Zammad Foundation, https://zammad-foundation.org/

# Svitim pro tebe (fork, Filip 10. 12. 2026): „@“ v editoru jako v Outlooku -- nabidka kolegu
# (nahore) a pri odpovedi zakaznikovi i vsech kontaktu ze Zammadu. Vraci JSON (bez codegenu).
module Gql::Queries
  class Mention::SvitimSuggestions < BaseQuery
    description 'Svitim fork: mention suggestions -- agents first, optionally all contacts.'

    argument :query, String, description: 'Name or e-mail to search for'
    argument :group_id, GraphQL::Types::ID, loads: Gql::Types::GroupType, description: 'Ticket group (agents with access)'
    argument :vsichni, Boolean, required: false, description: 'Include all contacts (customers), not only agents'

    type GraphQL::Types::JSON, null: false

    requires_permission 'ticket.agent'

    def resolve(query:, group:, vsichni: false)
      agent_role_ids = Role.with_permissions('ticket.agent').map(&:id)
      kolegove = ::User.search(query: query, group_ids: { group.id => 'read' }, role_ids: agent_role_ids,
                               current_user: context.current_user, limit: 10).to_a
      ostatni = []
      if vsichni
        ids = kolegove.to_set(&:id)
        ostatni = ::User.search(query: query, current_user: context.current_user, limit: 25).to_a
          .reject { |u| ids.include?(u.id) || u.id == 1 || u.email.blank? || !u.active }
          .first(15)
      end
      kolegove.map { |u| polozka(u, true) } + ostatni.map { |u| polozka(u, false) }
    end

    private

    def polozka(user, agent)
      {
        id:          Gql::ZammadSchema.id_from_object(user),
        internalId:  user.id,
        firstname:   user.firstname,
        lastname:    user.lastname,
        fullname:    user.fullname,
        email:       user.email,
        image:       user.image,
        vip:         user.vip,
        active:      user.active,
        outOfOffice: false,
        svitimAgent: agent,
      }
    end
  end
end
