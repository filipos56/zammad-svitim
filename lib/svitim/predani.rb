# Copyright (C) 2012-2026 Zammad Foundation, https://zammad-foundation.org/

# Svitim pro tebe (fork, Filip 11. 12. 2026): predavani ticketu.
#  - Uzavreny ticket nejde predat jine osobe ani skupine (Skupina a Vlastnik jsou ve formulari
#    zamcene s hlaskou, server zmenu odmitne). Nejdriv ho operator prepne na Otevreno.
#  - Ticket lze hodit do osobni skupiny kolegy (operatori maji do cizich osobnich skupin jen pravo
#    „create“ = vlozit, ne cist). Vlastnikem se automaticky stane majitel te osobni skupiny.
module Svitim
  module Predani
    ZPRAVA = 'Uzavřený ticket nejde předat jiné osobě ani skupině. Nejdřív ho přepni na Otevřeno.'.freeze

    class Chyba < StandardError; end

    def self.uzavreny?(stav)
      stav&.state_type&.name == 'closed'
    end

    # Ticket je ulozeny jako uzavreny a uzavreny i zustava.
    def self.zamceno?(ticket, novy_stav)
      uzavreny?(ticket.state) && uzavreny?(novy_stav || ticket.state)
    end

    # Majitel osobni skupiny = jediny aktivni operator s plnym pristupem.
    def self.majitel_skupiny(group_id)
      return if !Svitim::Vlastnik.osobni_skupina?(group_id)

      lide = ::User.group_access(group_id.to_i, 'full').select { |u| u.active && u.id > 1 && u.permissions?('ticket.agent') }
      lide.size == 1 ? lide.first : nil
    end

    def self.id_z(data, klic)
      return data[klic]&.id if data.key?(klic)

      klic_id = :"#{klic}_id"
      return data[klic_id] if data.key?(klic_id)

      :nezmeneno
    end

    # Service::Ticket::Update (GraphQL ticketUpdate z PC i mobilu, hromadna uprava).
    def self.zkontroluj!(user, ticket, data)
      return if data.nil? || !user&.permissions?('ticket.agent')

      data = data.to_h.symbolize_keys
      novy_stav = data[:state] || (data[:state_id] && ::Ticket::State.find_by(id: data[:state_id]))
      return if !zamceno?(ticket, novy_stav)

      skupina = id_z(data, :group)
      vlastnik = id_z(data, :owner)
      zmena_skupiny = skupina != :nezmeneno && skupina.present? && skupina.to_i != ticket.group_id
      zmena_vlastnika = vlastnik != :nezmeneno && (vlastnik.presence || 1).to_i != ticket.owner_id.to_i
      raise Chyba, ZPRAVA if zmena_skupiny || zmena_vlastnika
    end

    # FormUpdater::Updater::Ticket::Edit: zamek u uzavreneho ticketu + predvyplneni vlastnika.
    def self.formular!(ticket, data, pole, user)
      return if !ticket || !user&.permissions?('ticket.agent')

      pole['group_id'] ||= {}
      pole['owner_id'] ||= {}
      novy_stav = data['state_id'].present? ? ::Ticket::State.find_by(id: data['state_id']) : nil

      if zamceno?(ticket, novy_stav)
        %w[group_id owner_id].each do |f|
          pole[f][:disabled] = true
          pole[f][:help] = ZPRAVA
        end
        pole['group_id'][:value] = ticket.group_id if data['group_id'].present? && data['group_id'].to_i != ticket.group_id
        if data.key?('owner_id') && (data['owner_id'].presence || 1).to_i != ticket.owner_id.to_i
          pole['owner_id'][:value] = ticket.owner_id.to_i > 1 ? ticket.owner_id : nil
        end
        return
      end

      pole['group_id'][:help] = nil
      pole['owner_id'][:help] = nil

      gid = data['group_id'].to_i
      return if gid.zero? || gid == ticket.group_id

      majitel = majitel_skupiny(gid)
      return if !majitel

      pole['owner_id'][:value] = majitel.id
      pole['owner_id'][:help] = "Osobní skupina – vlastníkem bude #{majitel.fullname}."
    end
  end
end
