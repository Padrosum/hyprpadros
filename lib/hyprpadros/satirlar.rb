# frozen_string_literal: true
module HyprPadros
  # Tanımdan (Sayfalar::Satir) arayüz satırı üretir. Her satır yazma, sıfırlama ve tazeleme işini kendi yapar.
  module Satirlar
    def satir_kur(s)
      w, goster = send(:"satir_#{s.tur}", s)
      if w.is_a?(Adwaita::PreferencesRow) && w.respond_to?(:add_suffix)
        sifir = dugme("edit-undo-symbolic", "Varsayılana dön") { sifirla(s) }
        w.add_suffix(sifir)
      end
      tazele = lambda do
        sessizce { goster.call }
        sifir&.visible = !ham(s).nil?
      end
      guvenli { tazele.call }
      @tazele[s.kimlik] = tazele
      @satir[s.kimlik] = w
      w
    end

    def dugme(simge, ipucu, &blok)
      d = Gtk::Button.new(icon_name: simge)
      d.tooltip_text = ipucu
      d.valign = :center
      d.add_css_class("flat")
      d.signal_connect("clicked") { guvenli(&blok) }
      d
    end

    def eylem_satiri(baslik, alt = nil)
      r = Adwaita::ActionRow.new
      r.use_markup = false
      r.title = baslik
      r.subtitle = alt if alt
      r
    end

    private

    def satir_anahtar(s)
      w = Adwaita::SwitchRow.new
      baslikla(w, s)
      w.signal_connect("notify::active") { degisti(s, w.active?) }
      [w, -> { w.active = al(s) ? true : false }]
    end

    def baslikla(w, s)
      w.use_markup = false
      w.title = s.baslik
      w.subtitle = s.alt if s.alt && w.respond_to?(:subtitle=)
    end

    # carpan: ekranda gösterilen = dosyadaki × carpan
    def satir_sayi(s)
      carpan = s.o[:carpan] || 1
      basamak = s.o[:basamak] || 0
      adim = s.o[:adim] || 1
      w = eylem_satiri(s.baslik, s.alt)
      ayar = Gtk::Adjustment.new(0, s.o[:aralik].begin, s.o[:aralik].end, adim, adim * 5, 0)
      kay = Gtk::Scale.new(:horizontal, ayar)
      kay.draw_value = false
      kay.valign = :center
      kay.set_size_request(230, -1)
      et = Gtk::Label.new
      et.add_css_class("deger")
      et.xalign = 1
      yaz = lambda do |v|
        birim = s.o[:birim]
        sayi = format("%.#{basamak}f", v).tr(".", ",")
        et.text = birim == "%" ? "%#{sayi}".sub("%-", "-%") : [sayi, birim].compact.join(" ")
      end
      kay.signal_connect("value-changed") do
        v = (kay.value / adim).round * adim
        yaz.call(v)
        next if @sessiz

        ham_deger = v / carpan.to_f
        tam = tam_sayi?(s)
        ertele(s.kimlik) { degisti(s, tam ? ham_deger.round : ham_deger.round(4)) }
      end
      # Sayfa kaydırılırken üstünden geçilen kaydırıcı değişmesin.
      teker = Gtk::EventControllerScroll.new(:vertical)
      teker.propagation_phase = :capture
      teker.signal_connect("scroll") { |_, _, dy| sayfayi_kaydir(kay, dy) }
      kay.add_controller(teker)
      w.add_suffix(kay)
      w.add_suffix(et)
      [w, lambda {
        v = al(s).to_f * carpan
        ayar.lower = v if v < ayar.lower
        ayar.upper = v if v > ayar.upper
        ayar.value = v
        yaz.call(v)
      }]
    end

    def tam_sayi?(s)
      case s.depo
      when :kabuk then @kabuk.sema.dig(s.yol, "tur") == "int"
      when :hypr then %w[int cssgap].include?(@hypr.sema.dig(s.yol, "tur"))
      else @degisken.varsayilan(s.yol).is_a?(Integer)
      end
    end

    def sayfayi_kaydir(w, dy)
      kap = w.get_ancestor(Gtk::ScrolledWindow.gtype)
      return false unless kap

      kap.vadjustment.value += dy * 50
      true
    end

    def satir_secim(s)
      degerler = s.o[:secenekler].keys
      w = Adwaita::ComboRow.new
      baslikla(w, s)
      w.enable_search = degerler.size > 12
      w.expression = Gtk::PropertyExpression.new(Gtk::StringObject.gtype, nil, "string") if w.enable_search?
      w.model = Gtk::StringList.new(s.o[:secenekler].values)
      w.signal_connect("notify::selected") { degisti(s, degerler[w.selected]) if degerler[w.selected] }
      [w, lambda {
        d = al(s)
        i = degerler.index { |x| x == d || (x.is_a?(String) && x.casecmp?(d.to_s)) }
        if i.nil? # Listede olmayan geçerli değer: kaybetme, göster.
          degerler << d
          w.model.append(d.to_s)
          i = degerler.size - 1
        end
        w.selected = i
      }]
    end

    def satir_metin(s)
      w = Adwaita::EntryRow.new
      w.use_markup = false
      w.title = s.baslik
      w.tooltip_text = s.alt if s.alt
      w.show_apply_button = true
      w.signal_connect("apply") { degisti(s, w.text) }
      [w, -> { w.text = al(s).to_s }]
    end

    def satir_font(s)
      w = eylem_satiri(s.baslik, s.alt)
      dug = Gtk::Button.new
      dug.valign = :center
      dug.signal_connect("clicked") do
        secici = Gtk::FontDialog.new
        secici.title = s.baslik
        simdiki = @pencere.pango_context.families.find { |f| f.name == al(s) }
        secici.choose_family(@pencere, simdiki, nil) do |_, sonuc|
          guvenli { degisti(s, secici.choose_family_finish(sonuc).name) }
        rescue Gtk::DialogError, GLib::Error
          nil # vazgeçildi
        end
      end
      w.add_suffix(dug)
      [w, -> { dug.label = al(s).to_s }]
    end

    def satir_uygulama(s)
      w = eylem_satiri(s.baslik, s.alt)
      et = Gtk::Label.new
      et.add_css_class("dim-label")
      et.ellipsize = :end
      et.max_width_chars = 28
      w.add_suffix(et)
      w.add_suffix(dugme("document-edit-symbolic", "Değiştir") do
        uygulama_sec(s.baslik, Array(al(s)).join(" ")) { |k| uygulama_yaz(s, k) }
      end)
      [w, -> { et.text = Array(al(s)).join(" ") }]
    end

    # Aynı uygulama hem Hyprland değişkeninde hem kabukta duruyor; ikisi birlikte değişir.
    def uygulama_yaz(s, komut)
      require "shellwords"
      kelimeler = Shellwords.split(komut)
      raise AyarHatasi, "Komut boş olamaz." if kelimeler.empty?

      degisti(s, s.depo == :kabuk ? kelimeler : komut)
      @kabuk.yaz(s.o[:esle], kelimeler) if s.o[:esle]
    end

    # Aç/kapa ve yukarı/aşağı ile sıralanan liste (çubuk öğeleri, durum simgeleri, hızlı düğmeler).
    def satir_sirali(s)
      w = Adwaita::ExpanderRow.new
      w.use_markup = false
      w.title = s.baslik
      w.expanded = true
      cocuklar = []
      kur = lambda do
        cocuklar.each { |c| w.remove(c) }
        cocuklar.clear
        liste = al(s).map(&:dup)
        w.subtitle = "#{liste.count { |g| g["enabled"] != false }} / #{liste.size} açık"
        liste.each_with_index do |g, i|
          r = eylem_satiri(s.o[:adlar][g["id"]] || g["id"])
          anahtar = Gtk::Switch.new
          anahtar.valign = :center
          anahtar.active = g["enabled"] != false
          tasi = lambda do |j|
            liste[i], liste[j] = liste[j], liste[i]
            degisti(s, liste)
            kur.call
          end
          yukari = dugme("go-up-symbolic", "Yukarı taşı") { tasi.call(i - 1) }
          asagi = dugme("go-down-symbolic", "Aşağı taşı") { tasi.call(i + 1) }
          yukari.sensitive = i.positive?
          asagi.sensitive = i < liste.size - 1
          anahtar.signal_connect("notify::active") do
            liste[i]["enabled"] = anahtar.active?
            degisti(s, liste)
          end
          [yukari, asagi, anahtar].each { |x| r.add_suffix(x) }
          r.activatable_widget = anahtar
          w.add_row(r)
          cocuklar << r
        end
      end
      [w, kur]
    end
  end
end
