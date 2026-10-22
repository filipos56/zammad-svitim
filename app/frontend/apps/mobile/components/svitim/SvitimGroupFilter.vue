<!-- Copyright (C) 2012-2026 Zammad Foundation, https://zammad-foundation.org/ -->

<!-- Svitim pro tebe (fork, 22. 10. 2026): zaskrtavatka skupin nad seznamem ticketu i v mobilu. -->
<script setup lang="ts">
import { useSvitimGroupFilter } from '#shared/entities/ticket/svitim/groups.ts'

const { groups, showFilter, isVisible, isLastVisible, toggle } = useSvitimGroupFilter()
</script>

<template>
  <div v-if="showFilter" class="mb-3 flex flex-wrap items-center gap-4" role="group" :aria-label="$t('Groups')">
    <label
      v-for="group in groups"
      :key="group.id"
      class="flex cursor-pointer items-center gap-2 text-base text-white select-none"
    >
      <input
        type="checkbox"
        class="h-5 w-5 cursor-pointer accent-[#f59e0b] disabled:opacity-60"
        :checked="isVisible(group.id)"
        :disabled="isLastVisible(group.id)"
        @change="toggle(group.id)"
      />
      <span
        class="inline-block h-4 w-[3px] rounded-sm"
        :class="group.name === 'Podpora' ? 'bg-transparent' : 'bg-[#a855f7]'"
        aria-hidden="true"
      />
      {{ group.name }}
    </label>
  </div>
</template>
