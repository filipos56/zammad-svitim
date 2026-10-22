<!-- Copyright (C) 2012-2026 Zammad Foundation, https://zammad-foundation.org/ -->

<!-- Svitim pro tebe (fork, 22. 10. 2026): Kalendář a upozornění na chat i v mobilu
     (na počítači jsou vlevo dole v SvitimMenu.vue). -->
<script setup lang="ts">
import { useSvitimChatNotifications } from '#shared/composables/svitim/useSvitimChatNotifications.ts'

const KALENDAR_URL = 'https://svit.musilda.com/apps/calendar/'

const { supported, active, permission, toggle } = useSvitimChatNotifications({ poll: false })
</script>

<template>
  <section class="mb-6 flex flex-col overflow-hidden rounded-xl bg-gray-500 text-base">
    <a
      :href="KALENDAR_URL"
      target="_blank"
      rel="noopener"
      class="flex items-center gap-3 border-b border-white/10 px-3 py-3"
      data-test-id="svitim-calendar-link"
    >
      <span class="flex h-8 w-8 items-center justify-center rounded-lg bg-blue">
        <CommonIcon name="calendar" size="small" decorative />
      </span>
      <span class="flex-1">{{ $t('Calendar') }}</span>
      <CommonIcon name="external-link" size="small" decorative />
    </a>
    <button
      v-if="supported"
      type="button"
      class="flex items-center gap-3 px-3 py-3 text-left"
      data-test-id="svitim-chat-notifications-toggle"
      @click="toggle"
    >
      <span class="flex h-8 w-8 items-center justify-center rounded-lg" :class="active ? 'bg-green' : 'bg-gray-400'">
        <CommonIcon name="chat" size="small" decorative />
      </span>
      <span class="flex-1">
        {{
          permission === 'denied'
            ? $t('Chat notifications are blocked in the browser settings')
            : active
              ? $t('Chat notifications are on (click to turn off)')
              : $t('Turn on chat notifications')
        }}
      </span>
    </button>
  </section>
</template>
