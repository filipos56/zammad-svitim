<!-- Copyright (C) 2012-2026 Zammad Foundation, https://zammad-foundation.org/ -->

<!-- Svitim pro tebe (fork, 22. 10. 2026): vyskakovaci upozorneni na novou zpravu v chatu i v mobilu.
     Bezi po celou dobu, co je aplikace otevrena; zapina se na uvodni obrazovce. -->
<script setup lang="ts">
import { useSvitimChatNotifications } from '#shared/composables/svitim/useSvitimChatNotifications.ts'

useSvitimChatNotifications()
</script>

<template>
  <span class="hidden" />
</template>
