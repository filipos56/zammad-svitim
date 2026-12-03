# Copyright (C) 2012-2026 Zammad Foundation, https://zammad-foundation.org/

# Svitim pro tebe (fork, 3. 12. 2026): odpoved na pozvanku na schuzku -- viz lib/svitim/pozvanky.rb.
module Gql::Mutations
  class Ticket::SvitimInvitationRespond < BaseMutation
    description 'Svitim fork: respond to a meeting invitation (calendar + reply to organizer).'

    argument :store_internal_id, Integer, description: 'Internal ID of the calendar attachment'
    argument :akce, String, description: 'prijmout_odpoved | prijmout_bez | odmitnout | odmitnout_navrh | odstranit'
    argument :poznamka, String, required: false, description: 'Optional note for the organizer'
    argument :navrh_od, String, required: false, description: 'Proposed new start (ISO 8601)'
    argument :navrh_do, String, required: false, description: 'Proposed new end (ISO 8601)'

    field :success, Boolean, null: false, description: 'Was it done?'
    field :zprava, String, description: 'Error message for the agent'

    requires_permission 'ticket.agent'

    def resolve(store_internal_id:, akce:, poznamka: nil, navrh_od: nil, navrh_do: nil)
      store, clanek = Svitim::PozvankyPristup.priloha!(store_internal_id, context.current_user, :update?)
      Svitim::Pozvanky.odpovedet(store, context.current_user, clanek, akce, poznamka:, navrh_od:, navrh_do:)
      { success: true }
    rescue Svitim::Pozvanky::Chyba => e
      { success: false, zprava: e.message }
    rescue => e
      Rails.logger.error "Svitim pozvanka: #{e.class}: #{e.message}"
      { success: false, zprava: "#{e.class}: #{e.message}"[0, 300] }
    end
  end
end
