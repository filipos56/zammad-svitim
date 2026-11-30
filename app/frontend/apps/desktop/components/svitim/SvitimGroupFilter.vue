<!-- Copyright (C) 2012-2026 Zammad Foundation, https://zammad-foundation.org/ -->

<!-- Svitim pro tebe (fork, 22. 10. 2026): zaskrtavatka skupin. Od 30. 11. 2026 ve sloupci s prehledy
     (nad seznamem prehledu), ne v hlavicce seznamu ticketu, kde se pri uzsim okne schovala. -->
<script setup lang="ts">
import { useSvitimGroupFilter } from '#shared/entities/ticket/svitim/groups.ts'

const { groups, showFilter, isVisible, isLastVisible, toggle } = useSvitimGroupFilter()
</script>

<template>
  <div v-if="showFilter" class="flex flex-wrap items-center gap-x-3 gap-y-1.5" role="group" :aria-label="$t('Groups')">
    <span class="w-full text-xs text-stone-200 dark:text-neutral-500">{{ $t('Show groups') }}</span>
    <label
      v-for="group in groups"
      :key="group.id"
      class="flex cursor-pointer items-center gap-1.5 text-sm text-gray-100 select-none dark:text-neutral-400"
    >
      <input
        type="checkbox"
        class="h-4 w-4 cursor-pointer accent-blue-800 disabled:cursor-not-allowed disabled:opacity-60"
        :checked="isVisible(group.id)"
        :disabled="isLastVisible(group.id)"
        @change="toggle(group.id)"
      />
      <span
        class="inline-block h-3 w-[3px] rounded-sm"
        :class="group.name === 'Podpora' ? 'bg-transparent' : 'bg-[#a855f7]'"
        aria-hidden="true"
      />
      {{ group.name }}
    </label>
  </div>
</template>
