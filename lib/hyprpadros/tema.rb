# frozen_string_literal: true
require_relative "dosya"

module HyprPadros
  # Pencereyi Caelestia'nın o anki renk düzeniyle boyar.
  module Tema
    SABIT = <<~CSS
      .kahraman { border-radius: 24px; }
      .kahraman-yazi { padding: 24px; border-radius: 0 0 24px 24px; background: linear-gradient(to top, alpha(black, .72), transparent); color: white; }
      .karo { border-radius: 18px; padding: 14px 16px; }
      .karo:checked { background: var(--accent-bg-color); color: var(--accent-fg-color); }
      .duvar { padding: 0; border-radius: 16px; border: 3px solid transparent; background: none; box-shadow: none; min-height: 0; }
      .duvar:hover { border-color: alpha(var(--accent-color), .5); }
      .duvar.secili { border-color: var(--accent-color); }
      .duvar picture { border-radius: 12px; }
      .imlec-karti { padding: 18px 12px 12px; background: var(--card-bg-color); }
      .renk-karti { border-radius: 16px; padding: 12px 14px; border: 2px solid transparent; }
      .renk-karti.secili { border-color: var(--accent-color); }
      .tus { font-family: monospace; font-size: .85em; font-weight: 600; padding: 3px 8px; border-radius: 7px;
             background: alpha(currentColor, .1); box-shadow: inset 0 -2px alpha(currentColor, .12); }
      .tus-dugmesi { padding: 2px; min-height: 0; min-width: 0; border-radius: 9px; }
      .deger { font-feature-settings: "tnum"; min-width: 58px; }
      .vurgu { background: alpha(var(--accent-color), .22); transition: background 200ms; }
      .bolum-adi { font-size: .8em; font-weight: 700; opacity: .6; }
      .iyi { color: var(--success-color); } .uyari { color: var(--warning-color); } .kotu { color: var(--error-color); }
    CSS

    module_function

    def duzen
      JSON.parse(Dosya.oku(Yol.duzen) || "{}")
    rescue JSON::ParserError
      {}
    end

    def css(duzen)
      r = duzen["colours"] or return SABIT
      return SABIT unless %w[surface onSurface surfaceContainer surfaceContainerHigh primary onPrimary].all? { |k| r[k].to_s.match?(/\A\h{6}\z/) }

      <<~CSS + SABIT
        :root {
          --window-bg-color: ##{r["surface"]}; --window-fg-color: ##{r["onSurface"]};
          --view-bg-color: ##{r["surface"]}; --view-fg-color: ##{r["onSurface"]};
          --headerbar-bg-color: ##{r["surface"]}; --headerbar-fg-color: ##{r["onSurface"]};
          --sidebar-bg-color: ##{r["surfaceContainerLow"] || r["surfaceContainer"]}; --sidebar-fg-color: ##{r["onSurface"]};
          --sidebar-backdrop-color: ##{r["surfaceContainerLow"] || r["surfaceContainer"]};
          --card-bg-color: ##{r["surfaceContainer"]}; --card-fg-color: ##{r["onSurface"]};
          --dialog-bg-color: ##{r["surfaceContainer"]}; --dialog-fg-color: ##{r["onSurface"]};
          --popover-bg-color: ##{r["surfaceContainerHigh"]}; --popover-fg-color: ##{r["onSurface"]};
          --accent-bg-color: ##{r["primary"]}; --accent-fg-color: ##{r["onPrimary"]}; --accent-color: ##{r["primary"]};
        }
      CSS
    end

    def kur
      @saglayici ||= Gtk::CssProvider.new.tap do |p|
        Gtk::StyleContext.add_provider_for_display(Gdk::Display.default, p, Gtk::StyleProvider::PRIORITY_USER + 1)
      end
      d = duzen
      @saglayici.load_from_string(css(d))
      Adwaita::StyleManager.default.color_scheme = d["mode"] == "light" ? :force_light : :force_dark if d["mode"]
    end
  end
end
