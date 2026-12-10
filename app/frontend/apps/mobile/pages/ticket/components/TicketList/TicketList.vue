<!-- Copyright (C) 2012-2026 Zammad Foundation, https://zammad-foundation.org/ -->

<script setup lang="ts">
import { useInfiniteScroll } from '@vueuse/core'
import { computed, ref, watch, watchEffect } from 'vue'

import { usePagination } from '#shared/composables/usePagination.ts'
import { useSvitimGroupFilter } from '#shared/entities/ticket/svitim/groups.ts'
import type { EnumOrderDirection } from '#shared/graphql/types.ts'
import { QueryHandler } from '#shared/server/apollo/handler/index.ts'
import { getFocusableElements } from '#shared/utils/getFocusableElements.ts'
import { edgesToArray } from '#shared/utils/helpers.ts'

import CommonLoader from '#mobile/components/CommonLoader/CommonLoader.vue'
import TicketItem from '#mobile/components/Ticket/TicketItem.vue'

import { useTicketsByOverviewSlimQuery } from '../../graphql/queries/ticketsByOverviewSlim.api.ts'
import { useSvitimTicketsSeen } from '../../svitim/seen.ts'

interface Props {
  overviewId: string
  overviewTicketCount?: number
  maxCount: number
  orderBy: string
  hiddenColumns: string[]
  orderDirection: EnumOrderDirection
}

const props = defineProps<Props>()
const emit = defineEmits<{
  refetch: [status: boolean]
}>()
const TICKETS_COUNT = 10

// Svitim pro tebe (fork, 22. 10. 2026): zaskrtavatka skupin (Podpora / osobni) a kanal ticketu
// (pole „kanal“ v objectAttributeValues) pro barevny prouzek -- stejne jako na pocitaci.
const { groupIds: svitimGroupIds } = useSvitimGroupFilter()

const ticketsQueryVariables = computed(() => {
  return {
    pageSize: TICKETS_COUNT,
    overviewId: props.overviewId,
    orderBy: props.orderBy,
    orderDirection: props.orderDirection,
    showUpdatedBy: !props.hiddenColumns.includes('updated_by'),
    showPriority: !props.hiddenColumns.includes('priority'),
    withObjectAttributes: true,
    ...(svitimGroupIds.value ? { svitimGroupIds: svitimGroupIds.value } : {}),
  }
})

const ticketsQuery = new QueryHandler(
  // Svitim (10. 12. 2026): po navratu do prehledu (napr. po uzavreni ticketu) vzdy nacist znovu ze
  //   serveru -- s 'cache-first' zustaval uzavreny ticket v „otevrenych“. Cache se ukaze hned.
  useTicketsByOverviewSlimQuery(ticketsQueryVariables, {
    fetchPolicy: 'cache-and-network',
    nextFetchPolicy: 'cache-first',
  }),
)

const ticketsResult = ticketsQuery.result()
const loading = ticketsQuery.loadingWithoutCachedResult()

watchEffect(() => {
  emit('refetch', loading.value && !!ticketsResult.value)
})

const tickets = computed(() => edgesToArray(ticketsResult.value?.ticketsByOverview))

// Svitim pro tebe (fork): neprectene tucne, kanal a osobni skupina barevnym prouzkem vlevo.
const { isUnread, toggleRead } = useSvitimTicketsSeen(tickets)

const svitimBar = (ticket: (typeof tickets.value)[number]) => {
  if (ticket.group?.name && ticket.group.name !== 'Podpora') return 'bg-[#a855f7]'
  const kanal = ticket.objectAttributeValues?.find((value) => value.attribute?.name === 'kanal')?.value
  if (kanal === 'chat') return 'bg-[#38bdf8]'
  if (kanal === 'phone') return 'bg-[#22c55e]'
  return 'bg-[#f59e0b]'
}

const totalCount = computed(() => ticketsResult.value?.ticketsByOverview.totalCount || 0)

const pagination = usePagination(ticketsQuery, 'ticketsByOverview', TICKETS_COUNT)

// Refetch tickets, when the ticket count for the current overview changed.
watch(
  () => props.overviewTicketCount,
  (overviewTicketCount) => {
    if (overviewTicketCount !== totalCount.value) {
      ticketsQuery.refetch({
        ...ticketsQueryVariables.value,
        pageSize: TICKETS_COUNT * pagination.currentPage,
      })
    }
  },
)

const canLoadMore = computed(() => {
  return (
    !pagination.loadingNewPage &&
    !loading.value &&
    pagination.hasNextPage &&
    tickets.value.length < props.maxCount
  )
})

const mainElement = ref<HTMLElement>()

const loadMore = async () => {
  const links = getFocusableElements(mainElement.value)
  const lastLink = links[links.length - 2]
  await pagination.fetchNextPage()
  lastLink?.focus({ preventScroll: true })
}

useInfiniteScroll(
  window.document,
  async () => {
    if (canLoadMore.value) {
      await pagination.fetchNextPage()
    }
  },
  // distance is needed for iOS Safari, where infinite scroll is not triggered unless
  // it's at the bery bottom of the page, which is hard to achieve with their "bouncy" scroll
  { distance: 150 },
)
</script>

<template>
  <CommonLoader :loading="loading">
    <section
      v-if="tickets.length"
      ref="mainElement"
      :aria-label="$t('%s tickets found', tickets.length)"
      aria-live="polite"
      :aria-busy="loading"
    >
      <CommonLink
        v-for="ticket in tickets"
        :key="ticket.id"
        :link="`/tickets/${ticket.internalId}`"
      >
        <TicketItem
          :entity="ticket"
          :unread="isUnread(ticket)"
          :bar-class="svitimBar(ticket)"
          @toggle-read="toggleRead(ticket)"
        />
      </CommonLink>
      <div v-if="canLoadMore" class="mb-4 px-3">
        <FormKit
          wrapper-class="mt-4 text-base flex grow justify-center items-center"
          input-class="py-2 px-4 w-full h-14 text-white formkit-variant-primary:bg-gray-500 rounded-xl select-none"
          type="submit"
          name="load_more"
          @click="loadMore"
        >
          {{ $t('Load %s more', TICKETS_COUNT) }}
        </FormKit>
      </div>
    </section>
    <CommonLoader v-if="pagination.loadingNewPage" loading class="mt-4" />
    <div v-if="!tickets.length" aria-live="polite" class="px-4 py-3 text-center text-base">
      {{ $t('No entries') }}
    </div>
    <div
      v-else-if="tickets.length >= maxCount && totalCount > maxCount"
      class="px-4 py-3 text-center text-sm"
      aria-live="polite"
    >
      {{
        $t(
          'The limit of %s displayable tickets was reached (%s remaining)',
          maxCount,
          totalCount - tickets.length,
        )
      }}
    </div>
  </CommonLoader>
</template>
