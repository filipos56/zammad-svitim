<!-- Copyright (C) 2012-2026 Zammad Foundation, https://zammad-foundation.org/ -->

<script setup lang="ts">
import { useEventListener, whenever } from '@vueuse/core'
import { computed } from 'vue'

import { useSessionStore } from '#shared/stores/session.ts'
import emitter from '#shared/utils/emitter.ts'

import CommonButton from '#desktop/components/CommonButton/CommonButton.vue'
import OnlineNotification from '#desktop/components/layout/LayoutSidebar/LeftSidebar/LeftSidebarHeader/OnlineNotification.vue'
import QuickSearchInput from '#desktop/components/Search/QuickSearch/QuickSearchInput/QuickSearchInput.vue'

interface Props {
  collapsed?: boolean
}

defineProps<Props>()

const searchValue = defineModel<string>('search', {
  required: true,
})

const isSearchActive = defineModel<boolean>('search-active', {
  default: false,
})

whenever(
  () => !isSearchActive.value,
  () => {
    emitter.emit('close-popover')
  },
)

const { hasPermission } = useSessionStore()

const isTicketAgent = computed(() => hasPermission('ticket.agent') ?? false)

// Svitim (Filip 1. 12. 2026): sipka dopredu (zpet ma okno aplikace) a zkratky Ctrl+Z = zpet,
//   Ctrl+Y = dopredu -- jen mimo textova pole, tam Ctrl+Z / Ctrl+Y dal vraci psani.
const dopredu = () => window.history.forward()
useEventListener(document, 'keydown', (ev: KeyboardEvent) => {
  if (!(ev.ctrlKey || ev.metaKey) || ev.altKey || ev.shiftKey) return
  const klavesa = ev.key.toLowerCase()
  if (klavesa !== 'z' && klavesa !== 'y') return
  const cil = ev.target as HTMLElement | null
  if (
    cil?.isContentEditable ||
    cil?.closest?.('[contenteditable="true"], input, textarea, select') ||
    (window.getSelection()?.toString() ?? '') !== ''
  )
    return
  ev.preventDefault()
  if (klavesa === 'z') window.history.back()
  else window.history.forward()
})
</script>

<template>
  <header class="flex gap-2 rounded-t-lg" :class="{ 'justify-center': collapsed }">
    <CommonButton
      v-if="!collapsed"
      v-tooltip="$t('Forward (Ctrl+Y)')"
      :aria-label="$t('Forward (Ctrl+Y)')"
      class="shrink-0 self-center"
      icon="arrow-right"
      size="medium"
      variant="neutral"
      @click="dopredu"
    />
    <QuickSearchInput
      v-if="!collapsed"
      v-model="searchValue"
      v-model:search-active="isSearchActive"
      class="grow"
    />

    <component
      :is="isTicketAgent ? OnlineNotification : 'div'"
      v-show="!isSearchActive"
      class="flex items-center justify-center"
      :class="{ 'ltr:ml-auto rtl:mr-auto': !collapsed }"
    >
      <!--  :TODO Add custom branding  -->
      <CommonIcon name="logo" class="z-10 block h-9 w-9" />
    </component>
  </header>
</template>
