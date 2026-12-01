<!-- Copyright (C) 2012-2026 Zammad Foundation, https://zammad-foundation.org/ -->

<script setup lang="ts">
// Svitim pro tebe (fork, Filip 1. 12. 2026): nahled PDF prilohy bez stahovani.
// Bezpecne: PDF se NEotevira v prohlizeci (Zammad je kvuli bezpecnosti nechava stahovat,
// #4479), ale pdf.js ho jen vykresli do obrazku (canvas) -- bez skriptu z PDF
// (enableScripting: false, isEvalSupported: false) a bez odkazu/formularu z PDF.
import { onBeforeUnmount, onMounted, ref, useTemplateRef } from 'vue'

import { getAttachmentLinks } from '#shared/composables/getAttachmentLinks.ts'
import { getIdFromGraphQLId } from '#shared/graphql/utils.ts'
import { useApplicationStore } from '#shared/stores/application.ts'
import openExternalLink from '#shared/utils/openExternalLink.ts'

import CommonFlyout from '#desktop/components/CommonFlyout/CommonFlyout.vue'
import CommonLoader from '#desktop/components/CommonLoader/CommonLoader.vue'

interface Props {
  fileId: string
  fileType: string
  fileName: string
}

const props = defineProps<Props>()

const application = useApplicationStore()

const { downloadUrl } = getAttachmentLinks(
  {
    internalId: getIdFromGraphQLId(props.fileId),
    type: props.fileType,
  },
  application.config.api_path,
)

const loading = ref(true)
const chyba = ref(false)
const pocetStran = ref(0)
const stranky = useTemplateRef<HTMLDivElement>('stranky')

let zruseno = false
let dokument: { destroy: () => Promise<void> } | undefined

const vykresli = async () => {
  try {
    const pdfjs = await import('pdfjs-dist')
    const worker = await import('pdfjs-dist/build/pdf.worker.min.mjs?url')
    pdfjs.GlobalWorkerOptions.workerSrc = worker.default

    const odpoved = await fetch(downloadUrl, { credentials: 'same-origin' })
    if (!odpoved.ok) throw new Error(`HTTP ${odpoved.status}`)
    const data = new Uint8Array(await odpoved.arrayBuffer())

    const pdf = await pdfjs.getDocument({
      data,
      isEvalSupported: false,
      enableXfa: false,
    }).promise
    dokument = pdf
    pocetStran.value = pdf.numPages
    loading.value = false

    // Sirka platna = sirka okna nahledu, ostre i na displejich s vyssi hustotou pixelu.
    const sirka = Math.max((stranky.value?.clientWidth || 800) - 2, 300)
    const hustota = window.devicePixelRatio || 1

    for (let cislo = 1; cislo <= pdf.numPages; cislo += 1) {
      if (zruseno || !stranky.value) return
      // eslint-disable-next-line no-await-in-loop
      const stranka = await pdf.getPage(cislo)
      const zaklad = stranka.getViewport({ scale: 1 })
      const meritko = sirka / zaklad.width
      const pohled = stranka.getViewport({ scale: meritko * hustota })

      const platno = document.createElement('canvas')
      platno.width = Math.floor(pohled.width)
      platno.height = Math.floor(pohled.height)
      platno.style.width = `${Math.floor(pohled.width / hustota)}px`
      platno.style.height = `${Math.floor(pohled.height / hustota)}px`
      platno.className = 'mb-3 rounded-sm bg-white shadow-sm'
      platno.setAttribute('aria-label', `${props.fileName} – ${cislo} / ${pdf.numPages}`)
      stranky.value.appendChild(platno)

      const kontext = platno.getContext('2d')
      if (!kontext) continue
      // eslint-disable-next-line no-await-in-loop
      await stranka.render({ canvasContext: kontext, viewport: pohled }).promise
    }
  } catch {
    loading.value = false
    chyba.value = true
  }
}

onMounted(vykresli)

onBeforeUnmount(() => {
  zruseno = true
  dokument?.destroy()
})

const stahnout = () => {
  openExternalLink(downloadUrl, '_blank', props.fileName)
}
</script>

<template>
  <CommonFlyout
    :header-title="fileName"
    :footer-action-options="{
      actionLabel: __('Download'),
      actionButton: { variant: 'primary' },
    }"
    name="svitim-pdf-preview"
    size="large"
    no-close-on-action
    @action="stahnout"
  >
    <CommonLoader :loading="loading" />
    <p v-if="chyba" class="text-sm text-red-500">
      {{ $t('The PDF could not be displayed. Download it instead.') }}
    </p>
    <div ref="stranky" class="flex w-full flex-col items-center" />
  </CommonFlyout>
</template>
