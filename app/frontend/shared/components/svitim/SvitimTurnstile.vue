<!-- Copyright (C) 2012-2026 Zammad Foundation, https://zammad-foundation.org/ -->

<!-- Svitim pro tebe (fork, 6. 11. 2026): Cloudflare Turnstile na prihlasovaci strance
     (pocitac i mobil). Bez nastaveneho klice (svitim_turnstile_site_key) se nic nezobrazi. -->
<script setup lang="ts">
import { computed, onBeforeUnmount, onMounted, useTemplateRef } from 'vue'

import {
  removeSvitimTurnstile,
  renderSvitimTurnstile,
} from '#shared/composables/svitim/turnstile.ts'
import { useApplicationStore } from '#shared/stores/application.ts'

const application = useApplicationStore()
const siteKey = computed(
  () => (application.config as Record<string, unknown>).svitim_turnstile_site_key as string | undefined,
)

const element = useTemplateRef<HTMLDivElement>('turnstile')

onMounted(() => {
  if (!siteKey.value || !element.value) return
  renderSvitimTurnstile(element.value, siteKey.value).catch(() => undefined)
})

onBeforeUnmount(removeSvitimTurnstile)
</script>

<template>
  <div v-if="siteKey" ref="turnstile" class="flex min-h-[65px] justify-center" />
</template>
