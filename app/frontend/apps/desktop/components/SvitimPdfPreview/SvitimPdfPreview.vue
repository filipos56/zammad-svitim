<!-- Copyright (C) 2012-2026 Zammad Foundation, https://zammad-foundation.org/ -->

<script setup lang="ts">
// Svitim pro tebe (fork, Filip 1. 12. 2026): nahled PDF prilohy pres celou obrazovku,
// zavira se krizkem, klavesou Esc nebo klikem na tmave pozadi.
// Bezpecne: PDF se NEotevira v prohlizeci (Zammad je kvuli bezpecnosti nechava stahovat,
// #4479), pdf.js ho jen vykresli do obrazku (canvas) -- bez skriptu z PDF, bez odkazu
// a formularu z PDF.
import { onBeforeUnmount, onMounted, ref, useTemplateRef, watch } from 'vue'

import { getAttachmentLinks } from '#shared/composables/getAttachmentLinks.ts'
import { getIdFromGraphQLId } from '#shared/graphql/utils.ts'
import { useApplicationStore } from '#shared/stores/application.ts'
import openExternalLink from '#shared/utils/openExternalLink.ts'

import CommonButton from '#desktop/components/CommonButton/CommonButton.vue'

import { svitimPdfNahled } from './svitimPdfPreview.ts'

const application = useApplicationStore()

const nacitam = ref(false)
const chyba = ref(false)
const stranky = useTemplateRef<HTMLDivElement>('stranky')

let beh = 0
let dokument: { destroy: () => Promise<void> } | undefined

const odkaz = () => {
  const soubor = svitimPdfNahled.value
  if (!soubor) return ''
  return getAttachmentLinks(
    { internalId: getIdFromGraphQLId(soubor.fileId), type: soubor.fileType },
    application.config.api_path,
  ).downloadUrl
}

const uklid = () => {
  beh += 1
  dokument?.destroy()
  dokument = undefined
  if (stranky.value) stranky.value.innerHTML = ''
}

const vykresli = async () => {
  uklid()
  const muj = beh
  const url = odkaz()
  if (!url) return
  nacitam.value = true
  chyba.value = false
  try {
    const pdfjs = await import('pdfjs-dist')
    // Worker pres Vite „?worker“ = sestaveny jako .js (soubor .mjs posila nginx jako
    // application/octet-stream a prohlizec ho jako modul odmitne -- test 1. 12. 2026).
    if (!pdfjs.GlobalWorkerOptions.workerPort) {
      const { default: PdfWorker } = await import('pdfjs-dist/build/pdf.worker.min.mjs?worker')
      pdfjs.GlobalWorkerOptions.workerPort = new PdfWorker()
    }

    const odpoved = await fetch(url, { credentials: 'same-origin' })
    if (!odpoved.ok) throw new Error(`HTTP ${odpoved.status}`)
    const data = new Uint8Array(await odpoved.arrayBuffer())
    if (muj !== beh) return

    const pdf = await pdfjs.getDocument({ data, isEvalSupported: false, enableXfa: false })
      .promise
    if (muj !== beh) {
      pdf.destroy()
      return
    }
    dokument = pdf
    nacitam.value = false

    const sirka = Math.min(1100, window.innerWidth - 48)
    const hustota = window.devicePixelRatio || 1

    for (let cislo = 1; cislo <= pdf.numPages; cislo += 1) {
      if (muj !== beh || !stranky.value) return
      // eslint-disable-next-line no-await-in-loop
      const stranka = await pdf.getPage(cislo)
      const zaklad = stranka.getViewport({ scale: 1 })
      const pohled = stranka.getViewport({ scale: (sirka / zaklad.width) * hustota })

      // Svitim (Filip 2. 12. 2026): stranka = obrazek (canvas) + nad nim nevidtelna textova vrstva
      //   pdf.js, aby sel text oznacit mysi a zkopirovat (Ctrl+C).
      const sirkaCss = Math.floor(pohled.width / hustota)
      const vyskaCss = Math.floor(pohled.height / hustota)
      const obal = document.createElement('div')
      obal.className = 'svitim-pdf-stranka mb-4 bg-white shadow-lg'
      obal.style.width = `${sirkaCss}px`
      obal.style.height = `${vyskaCss}px`
      obal.setAttribute('aria-label', `${cislo} / ${pdf.numPages}`)

      const platno = document.createElement('canvas')
      platno.width = Math.floor(pohled.width)
      platno.height = Math.floor(pohled.height)
      platno.style.width = `${sirkaCss}px`
      platno.style.height = `${vyskaCss}px`
      obal.appendChild(platno)

      const textVrstva = document.createElement('div')
      textVrstva.className = 'textLayer'
      obal.appendChild(textVrstva)
      stranky.value.appendChild(obal)

      const kontext = platno.getContext('2d')
      if (!kontext) continue
      // eslint-disable-next-line no-await-in-loop
      await stranka.render({ canvasContext: kontext, viewport: pohled }).promise

      try {
        const pohledCss = stranka.getViewport({ scale: sirka / zaklad.width })
        obal.style.setProperty('--scale-factor', String(pohledCss.scale))
        obal.style.setProperty('--total-scale-factor', String(pohledCss.scale))
        const vrstva = new pdfjs.TextLayer({
          textContentSource: stranka.streamTextContent(),
          container: textVrstva,
          viewport: pohledCss,
        })
        // eslint-disable-next-line no-await-in-loop
        await vrstva.render()
      } catch {
        // bez textove vrstvy jde PDF aspon zobrazit
      }
    }
  } catch {
    if (muj !== beh) return
    nacitam.value = false
    chyba.value = true
  }
}

