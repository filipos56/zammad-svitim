<!-- Copyright (C) 2012-2026 Zammad Foundation, https://zammad-foundation.org/ -->

<!-- Svitim pro tebe (fork, 30. 11. 2026): na konci radku v prehledu ikony Spam a Smazat (Filip).
     Spam = uzavrit se stitkem "spam" + zablokovat odesilatele (domenu, u verejnych schranek adresu).
     Smazat = natrvalo, jen spravce. Obe po potvrzeni; radek hned zmizi (polling prehled pak srovna). -->
<script setup lang="ts">
import gql from 'graphql-tag'

import { NotificationTypes, useNotifications } from '#shared/components/CommonNotifications/index.ts'
import { useConfirmation } from '#shared/composables/useConfirmation.ts'
import { getApolloClient } from '#shared/server/apollo/client.ts'
import { useSessionStore } from '#shared/stores/session.ts'

import CommonButton from '#desktop/components/CommonButton/CommonButton.vue'

const props = defineProps<{
  ticket: { id: string; title?: string | null }
}>()

const SPAM = gql`
  mutation ticketSvitimSpam($ticketId: ID!) {
    ticketSvitimSpam(ticketId: $ticketId) {
      success
      blocked
      errors {
        message
      }
    }
  }
`
const DELETE = gql`
  mutation ticketSvitimDelete($ticketId: ID!) {
    ticketSvitimDelete(ticketId: $ticketId) {
      success
      errors {
        message
      }
    }
  }
`

const session = useSessionStore()
const canDelete = session.hasPermission('admin')

const { waitForConfirmation } = useConfirmation()
const { notify } = useNotifications()

// ID ticketu se bere v okamziku kliknuti: behem potvrzovaciho dialogu se radky prehledu
// mohou preskladat a komponenta pak patri jinemu ticketu (test 30. 11. -- spam sel na jiny ticket).
const removeRow = (ticketId: string) => {
  const { cache } = getApolloClient()
  cache.evict({ id: cache.identify({ __typename: 'Ticket', id: ticketId }) })
  cache.gc()
}

const run = async (mutation: typeof SPAM, field: string, ticketId: string) => {
  try {
    const result = await getApolloClient().mutate({ mutation, variables: { ticketId } })
    const payload = result.data?.[field]
    if (!payload?.success) throw new Error(payload?.errors?.[0]?.message || 'error')
    return payload
  } catch (error) {
    notify({
      id: 'svitim-row-action',
      type: NotificationTypes.Error,
      message: __('The action could not be performed.'),
    })
    return null
  }
}

const markSpam = async () => {
  const ticketId = props.ticket.id
  const confirmed = await waitForConfirmation(
    __('Mark as spam? The ticket will be closed and the sender blocked.'),
    { headerTitle: __('Spam'), buttonLabel: __('Mark as spam'), buttonVariant: 'danger' },
  )
  if (!confirmed) return

  const payload = await run(SPAM, 'ticketSvitimSpam', ticketId)
  if (!payload) return
  removeRow(ticketId)
  notify({
    id: 'svitim-row-action',
    type: NotificationTypes.Success,
    message: payload.blocked ? __('Marked as spam, blocked: %s') : __('Marked as spam.'),
    messagePlaceholder: payload.blocked ? [payload.blocked] : undefined,
  })
}

const remove = async () => {
  const ticketId = props.ticket.id
  const confirmed = await waitForConfirmation(
    __('Delete this ticket permanently? This cannot be undone.'),
    { headerTitle: __('Delete ticket'), buttonLabel: __('Delete'), buttonVariant: 'danger' },
  )
  if (!confirmed) return

  if (!(await run(DELETE, 'ticketSvitimDelete', ticketId))) return
  removeRow(ticketId)
  notify({ id: 'svitim-row-action', type: NotificationTypes.Success, message: __('Ticket deleted.') })
}
</script>

<template>
  <div class="flex items-center justify-center gap-1" @click.stop @keydown.stop>
    <CommonButton
      v-tooltip="$t('Mark as spam')"
      :aria-label="$t('Mark as spam')"
      icon="exclamation-triangle"
      size="small"
      variant="neutral"
      @click="markSpam"
    />
    <CommonButton
      v-if="canDelete"
      v-tooltip="$t('Delete ticket')"
      :aria-label="$t('Delete ticket')"
      icon="trash3"
      size="small"
      variant="neutral"
      @click="remove"
    />
  </div>
</template>
