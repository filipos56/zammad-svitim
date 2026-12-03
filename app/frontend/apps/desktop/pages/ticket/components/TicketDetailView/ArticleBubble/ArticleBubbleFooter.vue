<!-- Copyright (C) 2012-2026 Zammad Foundation, https://zammad-foundation.org/ -->

<script setup lang="ts">
import { computed } from 'vue'

import { type AttachmentWithUrls } from '#shared/composables/useAttachments.ts'
import type { TicketArticle } from '#shared/entities/ticket/types.ts'
import type { FilePreview } from '#shared/utils/files.ts'

import { useApplicationStore } from '#shared/stores/application.ts'

import CommonButton from '#desktop/components/CommonButton/CommonButton.vue'
import CommonFileList from '#desktop/components/CommonFileList/CommonFileList.vue'

import SvitimPozvanka from './SvitimPozvanka.vue'

interface Props {
  article: TicketArticle
  articleAttachments: AttachmentWithUrls[]
}

const props = defineProps<Props>()

// Svitim (3. 12. 2026): prilohy s pozvankou na schuzku (.ics) -> panel Prijmout / Odmitnout.
const svitimPozvanky = computed(() =>
  props.articleAttachments.filter(
    (a) => /text\/calendar/i.test(a.type || '') || /\.ics$/i.test(a.name || ''),
  ),
)

// Svitim (Filip 1. 12. 2026): „Stáhnout vše“ -- vsechny prilohy zpravy jako jeden ZIP. Stejne velke
//   jako „Odpověď“, ale sede (hlavni tlacitko zustava Odpověď). Jen kdyz jsou aspon 2 prilohy.
const svitimStahnoutVse = () => {
  const api = useApplicationStore().config.api_path
  window.location.href = `${api}/svitim/ticket_articles/${props.article.internalId}/attachments_zip`
}

defineEmits<{
  preview: [type: FilePreview, file: AttachmentWithUrls]
}>()
</script>

<template>
  <footer
    v-if="articleAttachments.length > 0"
    class="flex flex-col gap-1 bg-blue-300 p-3 dark:bg-stone-700"
  >
    <SvitimPozvanka v-for="a in svitimPozvanky" :key="a.internalId" :store-id="a.internalId" />
    <div class="flex flex-row items-center justify-between gap-2">
      <CommonLabel prefix-icon="paperclip" size="small">
        {{ $t('%s attached file(s)', articleAttachments.length) }}
      </CommonLabel>
      <CommonButton
        v-if="articleAttachments.length >= 2"
        class="bg-neutral-500! px-3! py-1.5! text-sm! font-semibold text-white! hover:bg-neutral-600! print:hidden"
        prefix-icon="download"
        size="large"
        @click="svitimStahnoutVse"
        >{{ $t('Download all (%s)', articleAttachments.length) }}</CommonButton
      >
    </div>
    <!-- Remove the bg and padding to allow parent styling to take effect, without clashing colors -->
    <CommonFileList
      class="bg-transparent! p-0!"
      :files="articleAttachments"
      no-remove
      @preview="(type, file) => $emit('preview', type, file)"
    />
  </footer>
</template>