const zavrit = () => {
  svitimPdfNahled.value = null
}

const stahnout = () => {
  const url = odkaz()
  if (url) openExternalLink(url, '_blank', svitimPdfNahled.value?.fileName)
}

watch(svitimPdfNahled, (soubor) => {
  if (soubor) {
    // az po vykresleni okna (ref „stranky“ existuje)
    requestAnimationFrame(() => vykresli())
  } else {
    uklid()
  }
})

const klavesa = (ev: KeyboardEvent) => {
  if (ev.key === 'Escape' && svitimPdfNahled.value) {
    ev.stopPropagation()
    zavrit()
  }
}
onMounted(() => document.addEventListener('keydown', klavesa, true))
onBeforeUnmount(() => {
  document.removeEventListener('keydown', klavesa, true)
  uklid()
})
</script>

<template>
  <div
    v-if="svitimPdfNahled"
    class="fixed inset-0 z-[100] flex flex-col bg-black/85"
    role="dialog"
    aria-modal="true"
    :aria-label="svitimPdfNahled.fileName"
    data-test-id="svitim-pdf-preview"
  >
    <div class="flex shrink-0 items-center gap-3 bg-gray-500 px-4 py-2 text-white">
      <span class="line-clamp-1 flex-1 text-sm break-all">{{ svitimPdfNahled.fileName }}</span>
      <CommonButton variant="primary" size="medium" prefix-icon="download" @click="stahnout">
        {{ $t('Download') }}
      </CommonButton>
      <CommonButton
        class="bg-[#c0392b]! px-4! py-2! text-base! font-bold text-white! hover:bg-[#a93226]!"
        size="large"
        prefix-icon="x-lg"
        :aria-label="$t('Close')"
        data-test-id="svitim-pdf-close"
        @click="zavrit"
        >{{ $t('Close') }}</CommonButton
      >
    </div>
    <div class="flex-1 overflow-y-auto py-4" @click.self="zavrit">
      <p v-if="nacitam" class="text-center text-sm text-white">{{ $t('Loading…') }}</p>
      <p v-if="chyba" class="text-center text-sm text-red-300">
        {{ $t('The PDF could not be displayed. Download it instead.') }}
      </p>
      <div ref="stranky" class="flex flex-col items-center" @click.self="zavrit" />
    </div>
  </div>
</template>

<style>
/* Svitim: textova vrstva pdf.js (z pdf_viewer.css, jen to potrebne) -- text je pruhledny, jde oznacit. */
.svitim-pdf-stranka {
  position: relative;
}
.svitim-pdf-stranka canvas {
  position: absolute;
  inset: 0;
}
.svitim-pdf-stranka .textLayer {
  position: absolute;
  inset: 0;
  overflow: clip;
  opacity: 1;
  line-height: 1;
  text-align: initial;
  text-size-adjust: none;
  forced-color-adjust: none;
  transform-origin: 0 0;
  caret-color: CanvasText;
  z-index: 0;
}
.svitim-pdf-stranka .textLayer :is(span, br) {
  color: transparent;
  position: absolute;
  white-space: pre;
  cursor: text;
  transform-origin: 0% 0%;
}
.svitim-pdf-stranka .textLayer > :not(.markedContent),
.svitim-pdf-stranka .textLayer .markedContent span:not(.markedContent) {
  z-index: 1;
}
.svitim-pdf-stranka .textLayer span.markedContent {
  top: 0;
  height: 0;
}
.svitim-pdf-stranka .textLayer ::selection {
  background: rgba(0, 100, 255, 0.35);
}
.svitim-pdf-stranka .textLayer br::selection {
  background: transparent;
}
.svitim-pdf-stranka .textLayer .endOfContent {
  display: block;
  position: absolute;
  inset: 100% 0 0;
  z-index: 0;
  cursor: default;
  user-select: none;
}
.svitim-pdf-stranka .textLayer.selecting .endOfContent {
  top: 0;
}
</style>
