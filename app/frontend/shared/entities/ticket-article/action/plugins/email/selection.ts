// Copyright (C) 2012-2026 Zammad Foundation, https://zammad-foundation.org/

import type { TicketArticle } from '#shared/entities/ticket/types.ts'
import { i18n } from '#shared/i18n.ts'
import type { ConfigList } from '#shared/types/store.ts'
import { textToHtml, textCleanup } from '#shared/utils/helpers.ts'
import type { SelectionData } from '#shared/utils/selection.ts'

const formatDate = (date: string) => {
  const options = {
    weekday: 'long',
    month: 'long',
    day: 'numeric',
    year: 'numeric',
  } as const
  try {
    return new Date(date).toLocaleTimeString(i18n.locale(), options)
  } catch {
    return new Date(date).toLocaleTimeString('en-US', options)
  }
}

export const getReplyQuoteHeader = (
  config: ConfigList,
  article: TicketArticle,
  authorName?: Maybe<string>,
) => {
  if (!config.ui_ticket_zoom_article_email_full_quote_header) return ''

  const date = formatDate(article.createdAt)

  // Do not fall back to author.fullname - for users without a name it holds
  //   their email address.
  const fallbackName = [article.author.firstname, article.author.lastname]
    .map((part) => part?.trim())
    .filter(Boolean)
    .join(' ')

  const name = authorName || fallbackName

  return `${i18n.t('On %s, %s wrote:', date, name)}<p>\n</p>`
}

// Svitim (Filip 4. 12. 2026): v cele citaci predchozi zpravy vynechat obrazky. Editor je jinak
//   zkousi stahnout a pripojit (loga, ikony a sledovaci pixely z ciziho serveru) a kazdy skonci
//   cervenou hlaskou „Při provádění operace došlo k chybě“ (ticket 1321052). Text citace zustava.
const svitimBezObrazku = (html: string) => {
  try {
    const doc = new DOMParser().parseFromString(html, 'text/html')
    doc.querySelectorAll('img').forEach((img) => img.remove())
    return doc.body.innerHTML
  } catch {
    return html.replace(/<img\b[^>]*>/gi, '')
  }
}

export const getArticleSelection = (
  selection: SelectionData | undefined,
  article: TicketArticle,
  config: ConfigList,
) => {
  if (selection?.html) {
    const clean = selection.html
    if (clean) return { content: clean, full: false }
  }
  if (selection?.text) {
    return { content: textToHtml(selection.text), full: false }
  }
  if (config.ui_ticket_zoom_article_email_full_quote) {
    const cleanBody = textCleanup(article.bodyWithUrls)
    const content =
      article.contentType === 'text/html' ? svitimBezObrazku(cleanBody) : textToHtml(cleanBody)

    return { content, full: true }
  }
  return { content: null, full: false }
}
