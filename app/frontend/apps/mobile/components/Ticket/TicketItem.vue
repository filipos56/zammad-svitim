<!-- Copyright (C) 2012-2026 Zammad Foundation, https://zammad-foundation.org/ -->

<script setup lang="ts">
import { computed, toRef } from 'vue'

import CommonTicketPriorityIndicator from '#mobile/components/CommonTicketPriorityIndicator/CommonTicketPriorityIndicator.vue'
import CommonTicketStateIndicator from '#mobile/components/CommonTicketStateIndicator/CommonTicketStateIndicator.vue'
import { useEditedBy } from '#mobile/composables/useEditedBy.ts'

import { type TicketItemData } from './types.ts'

export interface Props {
  entity: TicketItemData
  // Svitim pro tebe (fork, 22. 10. 2026): neprectene (oranzovy podklad) a prouzek kanalu / osobni.
  unread?: boolean
  barClass?: string
}

const props = defineProps<Props>()

// Svitim (30. 11. 2026): klik na prouzek vlevo prepina prectene / neprectene (Filip).
const emit = defineEmits<{
  toggleRead: []
}>()

const { stringUpdated } = useEditedBy(toRef(props, 'entity'))

const customer = computed(() => {
  const { customer } = props.entity
  if (!customer) return ''
  const { fullname } = customer
  if (fullname === '-') return ''
  return fullname
})
</script>

<template>
  <div
    class="relative flex cursor-pointer ltr:pr-3 rtl:pl-3"
    :class="{ 'bg-gradient-to-r from-[#f59e0b]/25 to-transparent': unread }"
    :data-svitim-unread="unread ? 'true' : undefined"
  >
    <!-- Svitim (30. 11. 2026): prouzek = neprecteny ticket (barva podle zdroje); siroky klikaci
         pas (24 px) prepina prectene / neprectene, aby se dal na mobilu trefit prstem. -->
    <button
      v-if="barClass !== undefined"
      type="button"
      class="absolute inset-y-0 z-10 w-6 ltr:left-0 rtl:right-0"
      :aria-label="unread ? $t('Mark as read') : $t('Mark as unread')"
      @click.prevent.stop="emit('toggleRead')"
    >
      <span
        class="absolute inset-y-0 w-1 ltr:left-0 rtl:right-0"
        :class="unread ? barClass || 'bg-[#f59e0b]' : 'bg-white/10'"
        aria-hidden="true"
      />
    </button>
    <div class="flex w-14 items-center justify-center">
      <CommonIcon
        v-if="entity.aiAgentRunning"
        role="status"
        :aria-label="$t('Currently processing this ticket…')"
        size="small"
        name="check-circle-no-ai"
      />
      <CommonTicketStateIndicator
        v-else
        :color-code="entity.stateColorCode"
        :label="entity.state.name"
      />
    </div>
    <div
      class="flex flex-1 items-center gap-1 overflow-hidden border-b border-white/10 py-3 text-gray-100 ltr:pr-2 rtl:pl-2"
    >
      <div class="flex-1 truncate">
        <span>
          #{{ entity.number }}
          <template v-if="customer">
            ·
            {{ customer }}
          </template>
        </span>
        <span
          class="mb-1 line-clamp-3 text-lg leading-5 whitespace-normal"
          :class="unread ? 'font-extrabold text-white' : 'font-bold'"
        >
          <slot>
            {{ entity.title }}
          </slot>
        </span>
        <div v-if="stringUpdated" data-test-id="stringUpdated" class="truncate text-gray">
          {{ stringUpdated }}
        </div>
      </div>
      <CommonTicketPriorityIndicator :priority="entity.priority" />
    </div>
  </div>
</template>
