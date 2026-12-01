// Copyright (C) 2012-2026 Zammad Foundation, https://zammad-foundation.org/

import { reactive } from 'vue'

import { useReactiveNow } from '#shared/composables/useReactiveNow.ts'

import * as dates from './dates.ts'
import { Translator } from './translator.ts'

import type { TranslationMap } from './translator.ts'

const reactiveNow = useReactiveNow()

export class I18N {
  private translator = new Translator()

  t(
    source: string | undefined,
    ...args: Array<string | number | undefined | null | boolean>
  ): string {
    if (typeof source === 'undefined') return ''

    return this.translator.translate(source, ...args)
  }

  locale() {
    return document.documentElement.getAttribute('lang') || 'en-us'
  }

  date(dateString: string): string {
    const template = dates.getDateFormat(this.translator)
    return dates.absoluteDateTime(dateString, template)
  }

  dateTime(dateTimeString: string): string {
    const template = dates.getDateTimeFormat(this.translator)
    return dates.absoluteDateTime(dateTimeString, template)
  }

  dateTimeISO(dateTimeString: string): string {
    return dates.getISODatetime(dateTimeString)
  }

  relativeDateTime(dateTimeString: string, baseDate?: Date): string {
    // Svitim (Filip 1. 12. 2026): starsi (nebo vzdalenejsi) nez 24 h -> vzdy datum a cas,
    // relativne („před 3 hodinami“) jen v ramci poslednich 24 hodin. Plati pro cely Zammad.
    const zaklad = baseDate || reactiveNow.value
    if (Math.abs(zaklad.getTime() - new Date(dateTimeString).getTime()) > 24 * 3600 * 1000) {
      return this.dateTime(dateTimeString)
    }
    return dates.relativeDateTime(dateTimeString, zaklad, this.translator)
  }

  setTranslationMap(map: TranslationMap): void {
    this.translator.setTranslationMap(map)
  }

  getDateFormat(): string {
    return dates.getDateFormat(this.translator)
  }

  getDateTimeFormat(): string {
    return dates.getDateTimeFormat(this.translator)
  }

  getTimeFormatType() {
    const time24hour = !this.getDateTimeFormat().includes('P') // P means AM/PM
    return time24hour ? '24hour' : '12hour'
  }
}

export const i18n = reactive(new I18N()) as I18N

declare module '@vue/runtime-core' {
  export interface ComponentCustomProperties {
    i18n: I18N
    $t: I18N['t']
    __(source: string): string
  }
}
