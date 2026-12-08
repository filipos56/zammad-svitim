# Copyright (C) 2012-2026 Zammad Foundation, https://zammad-foundation.org/

class HtmlSanitizer
  module Scrubber
    module Outgoing
      class ImageSize < Base
        def scrub(node)
          return CONTINUE if node.name != 'img'
          return CONTINUE if node['style'].blank?

          adjust(node, 'height')
          adjust(node, 'width')

          STOP
        end

        private

        def split_style(node)
          node['style'].downcase.gsub(%r{\t|\n|\r}, '').split(';')
        end

        def adjust(node, key)
          return if node[key].present?

          split_style(node).each do |elem|
            attr, value = elem.split(':', 2).map(&:strip)

            next if attr != key
            # Svitim (8. 12. 2026): jen skutecne cislo v px -- editor posila i „height:autopx“,
            #   z cehoz vznikl atribut height="0" a Gmail obrazek v mailu nezobrazil.
            next if value.blank? || !value.match?(%r{\A\d+(\.\d+)?px\z})

            number = value.include?('.') ? value.to_f : value.to_i
            next if number <= 0

            node[key] = number
          end
        end
      end
    end
  end
end
