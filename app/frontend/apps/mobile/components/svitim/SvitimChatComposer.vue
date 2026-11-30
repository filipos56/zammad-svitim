<!-- Copyright (C) 2012-2026 Zammad Foundation, https://zammad-foundation.org/ -->

<!-- Svitim pro tebe (fork, 30. 11. 2026): rychle psani do chatu jako ve WhatsAppu -- pole
     dole je porad pripravene, Enter nebo sipka odesle (Shift+Enter = novy radek). Velke okno
     odpovedi zustava pro delsi odpovedi a prilohy. -->
<script setup lang="ts">
import gql from 'graphql-tag'
import { nextTick, ref, useTemplateRef } from 'vue'

import { NotificationTypes, useNotifications } from '#shared/components/CommonNotifications/index.ts'
import { getApolloClient } from '#shared/server/apollo/client.ts'

const props = defineProps<{ ticketId: string }>()

const CHAT_REPLY = gql`
  mutation ticketSvitimChatReply($ticketId: ID!, $body: String!) {
    ticketSvitimChatReply(ticketId: $ticketId, body: $body) {
      success
      errors {
        message
      }
    }
  }
`

const text = ref('')
const sending = ref(false)
const textarea = useTemplateRef<HTMLTextAreaElement>('textarea')
const { notify } = useNotifications()

const resize = () => {
  const el = textarea.value
  if (!el) return
  el.style.height = 'auto'
  el.style.height = `${Math.min(el.scrollHeight, 120)}px`
}

const send = async () => {
  const body = text.value.trim()
  if (!body || sending.value) return

  sending.value = true
  try {
    const result = await getApolloClient().mutate({
      mutation: CHAT_REPLY,
      variables: { ticketId: props.ticketId, body },
    })
    const payload = result.data?.ticketSvitimChatReply
    if (!payload?.success) throw new Error(payload?.errors?.[0]?.message || 'error')
    text.value = ''
    await nextTick()
    resize()
    textarea.value?.focus()
  } catch {
    notify({
      id: 'svitim-chat-reply',
      type: NotificationTypes.Error,
      message: __('The message could not be sent. Please try again.'),
    })
  } finally {
    sending.value = false
  }
}

const onKeydown = (event: KeyboardEvent) => {
  if (event.key !== 'Enter' || event.shiftKey || event.isComposing) return
  event.preventDefault()
  send()
}
</script>

<template>
  <div class="flex w-full items-end gap-2 px-2 pt-2">
    <textarea
      ref="textarea"
      v-model="text"
      rows="1"
      class="max-h-[120px] min-h-10 flex-1 resize-none rounded-2xl bg-gray-500 px-4 py-2 text-base text-white placeholder:text-white/50 focus:outline-none"
      :placeholder="$t('Write a message…')"
      :aria-label="$t('Write a message…')"
      enterkeyhint="send"
      @input="resize"
      @keydown="onKeydown"
    />
    <button
      type="button"
      class="flex h-10 w-10 shrink-0 items-center justify-center rounded-full bg-yellow text-black disabled:opacity-40"
      :disabled="!text.trim() || sending"
      :aria-label="$t('Send')"
      @click="send"
    >
      <CommonIcon name="send" size="small" decorative />
    </button>
  </div>
</template>
