<!-- Copyright (C) 2012-2026 Zammad Foundation, https://zammad-foundation.org/ -->

<script setup lang="ts">
import gql from 'graphql-tag'
import { computed, ref, toRef, watch } from 'vue'

import { useTicketView } from '#shared/entities/ticket/composables/useTicketView.ts'
import { getApolloClient } from '#shared/server/apollo/client.ts'
import { useApplicationStore } from '#shared/stores/application.ts'

import CommonTicketEscalationIndicator from '#desktop/components/CommonTicketEscalationIndicator/CommonTicketEscalationIndicator.vue'
import CommonTicketPriorityIndicator from '#desktop/components/CommonTicketPriorityIndicator/CommonTicketPriorityIndicator.vue'
import CommonTicketStateIndicator from '#desktop/components/CommonTicketStateIndicator/CommonTicketStateIndicator.vue'
import ChecklistBadgeList from '#desktop/pages/ticket/components/TicketDetailView/TicketDetailTopBar/components/TicketInformationFull/TicketInformationBadgeList/ChecklistBadgeList.vue'
import { useTicketInformation } from '#desktop/pages/ticket/composables/useTicketInformation.ts'

const { ticket } = useTicketInformation()

const config = toRef(useApplicationStore(), 'config')

const { isTicketAgent } = useTicketView(ticket)

const isChecklistFeatureEnabled = computed(() => !!config.value.checklist)

// Svitim (Filip 1. 12. 2026): stitek „v kopii“ -- operator je v posledni prichozi zprave jen v Kopii.
const svitimVKopii = ref(false)
const SVITIM_CC = gql`
  query ticketSvitimCc($ticketInternalId: Int!) {
    ticketSvitimCc(ticketInternalId: $ticketInternalId)
  }
`
watch(
  () => (isTicketAgent.value && ticket.value ? `${ticket.value.internalId}|${ticket.value.updatedAt}` : ''),
  async (klic) => {
    if (!klic || !ticket.value) return
    try {
      const vysledek = await getApolloClient().query({
        query: SVITIM_CC,
        variables: { ticketInternalId: ticket.value.internalId },
        fetchPolicy: 'no-cache',
      })
      svitimVKopii.value = !!vysledek.data?.ticketSvitimCc
    } catch {
      svitimVKopii.value = false
    }
  },
  { immediate: true },
)
</script>

<template>
  <div v-if="ticket" class="flex max-w-full flex-wrap items-center gap-2.5 text-nowrap *:h-7">
    <CommonTicketEscalationIndicator v-if="isTicketAgent" :ticket="ticket" has-popover />

    <CommonTicketStateIndicator :color-code="ticket.stateColorCode" :label="ticket.state.name" />

    <CommonTicketPriorityIndicator v-if="isTicketAgent" :priority="ticket.priority" />

    <CommonBadge variant="tertiary" class="uppercase">
      <CommonDateTime :date-time="ticket.createdAt" absolute-format="date" class="ms-1">
        <template #prefix>
          {{ $t('Created') }}
        </template>
      </CommonDateTime>
    </CommonBadge>

    <CommonBadge v-if="svitimVKopii" variant="tertiary" class="uppercase">
      {{ $t('In copy') }}
    </CommonBadge>

    <ChecklistBadgeList v-if="isTicketAgent && isChecklistFeatureEnabled" />
  </div>
</template>
