# Copyright (C) 2012-2026 Zammad Foundation, https://zammad-foundation.org/

# Svitim (fork, 3. 12. 2026): nalezeni prilohy .ics a kontrola, ze operator smi ticket videt / menit.
module Svitim
  module PozvankyPristup
    module_function

    def priloha!(store_id, user, opravneni)
      store = ::Store.find(store_id)
      raise Svitim::Pozvanky::Chyba, 'not an article attachment' if ::Store::Object.find_by(id: store.store_object_id)&.name != 'Ticket::Article'

      clanek = ::Ticket::Article.find(store.o_id)
      raise Exceptions::Forbidden if !TicketPolicy.new(user, clanek.ticket).public_send(opravneni)

      [store, clanek]
    end
  end
end
