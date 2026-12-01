// Copyright (C) 2012-2026 Zammad Foundation, https://zammad-foundation.org/

// Svitim pro tebe (fork, Filip 1. 12. 2026): uryvky textu u vysledku hledani ticketu.
import { refDebounced } from '@vueuse/core'
import gql from 'graphql-tag'
import { computed, shallowRef, watch, type Ref } from 'vue'

import { getApolloClient } from '#shared/server/apollo/client.ts'

const URYVKY = gql`
  query ticketsSvitimSearchSnippets($ticketInternalIds: [Int!]!, $search: String!) {
    ticketsSvitimSearchSnippets(ticketInternalIds: $ticketInternalIds, search: $search)
  }
`

export const useSvitimUryvky = (
  items: Ref<Record<string, unknown>[]>,
  hledani: Ref<string>,
  zapnuto: Ref<boolean>,
) => {
  const uryvky = shallowRef<Record<string, { text: string; at: string }>>({})

  const klic = computed(() =>
    zapnuto.value
      ? `${hledani.value}|${items.value.map((item) => item.internalId).join(',')}`
      : '',
  )
  const klicPozdeji = refDebounced(klic, 300)

  watch(klicPozdeji, async (novy) => {
    if (!novy) {
      uryvky.value = {}
      return
    }
    const ids = items.value
      .map((item) => Number(item.internalId))
      .filter((id) => id > 0)
      .slice(0, 60)
    if (!ids.length || !hledani.value.trim()) return
    try {
      const vysledek = await getApolloClient().query({
        query: URYVKY,
        variables: { ticketInternalIds: ids, search: hledani.value },
        fetchPolicy: 'no-cache',
      })
      uryvky.value = { ...uryvky.value, ...(vysledek.data?.ticketsSvitimSearchSnippets || {}) }
    } catch {
      // Bez uryvku hledani funguje dal.
    }
  })

  return { uryvky }
}
