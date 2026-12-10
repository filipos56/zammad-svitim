# Copyright (C) 2012-2026 Zammad Foundation, https://zammad-foundation.org/

# Svitim pro tebe (fork, Filip 10. 12. 2026): pole „Kanál“ (sloupec v prehledech) podle prvni zpravy
#   ticketu. Driv ho plnil jen trigger pri zalozeni -- prevod posty (import) triggery vypina, proto
#   ho 41 tisic prevedenych ticketu nemelo. Ted se doplni vzdy, i pri importu.
module Svitim
  module Kanal
    TYPY = { 'email' => 'email', 'phone' => 'phone', 'web' => 'web', 'chat' => 'chat' }.freeze

    def self.po_clanku(article)
      ticket = article.ticket
      return if !ticket || !ticket.has_attribute?(:kanal) || ticket.kanal.present?

      hodnota = TYPY[article.type&.name]
      return if !hodnota

      ticket.update_columns(kanal: hodnota) # rubocop:disable Rails/SkipsModelValidations
    end
  end
end
