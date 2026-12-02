// Copyright (C) 2012-2026 Zammad Foundation, https://zammad-foundation.org/

import { computed } from 'vue'

import { userDisplayName } from '#shared/entities/user/utils/getUserDisplayName.ts'
import { i18n } from '#shared/i18n.ts'
import { useSessionStore } from '#shared/stores/session.ts'

import type { Ref } from 'vue'

interface Author {
  id: string
  firstname?: Maybe<string>
  lastname?: Maybe<string>
  fullname?: Maybe<string>
}

interface Entity {
  updatedAt?: string
  updatedBy?: Maybe<Author>
  lastContactCustomerAt?: Maybe<string>
}

export const useEditedBy = (entity: Ref<Entity>) => {
  const session = useSessionStore()
  const author = computed(() => {
    const { updatedBy } = entity.value
    if (!updatedBy) return ''

    return userDisplayName(updatedBy)
  })

  const date = computed(() => {
    const { updatedAt } = entity.value
    if (!updatedAt) return ''
    return i18n.relativeDateTime(updatedAt)
  })

  const stringUpdated = computed(() => {
    if (!date.value) return ''
    // Svitim (Filip 2. 12. 2026): kdyz posledni zmena ticketu = prichozi zprava zakaznika (do 5 min),
    //   psat „nová zpráva“ misto „upraveno … uživatelem -“ -- nikdo ticket neupravoval.
    const { updatedAt, lastContactCustomerAt } = entity.value
    if (
      updatedAt &&
      lastContactCustomerAt &&
      Math.abs(new Date(updatedAt).getTime() - new Date(lastContactCustomerAt).getTime()) < 5 * 60 * 1000
    ) {
      return i18n.t('new message %s', i18n.relativeDateTime(lastContactCustomerAt))
    }
    if (entity.value.updatedBy?.id === session.user?.id) {
      return i18n.t('edited %s by me', date.value)
    }
    if (!author.value) return i18n.t('edited %s', date.value)
    return i18n.t('edited %s by %s', date.value, author.value)
  })

  return {
    author,
    date,
    stringUpdated,
  }
}
