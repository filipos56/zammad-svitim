# Copyright (C) 2012-2026 Zammad Foundation, https://zammad-foundation.org/

# Svitim pro tebe (fork, 30. 11. 2026): ulozit skryte skupiny ze zaskrtavatek nad prehledy
# (viz lib/svitim/group_filter.rb).
module Gql::Mutations
  class Ticket::SvitimHiddenGroups < BaseMutation
    description 'Svitim fork: store groups hidden in the overview group filter.'

    argument :group_ids, [Integer], description: 'Hidden group IDs'

    field :success, Boolean, null: false, description: 'Was the setting stored?'

    requires_permission 'ticket.agent'

    def resolve(group_ids:)
      user = context.current_user
      user.preferences[Svitim::GroupFilter::KEY] = group_ids.map(&:to_i).uniq.sort
      user.save!

      { success: true }
    end
  end
end
