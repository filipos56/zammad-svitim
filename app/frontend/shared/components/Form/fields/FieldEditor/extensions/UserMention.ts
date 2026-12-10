// Copyright (C) 2012-2026 Zammad Foundation, https://zammad-foundation.org/
import Link from '@tiptap/extension-link'
import Mention, { type MentionOptions } from '@tiptap/extension-mention'

import {
  NotificationTypes,
  useNotifications,
} from '#shared/components/CommonNotifications/index.ts'
import buildMentionSuggestion from '#shared/components/Form/fields/FieldEditor/features/suggestions/suggestions.ts'
import type { FormFieldContext } from '#shared/components/Form/types/field.ts'
import { getNodeByName } from '#shared/components/Form/utils.ts'
import { ensureGraphqlId } from '#shared/graphql/utils.ts'
import { QueryHandler } from '#shared/server/apollo/handler/index.ts'
import { useApplicationStore } from '#shared/stores/application.ts'
import { debouncedQuery } from '#shared/utils/helpers.ts'
import { getApolloClient } from '#shared/server/apollo/client.ts'
import gql from 'graphql-tag'

import { useMentionSuggestionsLazyQuery } from '../graphql/queries/mention/mentionSuggestions.api.ts'

import type { FieldEditorProps, MentionUserItem } from '../types.ts'
import type { CommandProps, MarkConfig, ParentConfig } from '@tiptap/core'
import type { Ref } from 'vue'

export const EXTENSION_NAME = 'mentionUser'
export const EXTENSION_LINK_NAME = 'mentionUserLink'

// Svitim (Filip 10. 12. 2026): jeden „@“ jako v Outlooku (puvodne „@@“). Viz svitimNajdi / insert.
const ACTIVATOR = '@'

const SVITIM_NAVRHY = gql`
  query mentionSvitimSuggestions($query: String!, $groupId: ID!, $vsichni: Boolean) {
    mentionSvitimSuggestions(query: $query, groupId: $groupId, vsichni: $vsichni)
  }
`

type SvitimPolozka = MentionUserItem & { svitimAgent?: boolean }

