// Copyright (C) 2012-2026 Zammad Foundation, https://zammad-foundation.org/

// Svitim pro tebe (fork, 22. 10. 2026): zaskrtavatka skupin nad prehledy ticketu.
// Filip chce Podporu i svou osobni postu v jednech prehledech a jen si zaskrtavat, co vidi.
// Od 30. 11. 2026 se SKRYTE skupiny ukladaji na server (nastaveni uzivatele): plati pro
// pocitac i mobil a server podle nich pocita i pocty ticketu u prehledu. Seznam ticketu
// filtruje server (argument svitimGroupIds), takze sedi i strankovani.

import gql from 'graphql-tag'
import { computed, ref, shallowRef } from 'vue'

import { getApolloClient } from '#shared/server/apollo/client.ts'

interface SvitimGroup {
  id: number
  name: string
}

const GROUPS_QUERY = gql`
  query ticketsSvitimGroups {
    ticketsSvitimGroups
  }
`

const HIDDEN_MUTATION = gql`
  mutation ticketSvitimHiddenGroups($groupIds: [Int!]!) {
    ticketSvitimHiddenGroups(groupIds: $groupIds) {
      success
    }
  }
`

// Dotazy s pocty ticketu u prehledu (pocitac i mobil) -- po zmene zaskrtnuti hned znovu.
const COUNT_QUERIES = ['overviewsWithCachedCount', 'ticketOverviewTicketCount', 'ticketOverviews']

const groups = shallowRef<SvitimGroup[]>([])
const hiddenGroupIds = ref<number[]>([])
let loaded = false

const loadGroups = () => {
  if (loaded) return
  loaded = true

  getApolloClient()
    .query({ query: GROUPS_QUERY, fetchPolicy: 'network-only' })
    .then((result) => {
      const data = result.data?.ticketsSvitimGroups
      // Starsi server vracel jen pole skupin.
      groups.value = (Array.isArray(data) ? data : data?.groups) ?? []
      hiddenGroupIds.value = Array.isArray(data) ? [] : (data?.hidden ?? [])
    })
    .catch(() => {
      loaded = false
    })
}

const saveHidden = async () => {
  try {
    await getApolloClient().mutate({
      mutation: HIDDEN_MUTATION,
      variables: { groupIds: hiddenGroupIds.value },
    })
  } finally {
    getApolloClient()
      .refetchQueries({ include: COUNT_QUERIES })
      .catch(() => undefined)
  }
}

export const useSvitimGroupFilter = () => {
  loadGroups()

  // Zaskrtavatka maji smysl jen pri vic nez jedne skupine.
  const showFilter = computed(() => groups.value.length > 1)

  // undefined = bez filtru (vse), jinak seznam viditelnych skupin.
  const groupIds = computed(() => {
    if (!showFilter.value) return undefined

    const visible = groups.value.map((group) => group.id).filter((id) => !hiddenGroupIds.value.includes(id))
    if (visible.length === groups.value.length || visible.length === 0) return undefined

    return visible
  })

  const isVisible = (id: number) => !hiddenGroupIds.value.includes(id)

  // Posledni zaskrtnutou skupinu vypnout nejde, prehled by byl prazdny.
  const isLastVisible = (id: number) =>
    isVisible(id) && groups.value.filter((group) => isVisible(group.id)).length <= 1

  const toggle = (id: number) => {
    if (isLastVisible(id)) return

    hiddenGroupIds.value = isVisible(id)
      ? [...hiddenGroupIds.value, id]
      : hiddenGroupIds.value.filter((hiddenId) => hiddenId !== id)

    saveHidden()
  }

  return { groups, showFilter, groupIds, isVisible, isLastVisible, toggle }
}
