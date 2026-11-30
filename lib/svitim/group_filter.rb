# Copyright (C) 2012-2026 Zammad Foundation, https://zammad-foundation.org/

# Svitim pro tebe (fork, 30. 11. 2026): zaskrtavatka skupin (Podpora / Filip – osobní) nad
# prehledy. Skryte skupiny jsou v nastaveni uzivatele (preferences['svitim_skryte_skupiny']),
# takze plati na pocitaci i v mobilu a pocitaji se z nich i pocty ticketu u prehledu.
module Svitim
  module GroupFilter
    KEY = 'svitim_skryte_skupiny'.freeze

    def self.hidden_ids(user)
      Array(user&.preferences&.dig(KEY)).map(&:to_i).uniq.sort
    end

    def self.apply(scope, user)
      hidden = hidden_ids(user)
      hidden.empty? ? scope : scope.where.not(group_id: hidden)
    end

    def self.cache_suffix(user)
      hidden = hidden_ids(user)
      hidden.empty? ? '' : "-svitim:#{user.id}:#{hidden.join('.')}"
    end
  end
end
