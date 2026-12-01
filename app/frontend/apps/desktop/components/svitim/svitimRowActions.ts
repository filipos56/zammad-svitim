// Copyright (C) 2012-2026 Zammad Foundation, https://zammad-foundation.org/

// Svitim pro tebe (fork, 30. 11. 2026): Spam a Smazat v radku prehledu bez potvrzovaciho okna
// (Filip). Radek hned zmizi, nahore je 6 s hlaska s „Vrátit zpět“ -- akce se na serveru provede
// az po uplynuti te doby, do te doby jde vratit. Casovac zije mimo komponentu, takze akce
// probehne, i kdyz operator mezitim odejde z prehledu.

import gql from 'graphql-tag'
import { reactive } from 'vue'

import { NotificationTypes, useNotifications } from '#shared/components/CommonNotifications/index.ts'
import { getApolloClient } from '#shared/server/apollo/client.ts'

import { svitimZavritZalozkuTicketu } from './useSvitimZalozky.ts'

const ODLOZENI_MS = 6000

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

/** Tickety s odlozenou akci -- prehled je nezobrazuje. */
export const svitimPendingTicketIds = reactive(new Set<string>())

const casovace = new Map<string, ReturnType<typeof setTimeout>>()

const removeFromCache = (ticketId: string) => {
  const { cache } = getApolloClient()
  cache.evict({ id: cache.identify({ __typename: 'Ticket', id: ticketId }) })
  cache.gc()
}

const provest = async (druh: 'spam' | 'delete', ticketId: string) => {
  const { notify } = useNotifications()
  const [mutation, field] = druh === 'spam' ? [SPAM, 'ticketSvitimSpam'] : [DELETE, 'ticketSvitimDelete']
  try {
    const result = await getApolloClient().mutate({ mutation, variables: { ticketId } })
    const payload = result.data?.[field]
    if (!payload?.success) throw new Error(payload?.errors?.[0]?.message || 'error')
    removeFromCache(ticketId)
  } catch {
    notify({
      id: `svitim-row-action-${ticketId}`,
      type: NotificationTypes.Error,
      message: __('The action could not be performed.'),
    })
  } finally {
    svitimPendingTicketIds.delete(ticketId)
  }
}

export const svitimRowAction = (druh: 'spam' | 'delete', ticketId: string) => {
  const { notify, removeNotification } = useNotifications()
  const id = `svitim-row-action-${ticketId}`
  if (casovace.has(ticketId)) return

  svitimPendingTicketIds.add(ticketId)
  // Svitim (1. 12. 2026): spam / kos = ticket zmizi i ze zalozek (aktivni zavira detail sam).
  svitimZavritZalozkuTicketu(ticketId)

  const vratit = () => {
    clearTimeout(casovace.get(ticketId))
    casovace.delete(ticketId)
    svitimPendingTicketIds.delete(ticketId)
    removeNotification(id)
  }

  notify({
    id,
    type: NotificationTypes.Success,
    message: druh === 'spam' ? __('Marked as spam.') : __('Ticket deleted.'),
    persistent: true,
    actionLabel: __('Undo'),
    actionCallback: vratit,
    closeLabel: __('Hide'),
  })

  casovace.set(
    ticketId,
    setTimeout(() => {
      casovace.delete(ticketId)
      removeNotification(id)
      provest(druh, ticketId)
    }, ODLOZENI_MS),
  )
}