export default (context: Ref<FormFieldContext<FieldEditorProps>>) => {
  const app = useApplicationStore()
  const queryMentionsHandler = new QueryHandler(
    useMentionSuggestionsLazyQuery({
      query: '',
      groupId: '',
    }),
  )

  const getUserMentions = async (query: string, group: string) => {
    const { data } = await queryMentionsHandler.query({
      variables: {
        query,
        groupId: ensureGraphqlId('Group', group),
      },
    })
    return data?.mentionSuggestions || []
  }

  // Svitim: formular odpovedi -- interni poznamka (jen kolegove, upozorneni) x e-mail (vsichni + Komu)
  const svitimFormular = () => {
    // pole formulare maji id „<nazev>-<formId>“ (getNodeByName), find() z korene formulare je nenasel
    const najdi = (jmeno: string) =>
      context.value.formId ? getNodeByName(context.value.formId, jmeno) : undefined
    const typ = najdi('articleType')?.value as string | undefined
    const interni = najdi('internal')?.value === true || typ === 'note'
    return { najdi, typ, interni }
  }

  const svitimNajdi = async (query: string, group: string) => {
    const { interni } = svitimFormular()
    try {
      const { data } = await getApolloClient().query({
        query: SVITIM_NAVRHY,
        variables: { query, groupId: ensureGraphqlId('Group', group), vsichni: !interni },
        fetchPolicy: 'no-cache',
      })
      return (data?.mentionSvitimSuggestions as SvitimPolozka[]) || []
    } catch {
      return getUserMentions(query, group)
    }
  }

  // Svitim: vybrany kontakt do „Komu“ (jen e-mail, kdyz tam ani v Kopii jeste neni)
  const svitimDoKomu = (email?: string | null) => {
    if (!email) return
    const { najdi, typ, interni } = svitimFormular()
    if (interni || (typ && typ !== 'email')) return
    const komu = najdi('to')
    if (!komu) return
    const seznam = (v: unknown) => (Array.isArray(v) ? (v as string[]) : v ? [String(v)] : [])
    const uz = [...seznam(komu.value), ...seznam(najdi('cc')?.value)].map((a) => a.toLowerCase())
    if (uz.some((a) => a.includes(email.toLowerCase()))) return
    // znama volba -> u adresy se neukaze „(neznámý)“
    const volby = (komu.props.options as { value: string; label?: string }[] | undefined) || []
    if (!volby.some((v) => v.value === email)) komu.props.options = [...volby, { value: email, label: email }]
    komu.input([...seznam(komu.value), email])
  }

  return Mention.extend({
    name: EXTENSION_NAME,
    addCommands: () => ({
      openUserMention:
        () =>
        // TODO: Check if this explicit typing is still needed after the release of TipTap version. > ^3.3
        ({ chain }: CommandProps) =>
          chain().insertContent(` ${ACTIVATOR}`).run(),
    }),
    addOptions() {
      return {
        ...(this as unknown as { parent: () => MentionOptions }).parent?.(),
        permission: 'ticket.agent',
      }
    },
  }).configure({
    suggestion: buildMentionSuggestion({
      activator: ACTIVATOR,
      type: 'user',
      label: __('Users'),
      placeholder: __('Start typing to search for users…'),
      insert(props: SvitimPolozka) {
        const { fqdn, http_type: httpType } = app.config
        const text = props.fullname || props.email || ''
        // Svitim: v e-mailu jako Outlook -- „@Jmeno“ s odkazem na e-mail a adresa do Komu;
        //   v interni poznamce klasicka zminka kolegy (upozorneni v Zammadu).
        const { interni } = svitimFormular()
        if (!interni) {
          svitimDoKomu(props.email)
          return [
            {
              type: 'text',
              text: `@${text}`,
              marks: [
                {
                  type: EXTENSION_LINK_NAME,
                  attrs: {
                    href: props.email ? `mailto:${props.email}` : null,
                    target: null,
                    'data-mention-user-id': null,
                  },
                },
              ],
            },
            { type: 'text', text: ' ' },
          ]
        }
        // app/assets/javascripts/app/lib/base/jquery.textmodule.js:705
        const origin = `${httpType}://${fqdn}`
        const href = `${origin}/#user/profile/${props.internalId}`
        return [
          {
            type: 'text',
            text,
            marks: [
              {
                type: EXTENSION_LINK_NAME,
                attrs: {
                  href,
                  target: null,
                  'data-mention-user-id': props.internalId,
                },
              },
            ],
          },
        ]
      },
      items: debouncedQuery(
        async ({ query }) => {
          if (!query) return []
          let { groupId: group } = context.value
          if (!group) {
            const { meta, formId } = context.value
            const groupNodeName = meta?.[EXTENSION_NAME]?.groupNodeName
            if (groupNodeName) {
              const groupNode = getNodeByName(formId, groupNodeName)
              group = groupNode?.value as string
            }
          }
          if (!group) {
            const notifications = useNotifications()
            notifications.notify({
              id: 'mention-user-required-group',
              message: __('Before you mention a user, please select a group.'),
              type: NotificationTypes.Warn,
            })
            return []
          }
          return svitimNajdi(query, group)
        },
        [],
        200,
      ),
    }),
  })
}

export const UserLink = Link.extend({
  name: EXTENSION_LINK_NAME,
  addAttributes() {
    return {
      // TODO: Check if this explicit typing is still needed after the release of TipTap version. > ^3.3
      ...(
        this as unknown as {
          parent: ParentConfig<MarkConfig<unknown, Storage>>['addAttributes']
        }
      ).parent?.(),
      href: {
        default: null,
      },
      'data-mention-user-id': {
        default: null,
        // TODO: Check if this explicit typing is still needed after the release of TipTap version.  > ^3.3
        parseHTML: (element: HTMLElement) => element.dataset.mentionUserId,
        // TODO: Check if this explicit typing is still needed after the release of TipTap version.  > ^3.3
        renderHTML: (attributes: Record<string, unknown>) => ({
          'data-mention-user-id': attributes['data-mention-user-id'],
        }),
      },
    }
  },
}).configure({
  openOnClick: false,
  autolink: false,
})
