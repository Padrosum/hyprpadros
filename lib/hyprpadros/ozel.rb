# frozen_string_literal: true
require "digest"
require "shellwords"

module HyprPadros
  # Tek satırla anlatılamayan bölümler. Her `ozel_<ad>` sayfaya eklenecek grupları döndürür.
  module Ozel
    RESIM = /\.(png|jpe?g|webp|bmp|tiff?|gif)\z/i

    def grup_yap(baslik = nil, alt = nil)
      g = Adwaita::PreferencesGroup.new
      g.title = GLib.respond_to?(:markup_escape_text) ? GLib.markup_escape_text(baslik) : baslik.gsub("&", "&amp;") if baslik
      g.description = alt.gsub("&", "&amp;") if alt
      g
    end

    # --- Genel bakış ---

    def ozel_genel
      kahraman = Gtk::Overlay.new
      kahraman.add_css_class("kahraman")
      kahraman.overflow = :hidden
      resim = Gtk::Picture.new
      resim.content_fit = :cover
      resim.set_size_request(-1, 230)
      resim.can_shrink = true
      kahraman.child = resim
      yazi = Gtk::Box.new(:vertical, 4)
      yazi.add_css_class("kahraman-yazi")
      yazi.valign = :end
      b = Gtk::Label.new("Merhaba, #{ENV["USER"].to_s.capitalize}")
      b.add_css_class("title-1")
      b.xalign = 0
      a = Gtk::Label.new
      a.xalign = 0
      yazi.append(b)
      yazi.append(a)
      kahraman.add_overlay(yazi)
      ust = grup_yap
      ust.add(kahraman)

      hizli = grup_yap("Hızlı ayarlar")
      izgara = Gtk::Grid.new
      izgara.column_spacing = izgara.row_spacing = 10
      izgara.column_homogeneous = true
      karolar = [
        ["weather-clear-night-symbolic", "Koyu görünüm", -> { Tema.duzen["mode"] != "light" }, ->(v) { caelestia("scheme", "set", "-m", v ? "dark" : "light") }],
        ["notifications-disabled-symbolic", "Rahatsız etme", -> { ipc("notifs", "isDndEnabled") == "true" }, ->(v) { ipc("notifs", v ? "enableDnd" : "disableDnd") }],
        ["applications-games-symbolic", "Oyun modu", -> { ipc("gameMode", "isEnabled") == "true" }, ->(v) { ipc("gameMode", v ? "enable" : "disable") }],
        ["weather-clear-symbolic", "Uyanık tut", -> { ipc("idleInhibitor", "isEnabled") == "true" }, ->(v) { ipc("idleInhibitor", v ? "enable" : "disable") }]
      ].each_with_index.map do |(simge, ad, oku, yaz), i|
        d = Gtk::ToggleButton.new
        d.add_css_class("karo")
        k = Gtk::Box.new(:horizontal, 12)
        k.append(Gtk::Image.new(icon_name: simge))
        k.append(Gtk::Label.new(ad))
        d.child = k
        d.signal_connect("toggled") do
          acik = d.active?
          arkada(-> { yaz.call(acik) }) unless @sessiz
        end
        izgara.attach(d, i % 2, i / 2, 1, 1)
        [d, oku]
      end
      hizli.add(izgara)

      bilgi = grup_yap("Sistem")
      satirlar = { "Ekran" => nil, "Renk düzeni" => nil, "Hyprland" => nil, "Caelestia" => nil }.to_h do |ad, _|
        r = eylem_satiri(ad)
        r.add_css_class("property")
        bilgi.add(r)
        [ad, r]
      end
      yenile = lambda do
        y = Dosya.oku(Yol.duvar)&.strip
        kucuk_resim(y, 1200) { |t| resim.paintable = t } if y
        d = Tema.duzen
        satirlar["Renk düzeni"].subtitle = [d["name"], d["flavour"], d["mode"] == "light" ? "açık" : "koyu"].compact.join(" · ")
        arkada(lambda {
          [karolar.map { |_, oku| oku.call }, (Soket.json("monitors") if Soket.var?), (Soket.json("version")["version"] if Soket.var?), Denetim.kabuk_surumu]
        }) do |hal, ek, surum, kab|
          sessizce { karolar.zip(hal) { |(d2, _), v| d2.active = v } }
          satirlar["Ekran"].subtitle = ek.to_a.map { |m| "#{m["name"]}: #{m["width"]} × #{m["height"]}, #{format("%.0f", m["refreshRate"])} Hz" }.join("  ·  ")
          satirlar["Hyprland"].subtitle = surum.to_s
          satirlar["Caelestia"].subtitle = kab.to_s
          a.text = "Hyprland #{surum} ve Caelestia #{kab}"
        end
      end
      yenile.call
      @tazele["ozel:genel"] = yenile
      [ust, hizli, bilgi]
    end

    # --- Duvar kâğıdı ---

    def duvar_klasorleri
      [@kabuk.al("paths.wallpaperDir").sub(/\A~/, Dir.home), Yol.veri("wallpapers"), File.join(Dir.home, "Pictures"), "/usr/share/wallpapers"].uniq
    end

    def duvar_resimleri
      simdiki = Dosya.oku(Yol.duvar)&.strip
      l = duvar_klasorleri.flat_map do |k|
        Dir.glob(File.join(k, "**", "*")).grep(RESIM).reject { |y| y.match?(%r{/(Screenshots|screenshot|preview)[^/]*}i) }.sort
      end
      l.unshift(simdiki) if simdiki && File.file?(simdiki)
      l.map { |y| File.realpath(y) }.uniq.first(80)
    end

    def ozel_duvar
      g = grup_yap("Duvar kâğıdı")
      kutu = Gtk::Box.new(:horizontal, 6)
      rast = dugme("media-playlist-shuffle-symbolic", "Rastgele") do
        y = (@duvarlar - [@duvar_secili]).sample
        duvar_yap(y) if y
      end
      ac = dugme("folder-open-symbolic", "Resim seç") { duvar_dosyasi_sec }
      [rast, ac].each { |x| kutu.append(x) }
      g.header_suffix = kutu
      akis = Gtk::FlowBox.new
      akis.selection_mode = :none
      akis.min_children_per_line = 2
      akis.max_children_per_line = 4
      akis.column_spacing = akis.row_spacing = 10
      akis.homogeneous = true
      g.add(akis)
      doldur = lambda do
        @duvarlar = duvar_resimleri
        s = Dosya.oku(Yol.duvar)&.strip
        @duvar_secili = s && File.exist?(s) ? File.realpath(s) : s
        akis.remove_all
        @duvarlar.each do |y|
          d = Gtk::Button.new
          d.add_css_class("duvar")
          d.add_css_class("secili") if y == @duvar_secili
          d.tooltip_text = File.basename(y)
          d.overflow = :hidden
          p = Gtk::Picture.new
          p.content_fit = :cover
          p.set_size_request(190, 112)
          p.overflow = :hidden
          p.alternative_text = File.basename(y)
          d.child = p
          d.signal_connect("clicked") { guvenli { duvar_yap(y) } }
          akis.append(d)
          kucuk_resim(y, 400) { |t| p.paintable = t }
        end
      end
      doldur.call
      @tazele["ozel:duvar"] = doldur
      [g]
    end

    def duvar_dosyasi_sec
      s = Gtk::FileDialog.new
      s.title = "Duvar kâğıdı seç"
      f = Gtk::FileFilter.new
      f.name = "Resimler"
      f.add_mime_type("image/*")
      s.default_filter = f
      s.open(@pencere, nil) do |_, sonuc|
        guvenli { duvar_yap(s.open_finish(sonuc).path) }
      rescue Gtk::DialogError, GLib::Error
        nil # vazgeçildi
      end
    end

    # Renk düzeni "dynamic" değilse açık/koyu tercihine dokunmaz (-N).
    def duvar_yap(yol)
      sabit = Tema.duzen["name"] == "dynamic" ? [] : ["-N"]
      arkada(-> { caelestia("wallpaper", *sabit, "-f", yol) }) { bildir("Duvar kâğıdı değişti: #{File.basename(yol)}") }
    end

    # Küçültülmüş kopyayı önbellekte tutar; büyük resimler arayüzü bekletmesin diye sırayla işlenir.
    def kucuk_resim(yol, en, &blok)
      (@kucuk_sira ||= []) << [yol, en, blok]
      return if @kucuk_calisiyor

      @kucuk_calisiyor = true
      GLib::Idle.add(priority: GLib::PRIORITY_LOW) do
        y, e, b = @kucuk_sira.shift
        if y
          begin
            b.call(kucuk_yukle(y, e))
          rescue StandardError
            nil # okunamayan resim boş kalır
          end
        end
        @kucuk_calisiyor = !@kucuk_sira.empty?
      end
    end

    def kucuk_yukle(yol, en)
      st = File.stat(yol)
      kopya = Yol.onbellek("hyprpadros", "#{Digest::SHA256.hexdigest("#{yol}:#{st.mtime.to_i}:#{st.size}:#{en}")[0, 32]}.png")
      unless File.exist?(kopya)
        FileUtils.mkdir_p(File.dirname(kopya))
        GdkPixbuf::Pixbuf.new(file: yol, width: en, height: en, preserve_aspect_ratio: true).save(kopya, "png")
      end
      Gdk::Texture.new(kopya)
    end

    # --- Renk düzeni ---

    def ozel_renkler
      mod = grup_yap("Renk düzeni")
      koyu = Adwaita::ComboRow.new
      koyu.title = "Görünüm"
      koyu.model = Gtk::StringList.new(%w[Koyu Açık])
      cesit_ad = { "tonalspot" => "Dengeli", "vibrant" => "Canlı", "expressive" => "Anlatımcı", "fidelity" => "Resme sadık", "fruitsalad" => "Meyve salatası",
                   "monochrome" => "Tek renk", "neutral" => "Sakin", "rainbow" => "Gökkuşağı", "content" => "İçeriğe göre" }
      cesit = Adwaita::ComboRow.new
      cesit.title = "Renk üretimi"
      cesit.subtitle = "Yalnız “Duvar kâğıdından” düzeninde etkili"
      cesit.model = Gtk::StringList.new(cesit_ad.values)
      koyu.signal_connect("notify::selected") { renk_yap("-m", koyu.selected.zero? ? "dark" : "light") }
      cesit.signal_connect("notify::selected") { renk_yap("-v", cesit_ad.keys[cesit.selected]) }
      [koyu, cesit].each { |x| mod.add(x) }
      akis = Gtk::FlowBox.new
      akis.selection_mode = :none
      akis.min_children_per_line = 2
      akis.max_children_per_line = 4
      akis.column_spacing = akis.row_spacing = 10
      akis.homogeneous = true
      kartlar = grup_yap
      kartlar.add(akis)
      dugmeler = {}
      goster = lambda do
        d = Tema.duzen
        sessizce do
          koyu.selected = d["mode"] == "light" ? 1 : 0
          cesit.selected = cesit_ad.keys.index(d["variant"]) || 0
        end
        dugmeler.each { |k, b| k == [d["name"], d["flavour"]] ? b.add_css_class("secili") : b.remove_css_class("secili") }
      end
      arkada(-> { JSON.parse(caelestia("scheme", "list")) }) do |l|
        l.sort_by { |ad, _| ad == "dynamic" ? "" : ad }.each do |ad, turler|
          turler.each { |tur, renk| akis.append(dugmeler[[ad, tur]] = renk_karti(ad, tur, renk, turler.size)) }
        end
        goster.call
      end
      @tazele["ozel:renkler"] = goster
      [mod, kartlar]
    end

    def renk_karti(ad, tur, renk, kac)
      b = Gtk::Button.new
      b.add_css_class("renk-karti")
      k = Gtk::Box.new(:vertical, 8)
      isim = ad == "dynamic" ? "Duvar kâğıdından" : ad.capitalize
      isim += " · #{tur}" if kac > 1
      e = Gtk::Label.new(isim)
      e.xalign = 0
      e.ellipsize = :end
      cizim = Gtk::DrawingArea.new
      cizim.set_size_request(120, 22)
      renkler = %w[primary secondary tertiary error].filter_map { |r| renk[r] }
      cizim.set_draw_func do |_, cr, _, boy|
        renkler.each_with_index do |r, i|
          cr.set_source_rgb(*r.scan(/../).map { |x| x.hex / 255.0 })
          cr.arc(boy / 2.0 + i * (boy + 5), boy / 2.0, boy / 2.0, 0, 2 * Math::PI)
          cr.fill
        end
      end
      k.append(e)
      k.append(cizim)
      b.child = k
      if (z = renk["surface"]).to_s.match?(/\A\h{6}\z/)
        ozel_css(b, "background: ##{z}; color: ##{renk["onSurface"]};")
      end
      b.signal_connect("clicked") { renk_yap("-n", ad, "-f", tur) }
      b
    end

    def ozel_css(w, govde)
      @css_say = @css_say.to_i + 1
      w.name = "hp#{@css_say}"
      p = Gtk::CssProvider.new
      p.load_from_string("#hp#{@css_say} { #{govde} }")
      Gtk::StyleContext.add_provider_for_display(Gdk::Display.default, p, Gtk::StyleProvider::PRIORITY_USER + 2)
    end

    def renk_yap(*secenek)
      arkada(-> { caelestia("scheme", "set", *secenek) }) unless @sessiz
    end

    # --- Ekranlar ---

    def ozel_ekranlar
      ust = grup_yap("Yerleşim")
      cizim = Gtk::DrawingArea.new
      cizim.set_size_request(-1, 190)
      cizim.add_css_class("card")
      ust.add(cizim)
      ekranlar = Soket.var? ? Ekran.hepsi(@hypr) : []
      cizim.set_draw_func { |_, cr, en, boy| yerlesim_ciz(cr, en, boy, ekranlar.select(&:acik?)) }
      gruplar = ekranlar.map { |e| ekran_grubu(e, ekranlar) }
      @tazele["ozel:ekranlar"] = -> { sayfayi_yenile(:ekranlar) if Soket.var? && Ekran.hepsi(@hypr).map(&:j) != ekranlar.map(&:j) }
      [ust, *gruplar]
    end

    def yerlesim_ciz(cr, en, boy, ekranlar)
      return if ekranlar.empty?

      kutu = ekranlar.map { |e| [e.j["x"], e.j["y"], *e.alan] }
      x0 = kutu.map { |k| k[0] }.min
      y0 = kutu.map { |k| k[1] }.min
      tw = kutu.map { |k| k[0] + k[2] }.max - x0
      th = kutu.map { |k| k[1] + k[3] }.max - y0
      o = [(en - 40.0) / tw, (boy - 40.0) / th].min
      kx = (en - tw * o) / 2
      ky = (boy - th * o) / 2
      r, g, b = Tema.duzen.dig("colours", "primary").to_s.then { |h| h.match?(/\A\h{6}\z/) ? h.scan(/../).map { |x| x.hex / 255.0 } : [0.4, 0.6, 1] }
      ekranlar.zip(kutu) do |e, (x, y, w, h)|
        cr.rectangle(kx + (x - x0) * o + 3, ky + (y - y0) * o + 3, w * o - 6, h * o - 6)
        cr.set_source_rgba(r, g, b, 0.2)
        cr.fill_preserve
        cr.set_source_rgba(r, g, b, 1)
        cr.line_width = 2
        cr.stroke
        cr.select_font_face("sans-serif", :normal, :bold)
        cr.set_font_size(15)
        u = cr.text_extents(e.ad)
        cr.move_to(kx + (x - x0 + w / 2.0) * o - u.width / 2, ky + (y - y0 + h / 2.0) * o + 5)
        cr.show_text(e.ad)
      end
    end

    def ekran_grubu(e, hepsi)
      g = grup_yap(e.dahili? ? "Dahili ekran" : e.baslik, (e.baslik == e.ad && !e.dahili? ? nil : [e.ad, (e.baslik if e.dahili?)].compact.join(" · ")))
      yeni = {}
      uygula = Gtk::Button.new(label: "Uygula")
      uygula.add_css_class("suggested-action")
      uygula.add_css_class("pill")
      uygula.halign = :end
      uygula.margin_top = 12
      uygula.visible = false
      degis = lambda do |alan, v|
        next if @sessiz

        yeni[alan] = v
        uygula.visible = true
      end
      acik = Adwaita::SwitchRow.new
      acik.title = "Kullan"
      acik.active = e.acik?
      acik.sensitive = !(e.acik? && hepsi.count(&:acik?) == 1) # son açık ekran kapatılamaz
      acik.subtitle = "Tek açık ekran olduğu için kapatılamaz" unless acik.sensitive?
      acik.signal_connect("notify::active") { degis.call("disabled", !acik.active?) }
      g.add(acik)

      kipler = e.kipler
      kip = secim_satiri("Çözünürlük ve yenileme hızı", kipler.map(&:etiket), kipler.index { |k| k.deger == e.simdiki_kip })
      olcek_en, olcek_boy = e.acik? ? [e.en, e.boy] : kipler.first&.deger.to_s.split(/[x@]/).first(2).map(&:to_i)
      olcekler = Ekran.olcekler(olcek_en, olcek_boy)
      olcekler = (olcekler << e.j["scale"].to_f).uniq.sort if e.acik? && olcekler.none? { |x| (x - e.j["scale"]).abs < 0.01 }
      olc = secim_satiri("Ölçek", olcekler.map { |x| "%#{(x * 100).round}" }, olcekler.index { |x| (x - e.j["scale"].to_f).abs < 0.01 } || olcekler.index(1.0))
      olc.subtitle = "Yalnız bulanıklık yapmayan ölçekler"
      kip.signal_connect("notify::selected") do
        d = kipler[kip.selected].deger
        degis.call("mode", d)
        # Yeni çözünürlüğe uymayan ölçek bırakılmaz.
        gen, yuk = d.start_with?("modeline") ? d.split.values_at(2, 6).map(&:to_i) : d.split(/[x@]/).first(2).map(&:to_i)
        uygun = Ekran.olcekler(gen, yuk)
        olcekler = uygun
        sessizce do
          olc.model = Gtk::StringList.new(uygun.map { |x| "%#{(x * 100).round}" })
          olc.selected = uygun.index { |x| (x - (yeni["scale"] || e.j["scale"].to_f)).abs < 0.01 } || uygun.index(1.0) || 0
        end
        yeni["scale"] = uygun[olc.selected]
      end
      olc.signal_connect("notify::selected") { degis.call("scale", olcekler[olc.selected]) if olcekler[olc.selected] }
      yon = secim_satiri("Yön", Ekran::YONLER, e.j["transform"].to_i)
      yon.signal_connect("notify::selected") { degis.call("transform", yon.selected) }
      vrr = secim_satiri("Değişken yenileme hızı", ["Kapalı", "Açık", "Yalnız tam ekranda"], (@hypr.durum.dig("ekranlar", e.ad, "vrr") || (e.j["vrr"] ? 1 : 0)))
      vrr.signal_connect("notify::selected") { degis.call("vrr", vrr.selected) }
      [kip, olc, yon, vrr].each { |x| g.add(x) }
      if hepsi.size > 1
        konum = %w[x y].map { |a| [a, e.acik? ? e.j[a] : 0] }.to_h
        konum.each_key do |a|
          s = Adwaita::SpinRow.new(Gtk::Adjustment.new(konum[a], -16_384, 16_384, 10, 100, 0), 1, 0)
          s.title = a == "x" ? "Yatay konum" : "Dikey konum"
          s.signal_connect("notify::value") do
            konum[a] = s.value.round
            degis.call("position", "#{konum["x"]}x#{konum["y"]}")
          end
          g.add(s)
        end
      end
      uygula.signal_connect("clicked") { guvenli { ekran_dene(e, yeni.dup) } }
      g.add(uygula)
      g
    end

    def secim_satiri(baslik, adlar, secili)
      w = Adwaita::ComboRow.new
      w.title = baslik
      w.model = Gtk::StringList.new(adlar)
      w.selected = secili || 0
      w
    end

    EKRAN_ONAY_SN = ENV["HYPRPADROS_DENEME"] ? 4 : 15

    # Önce yalnız dener; 15 saniyede onay gelmezse eski hâline döner. Onaysız ayar dosyaya yazılmaz.
    def ekran_dene(e, degisen)
      eski = e.kural
      yeni = e.kural(degisen)
      @hypr.ekran_uygula(e.ad, yeni)
      kalan = EKRAN_ONAY_SN
      d = Adwaita::AlertDialog.new("Ekran böyle kalsın mı?", nil)
      metin = -> { d.body = "Onaylamazsanız #{kalan} saniye sonra eski ayara dönülecek." }
      metin.call
      d.add_response("geri", "Geri al")
      d.add_response("kalsin", "Kalsın")
      d.set_response_appearance("kalsin", :suggested)
      d.default_response = "geri"
      d.close_response = "geri"
      bitti = false
      d.signal_connect("response") do |_, yanit|
        next if bitti

        bitti = true
        guvenli do
          if yanit == "kalsin"
            @hypr.ekran_kaydet(e.ad, yeni)
            bildir("Ekran ayarı kaydedildi")
          else
            @hypr.ekran_uygula(e.ad, eski)
          end
        end
        GLib::Timeout.add(700) { sayfayi_yenile(:ekranlar) && false }
      end
      GLib::Timeout.add_seconds(1) do
        kalan -= 1
        if bitti then false
        elsif kalan <= 0
          d.close
          false
        else
          metin.call
          true
        end
      end
      d.present(@pencere)
    end

    # --- Klavye ve imleç ---

    GECIS = { "" => "Yok", "grp:win_space_toggle" => "Super + Boşluk", "grp:alt_shift_toggle" => "Alt + Shift",
              "grp:ctrl_shift_toggle" => "Ctrl + Shift", "grp:caps_toggle" => "Caps Lock" }.freeze

    def klavye_duzenleri
      @klavye_duzenleri ||= begin
        metin = File.read("/usr/share/X11/xkb/rules/evdev.lst")
        l = metin[/^! layout\n(.*?)\n\n/m, 1].lines.to_h { |s| s.strip.split(/\s+/, 2) }
        one = { "tr" => "Türkçe", "us" => "İngilizce (ABD)", "gb" => "İngilizce (Birleşik Krallık)", "de" => "Almanca", "fr" => "Fransızca" }
        one.merge(l.reject { |k, _| one.key?(k) })
      rescue SystemCallError
        { "tr" => "Türkçe", "us" => "İngilizce (ABD)" }
      end
    end

    def ozel_klavye
      g = grup_yap("Klavye düzeni")
      kodlar = klavye_duzenleri.keys
      adlar = klavye_duzenleri.map { |k, a| "#{a} (#{k})" }
      ara = lambda do |w|
        w.expression = Gtk::PropertyExpression.new(Gtk::StringObject.gtype, nil, "string")
        w.enable_search = true
        w
      end
      bir = ara.call(secim_satiri("Düzen", adlar, 0))
      iki = ara.call(secim_satiri("İkinci düzen", ["Yok"] + adlar, 0))
      varyant = Adwaita::ComboRow.new
      varyant.title = "Türkçe klavye"
      varyant.model = Gtk::StringList.new(["Q klavye", "F klavye"])
      gecis = secim_satiri("Düzen değiştirme tuşu", GECIS.values, 0)
      yaz = lambda do |alan, v|
        gecmise_ekle(:hypr, "input:#{alan}")
        v.empty? ? @hypr.sifirla("input:#{alan}") : @hypr.yaz("input:#{alan}", v)
        kaydet_ertele
      end
      duzen_yaz = lambda do
        next if @sessiz

        guvenli do
          d = @hypr.al("input:kb_layout").to_s.split(",")
          v = @hypr.al("input:kb_variant").to_s.split(",", -1)
          yeni = [kodlar[bir.selected], (kodlar[iki.selected - 1] if iki.selected.positive?), *d.drop(2)].compact
          var = yeni.each_with_index.map { |k, i| k == "tr" ? (varyant.selected == 1 ? "f" : "") : (d[i] == k ? v[i].to_s : "") }
          # Varyant sayısı düzen sayısını tutmazsa klavye eşlemi derlenmez; önce varyant boşaltılır.
          yaz.call("kb_variant", "") unless v.all?(&:empty?)
          yaz.call("kb_layout", yeni.join(","))
          yaz.call("kb_variant", var.join(",")) unless var.all?(&:empty?)
        end
        varyant.visible = kodlar[bir.selected] == "tr"
      end
      [bir, iki, varyant].each { |w| w.signal_connect("notify::selected") { duzen_yaz.call } }
      gecis.signal_connect("notify::selected") do
        next if @sessiz

        guvenli do
          diger = @hypr.al("input:kb_options").to_s.split(",").reject { |x| x.start_with?("grp:") }
          yaz.call("kb_options", (diger + [GECIS.keys[gecis.selected]]).reject(&:empty?).join(","))
        end
      end
      goster = lambda do
        sessizce do
          d = @hypr.al("input:kb_layout").to_s.split(",")
          bir.selected = kodlar.index(d[0]) || 0
          iki.selected = d[1] ? (kodlar.index(d[1]) || -1) + 1 : 0
          varyant.selected = @hypr.al("input:kb_variant").to_s.split(",").include?("f") ? 1 : 0
          varyant.visible = d[0] == "tr"
          gecis.selected = GECIS.keys.index(@hypr.al("input:kb_options").to_s.split(",").find { |x| x.start_with?("grp:") } || "") || 0
        end
      end
      goster.call
      @tazele["ozel:klavye"] = goster
      [bir, varyant, iki, gecis].each { |x| g.add(x) }
      [g]
    end

    # --- Fare imleci ---

    IMLEC = Sayfalar::Satir.new(depo: :imlec, yol: "tema", tur: :imlec)

    def ozel_imlec
      depo = @depolar[:imlec]
      eksik = depo.eksik
      g = grup_yap("Fare imleci", (("Caelestia'nın varsayılan imleci (#{eksik}) kurulu değil. Aşağıdan birini seçin." if eksik)))
      kutu = Gtk::Box.new(:horizontal, 6)
      kutu.append(dugme("web-browser-symbolic", "İnternette imleç ara") { Gtk::UriLauncher.new("https://www.gnome-look.org/browse?cat=107").launch(@pencere, nil) { nil } })
      kutu.append(dugme("list-add-symbolic", "İndirilen paketi kur") { imlec_paketi_sec })
      g.header_suffix = kutu
      akis = Gtk::FlowBox.new
      akis.selection_mode = :none
      akis.min_children_per_line = 2
      akis.max_children_per_line = 3
      akis.column_spacing = akis.row_spacing = 10
      akis.homogeneous = true
      g.add(akis)
      kartlar = Imlec.temalar.to_h do |t|
        k = imlec_karti(t)
        k.signal_connect("clicked") { degisti(IMLEC, depo.al.merge("tema" => t.ad)) }
        akis.append(k)
        [t.ad, k]
      end

      boyutlar = (Imlec::BOYUTLAR | [depo.al["boyut"]]).sort
      boyut = secim_satiri("Boyut", boyutlar.map { |b| "#{b} px" }, boyutlar.index(depo.al["boyut"]))
      boyut.signal_connect("notify::selected") { degisti(IMLEC, depo.al.merge("boyut" => boyutlar[boyut.selected])) unless @sessiz }
      b = grup_yap(nil, "Açık olan bazı uygulamalar yeni imleci yeniden açılınca gösterir.")
      b.add(boyut)
      goster = lambda do
        im = depo.al
        kartlar.each { |ad, k| ad == im["tema"] ? k.add_css_class("secili") : k.remove_css_class("secili") }
        sessizce { boyut.selected = boyutlar.index(im["boyut"]) || boyut.selected }
      end
      goster.call
      @tazele[IMLEC.kimlik] = goster
      [g, b]
    end

    def imlec_karti(tema)
      d = Gtk::Button.new
      %w[duvar imlec-karti].each { |c| d.add_css_class(c) }
      ornek = Gtk::Box.new(:horizontal, 10)
      ornek.halign = :center
      Imlec::ORNEKLER.each do |adlar|
        y = Imlec.ornek_dosyasi(tema.klasor, adlar)
        r = y && Imlec.goruntu(y, 32) or next
        im = Gtk::Image.new
        im.pixel_size = 32
        im.paintable = Gdk::MemoryTexture.new(r.en, r.boy, :b8g8r8a8_premultiplied, GLib::Bytes.new(r.pikseller), r.en * 4)
        ornek.append(im)
      end
      ad = Gtk::Label.new(tema.baslik)
      ad.ellipsize = :end
      ic = Gtk::Box.new(:vertical, 12)
      [ornek, ad].each { |x| ic.append(x) }
      d.child = ic
      d.tooltip_text = tema.klasor
      d
    end

    def imlec_paketi_sec
      s = Gtk::FileDialog.new
      s.title = "İmleç paketi seç"
      f = Gtk::FileFilter.new
      f.name = "Paketler (.tar.gz, .tar.xz, .zip)"
      %w[*.tar.gz *.tgz *.tar.xz *.txz *.tar.zst *.tar.bz2 *.tar *.zip *.7z].each { |k| f.add_pattern(k) }
      s.default_filter = f
      s.open(@pencere, nil) do |_, sonuc|
        yol = begin
          s.open_finish(sonuc).path
        rescue Gtk::DialogError, GLib::Error
          nil # vazgeçildi
        end
        imlec_kur(yol) if yol
      end
    end

    def imlec_kur(yol)
      arkada(-> { Imlec.kur(yol) }) do |adlar|
        bildir("Kuruldu: #{adlar.join(", ")}")
        sayfayi_yenile(:imlec)
      end
    end

    # --- Uygulamalar ---

    def uygulama_sec(baslik, simdiki)
      d = Adwaita::AlertDialog.new(baslik, "Listeden seçin ya da komutu yazın.")
      giris = Adwaita::EntryRow.new
      giris.title = "Komut"
      giris.text = simdiki
      liste = Gio::AppInfo.all.select(&:should_show?).filter_map do |a|
        k = a.commandline.to_s.gsub(/\s*%[a-zA-Z]/, "").strip
        [a.name, k] unless k.empty?
      end.uniq.sort_by { |ad, _| ad.downcase }
      sec = secim_satiri("Uygulama", ["Seçin…"] + liste.map(&:first), 0)
      sec.expression = Gtk::PropertyExpression.new(Gtk::StringObject.gtype, nil, "string")
      sec.enable_search = true
      sec.signal_connect("notify::selected") { giris.text = liste[sec.selected - 1][1] if sec.selected.positive? }
      kutu = Gtk::ListBox.new
      kutu.selection_mode = :none
      kutu.add_css_class("boxed-list")
      [sec, giris].each { |x| kutu.append(x) }
      kutu.set_size_request(380, -1)
      d.extra_child = kutu
      d.add_response("vazgec", "Vazgeç")
      d.add_response("tamam", "Kaydet")
      d.set_response_appearance("tamam", :suggested)
      d.default_response = "tamam"
      d.signal_connect("response") { |_, y| guvenli { yield giris.text.strip } if y == "tamam" && !giris.text.strip.empty? }
      d.present(@pencere)
    end

    def ozel_baslangic
      g = grup_yap("Başlangıçta aç", "Oturum açılınca kendiliğinden çalışır")
      g.header_suffix = dugme("list-add-symbolic", "Ekle") do
        uygulama_sec("Başlangıca ekle", "") do |k|
          @hypr.liste_yaz("baslangic", @hypr.durum["baslangic"] + [{ "komut" => k }])
          sayfayi_yenile(:uygulamalar)
        end
      end
      l = @hypr.durum["baslangic"]
      g.add(eylem_satiri("Henüz bir şey eklenmedi", "Sağ üstteki artı ile ekleyin")) if l.empty?
      l.each_with_index do |x, i|
        r = eylem_satiri(x["komut"])
        r.add_suffix(dugme("user-trash-symbolic", "Kaldır") do
          @hypr.liste_yaz("baslangic", l.reject.with_index { |_, j| j == i })
          sayfayi_yenile(:uygulamalar)
        end)
        g.add(r)
      end
      [g]
    end

    # --- Kısayollar ---

    def ozel_kisayollar
      if @degisken.hata
        g = grup_yap("Kısayollar okunamadı", @degisken.hata.message)
        return [g]
      end
      benim = grup_yap("Kendi kısayollarınız", "Bir tuşa istediğiniz uygulamayı ya da komutu bağlayın")
      benim.header_suffix = dugme("list-add-symbolic", "Ekle") { kisayol_ekle }
      l = @hypr.durum["kisayollar"]
      benim.add(eylem_satiri("Henüz kısayol eklenmedi", "Sağ üstteki artı ile ekleyin")) if l.empty?
      l.each_with_index do |k, i|
        r = eylem_satiri(k["komut"])
        r.add_suffix(tus_etiketi(k["tus"]))
        r.add_suffix(dugme("user-trash-symbolic", "Sil") do
          @hypr.liste_yaz("kisayollar", l.reject.with_index { |_, j| j == i })
          sayfayi_yenile(:kisayollar)
        end)
        benim.add(r)
      end

      rakam = grup_yap("Rakamlarla", "Seçilen tuşlar 1-9 ve 0 ile birlikte çalışır")
      Kisayollar::RAKAMLI.each do |ad, baslik|
        s = Sayfalar::Satir.new(depo: :degisken, yol: ad, tur: :secim, baslik:, o: { secenekler: Kisayollar::RAKAMLI_SECENEK.to_h { |x| [x, "#{x} + 0-9"] } })
        rakam.add(satir_kur(s))
      end

      gruplar = Kisayollar::GRUPLAR.map do |baslik, girdiler|
        g = grup_yap(baslik)
        girdiler.each { |ad, etiket| g.add(kisayol_satiri(ad, etiket)) }
        g
      end
      [benim, *superwhisper_grubu, *gruplar, rakam]
    end

    # --- Superwhisper ---

    def superwhisper_grubu
      return [] unless @sw.var?

      g = grup_yap("Superwhisper", "Sesle yazma tuşları")
      if @sw.hata
        g.add(eylem_satiri("Tuşlar okunamadı", @sw.hata.message))
        return [g]
      end
      unless @sw.bagli?
        r = eylem_satiri("Tuşlar Hyprland'e bağlı değil", "Superwhisper'da seçili tuşlar şu an çalışmıyor")
        d = Gtk::Button.new(label: "Bağla")
        d.valign = :center
        d.add_css_class("suggested-action")
        d.signal_connect("clicked") do
          guvenli do
            @sw.bagla
            bildir("Superwhisper tuşları bağlandı")
            sayfayi_yenile(:kisayollar)
          end
        end
        r.add_suffix(d)
        g.add(r)
      end
      Superwhisper::TUSLAR.each { |id, (baslik, alt)| g.add(superwhisper_satiri(id, baslik, alt)) }
      g.add(superwhisper_fare)
      [g]
    end

    def superwhisper_satiri(id, baslik, alt)
      r = eylem_satiri(baslik, alt)
      d = Gtk::Button.new
      %w[flat tus-dugmesi].each { |c| d.add_css_class(c) }
      d.valign = :center
      d.tooltip_text = "Değiştir ya da kaldır"
      d.signal_connect("clicked") { guvenli { superwhisper_duzenle(id, baslik) } }
      r.add_suffix(d)
      goster = -> { d.child = tus_etiketi(@sw.al(id).empty? ? nil : Superwhisper.goster(@sw.al(id))) }
      goster.call
      @tazele["superwhisper:#{id}"] = goster
      @satir["superwhisper:#{id}"] = r
      r
    end

    def superwhisper_fare
      secenek = Superwhisper::FARE.dup
      simdi = @sw.al("mouse")
      secenek[simdi] = simdi unless secenek.key?(simdi)
      w = secim_satiri("Fareyle konuş", secenek.values, secenek.keys.index(simdi))
      w.subtitle = "Yan düğmeyi basılı tutarak"
      w.signal_connect("notify::selected") { superwhisper_yaz("mouse", secenek.keys[w.selected]) unless @sessiz }
      @tazele["superwhisper:mouse"] = -> { sessizce { w.selected = secenek.keys.index(@sw.al("mouse")) || 0 } }
      w
    end

    def superwhisper_yaz(id, deger)
      bagliydi = @sw.bagli?
      degisti(Sayfalar::Satir.new(depo: :superwhisper, yol: id, tur: :tus), deger)
      GLib::Idle.add { sayfayi_yenile(:kisayollar); false } if !bagliydi && @sw.bagli?
      @sw.al(id) == deger
    end

    def superwhisper_duzenle(id, baslik)
      simdiki = @sw.al(id)
      kaldir = simdiki.empty? ? nil : -> { superwhisper_yaz(id, "") }
      tus_yakala(baslik, simdiki, kaldir:, sw: id) do |yeni|
        next if yeni == simdiki

        # Superwhisper başkasının tuttuğu tuşu almaz: önce boşalt, yine de olmazsa eski sahibine geri ver.
        adim = @gecmis.size
        kisisel = @hypr.durum["kisayollar"]
        tusu_bosalt(yeni, nil, sw: id)
        next if superwhisper_yaz(id, yeni)

        @gecmis.pop if @gecmis.last&.first(2) == [:superwhisper, id]
        geri_al while @gecmis.size > adim
        @hypr.liste_yaz("kisayollar", kisisel) unless kisisel == @hypr.durum["kisayollar"]
      end
    end

    def tus_etiketi(metin)
      e = Gtk::Label.new(metin.to_s.empty? ? "yok" : Kisayollar.goster(metin))
      e.add_css_class("tus")
      e.valign = :center
      e
    end

    # Her tuş ayrı bir düğmedir: tıklayınca o tuş değişir ya da kaldırılır; artı yenisini ekler.
    def kisayol_satiri(ad, etiket)
      r = eylem_satiri(etiket)
      kutu = Gtk::Box.new(:horizontal, 6)
      kutu.valign = :center
      r.add_suffix(kutu)
      r.add_suffix(dugme("list-add-symbolic", "Bir tuş daha ekle") { kisayol_duzenle(ad, etiket, nil) })
      sifir = dugme("edit-undo-symbolic", "Varsayılana dön") { sifirla(Sayfalar::Satir.new(depo: :degisken, yol: ad)) }
      r.add_suffix(sifir)
      goster = lambda do
        while (c = kutu.first_child) do kutu.remove(c) end
        kisayol_tuslari(ad).each_with_index do |t, i|
          d = Gtk::Button.new
          d.child = tus_etiketi(t)
          %w[flat tus-dugmesi].each { |c| d.add_css_class(c) }
          d.tooltip_text = "Değiştir ya da kaldır"
          d.signal_connect("clicked") { guvenli { kisayol_duzenle(ad, etiket, i) } }
          kutu.append(d)
        end
        kutu.append(tus_etiketi(nil)) if kisayol_tuslari(ad).empty?
        r.title_lines = 1
        sifir.visible = !@degisken.ham(ad).nil?
      end
      goster.call
      @tazele["degisken:#{ad}"] = goster
      @satir["degisken:#{ad}"] = r
      r
    end

    def kisayol_tuslari(ad) = Array(@degisken.al(ad)).reject { |t| t.to_s.strip.empty? }

    def kisayol_yaz(ad, liste)
      liste = liste.uniq { |t| Kisayollar.anahtar(t) || t }
      degisti(Sayfalar::Satir.new(depo: :degisken, yol: ad, tur: :tus), liste.size > 1 ? liste : liste.first.to_s)
    end

    def kisayol_duzenle(ad, etiket, sira)
      l = kisayol_tuslari(ad)
      kaldir = sira && -> { kisayol_yaz(ad, l.reject.with_index { |_, i| i == sira }) }
      tus_yakala(etiket, sira && l[sira], haric: ad, kaldir:) do |yeni|
        sira ? l[sira] = yeni : l << yeni
        kisayol_yaz(ad, l)
      end
    end

    # Aynı tuş iki işi birden yapmasın diye eski sahibinden alınır.
    def tusu_bosalt(tus, haric, sw: nil)
      while (c = tus_cakismasi(tus, haric, sw))
        tur, ad, etiket = c
        a = Kisayollar.anahtar(tus)
        case tur
        when :degisken then kisayol_yaz(ad, kisayol_tuslari(ad).reject { |t| Kisayollar.anahtar(t) == a })
        when :kisisel then @hypr.liste_yaz("kisayollar", @hypr.durum["kisayollar"].reject { |k| Kisayollar.anahtar(k["tus"]) == a })
        when :superwhisper then superwhisper_yaz(ad, "")
        else return
        end
        # Yazılamadıysa (hata bildirildi) döngüde kalma.
        return if tus_cakismasi(tus, haric, sw)&.first(2) == [tur, ad]

        bildir("#{Kisayollar.goster(tus)} artık “#{etiket}” için kullanılmıyor")
      end
    end

    # sw: düzenlenen Superwhisper işi. Onun kendi tuşları Hyprland'de bağlı görünür ama çakışma değildir.
    def tus_cakismasi(tus, haric, sw = nil)
      a = Kisayollar.anahtar(tus)
      return if sw && a && a == Kisayollar.anahtar(@sw.al(sw))

      c = Kisayollar.cakisma(tus, @degisken, @hypr, haric:, sw: @sw)
      c unless sw && c&.first == :superwhisper && %w[hold toggle] - [sw, c[1]] == []
    end

    def kisayol_ekle
      uygulama_sec("Kısayol hangi komutu çalıştırsın?", "") do |komut|
        tus_yakala(komut, nil) do |tus|
          @hypr.liste_yaz("kisayollar", @hypr.durum["kisayollar"] + [{ "tus" => tus, "komut" => komut }])
          sayfayi_yenile(:kisayollar)
        end
      end
    end

    # Tuş birleşimini dinler. Hyprland'in kendi kısayolları bu sırada geçici olarak susturulur.
    def tus_yakala(baslik, simdiki, haric: nil, kaldir: nil, sw: nil)
      duzelt = sw ? Superwhisper.method(:duzelt) : Kisayollar.method(:duzelt)
      d = Adwaita::AlertDialog.new(baslik, if sw then "Yeni tuşa basın: F1-F24, sağdaki Ctrl, Alt ya da Super, ya da SUPER + B gibi bir birleşim."
                                           else "Yeni tuşlara SUPER, CTRL ya da ALT ile birlikte basın. İsterseniz aşağıya da yazabilirsiniz."
                                           end)
      giris = Adwaita::EntryRow.new
      giris.title = "Tuşlar (örneğin SUPER + B)"
      giris.text = simdiki.to_s
      kutu = Gtk::ListBox.new
      kutu.selection_mode = :none
      kutu.add_css_class("boxed-list")
      kutu.append(giris)
      kutu.set_size_request(380, -1)
      uyari = Gtk::Label.new
      uyari.wrap = true
      uyari.add_css_class("uyari")
      ic = Gtk::Box.new(:vertical, 12)
      [kutu, uyari].each { |x| ic.append(x) }
      d.extra_child = ic
      d.add_response("vazgec", "Vazgeç")
      if kaldir
        d.add_response("kaldir", "Kaldır")
        d.set_response_appearance("kaldir", :destructive)
      end
      d.add_response("tamam", "Kaydet")
      d.set_response_appearance("tamam", :suggested)
      bak = lambda do
        duz = duzelt.call(giris.text)
        c = duz && tus_cakismasi(duz, haric, sw)
        uyari.text = if duz.nil?
                       if giris.text.empty? then ""
                       else sw ? "Superwhisper bu tuşu desteklemiyor. Harf, rakam, F1-F24, Space, Tab, Enter ve Escape olur." : "Bu biçim tanınmadı."
                       end
                     elsif c.nil? then ""
                     elsif c[0] == :sabit && sw then "Bu tuşlar buradan değiştirilemeyen bir kısayolda kullanılıyor (#{c[2]}). Başka bir tuş seçin."
                     elsif c[0] == :sabit then "Bu tuşlar buradan değiştirilemeyen bir kısayolda da var (#{c[2]}). Kaydederseniz ikisi birden çalışır."
                     else "Bu tuşlar şu an “#{c[2]}” için kullanılıyor. Kaydederseniz oradan kaldırılır."
                     end
        uyari.visible = !uyari.text.empty?
        d.set_response_enabled("tamam", !duz.nil? && !(sw && c&.first == :sabit))
      end
      giris.signal_connect("notify::text") { guvenli { bak.call } }
      bak.call
      dinle = Gtk::EventControllerKey.new
      dinle.propagation_phase = :capture
      tek_super = false
      yalniz = nil # sw: tek başına basılan Ctrl/Alt/Shift/Super
      dinle.signal_connect("key-pressed") do |_, tus, kod, durum|
        tek_super = Gdk::Keyval.to_name(tus).to_s.start_with?("Super_")
        yalniz = yalniz.nil? && sw ? Superwhisper::YAN[Gdk::Keyval.to_name(tus)] : nil
        ad = sw ? olaydan_superwhisper(tus, kod, durum) : olaydan_kisayol(tus, kod, durum)
        next false unless ad

        giris.text = ad
        true
      end
      # Yalnız başlatıcı tek başına Super ile açılabilir; Caelestia bunu bırakınca çalışacak biçimde bağlıyor.
      dinle.signal_connect("key-released") do |_, tus, *_|
        giris.text = "SUPER + SUPER_L" if tek_super && haric == "kbLauncher" && Gdk::Keyval.to_name(tus) == "Super_L"
        tek_super = false
        giris.text = yalniz if yalniz && yalniz == Superwhisper::YAN[Gdk::Keyval.to_name(tus)]
        yalniz = nil
      end
      d.add_controller(dinle)
      yuzey = @pencere.surface
      yuzey.inhibit_system_shortcuts(nil) if yuzey.respond_to?(:inhibit_system_shortcuts)
      d.signal_connect("closed") { yuzey.restore_system_shortcuts if yuzey.respond_to?(:restore_system_shortcuts) }
      d.signal_connect("response") do |_, y|
        guvenli do
          case y
          when "kaldir" then kaldir.call
          when "tamam"
            yeni = duzelt.call(giris.text)
            tusu_bosalt(yeni, haric) unless sw
            yield yeni
          end
        end
      end
      d.present(@pencere)
      d.focus = nil
    end

    MASKE = { "SUPER" => 1 << 26, "CTRL" => 1 << 2, "ALT" => 1 << 3, "SHIFT" => 1 }.freeze

    # nil: tek başına değiştirici ya da düz yazı; kutuya yazılmaya bırakılır.
    def olaydan_kisayol(tus, kod, durum)
      durum = durum.to_i
      mod = MASKE.select { |_, m| durum.anybits?(m) }.keys
      ad = Gdk::Keyval.to_name(tus).to_s
      return if ad.match?(/\A(Shift|Control|Alt|Super|Meta|Hyper|ISO_Level|Caps|Num)_/)

      ad = "Tab" if ad == "ISO_Left_Tab" # Shift + Tab böyle gelir

      ozel = ad.match?(/\A(F\d+|XF86.*|Print|Pause|Menu|Scroll_Lock|Insert|Home|End|Page_.*)\z/)
      return if (mod - ["SHIFT"]).empty? && !ozel

      ad = ad.upcase if ad.match?(/\A[a-zA-Z]\z/)
      # Shift basılıyken gelen simge (ör. "exclam") Hyprland'in beklediği ad değil; tuş kodu her düzende çalışır.
      ad = "code:#{kod}" if ad.empty? || ad.match?(/\AKP_/) || (mod.include?("SHIFT") && !ozel && !ad.match?(/\A([A-Z]|Return|Tab|space|Up|Down|Left|Right|Escape|BackSpace|Delete)\z/))
      Kisayollar.duzelt((mod + [ad]).join(" + "))
    end

    # Tek başına F tuşları ve Escape de olur; Shift'li rakam simge olarak geldiği için tuş kodundan okunur.
    def olaydan_superwhisper(tus, kod, durum)
      mod = MASKE.select { |_, m| durum.to_i.anybits?(m) }.keys
      ad = Gdk::Keyval.to_name(tus).to_s
      return if Superwhisper::YAN.key?(ad)

      ad = "Tab" if ad == "ISO_Left_Tab"
      ad = ((kod - 9) % 10).to_s if kod.between?(10, 19)
      return if mod.empty? && !ad.match?(/\A(F\d+|Escape)\z/)

      Superwhisper.duzelt((mod + [ad]).join("+")) || (mod - ["SHIFT"]).any? && (mod + [ad]).join("+") || nil
    end

    # --- Boşta kalınca ---

    BOSTA = { "lock" => ["Ekranı kilitle", "lock"], "dpms off" => ["Ekranı kapat", "dpms off"],
              "uyku" => ["Uykuya geç", ["suspendThenHibernate"]] }.freeze

    def bosta_turu(g)
      e = Array(g["idleAction"]).join(" ")
      e.match?(/suspend/i) ? "uyku" : e
    end

    def ozel_bosta
      g = grup_yap("Bilgisayar boştayken")
      s = Sayfalar::Satir.new(depo: :kabuk, yol: "general.idle.timeouts")
      sureler = [0, 60, 120, 180, 300, 600, 900, 1200, 1800, 2700, 3600, 7200]
      ad = ->(sn) { sn.zero? ? "Hiçbir zaman" : (sn < 60 || (sn % 60).positive? ? "#{sn} saniye sonra" : "#{sn / 60} dakika sonra") }
      goster = BOSTA.map do |tur, (baslik, eylem)|
        secenek = sureler.dup
        w = secim_satiri(baslik, secenek.map(&ad), 0)
        w.signal_connect("notify::selected") do
          next if @sessiz

          sn = secenek[w.selected]
          l = al(s).map(&:dup)
          girdi = l.find { |x| bosta_turu(x) == tur }
          l << (girdi = { "idleAction" => eylem }) unless girdi
          girdi["returnAction"] ||= "dpms on" if tur == "dpms off"
          girdi["enabled"] = sn.positive?
          girdi["timeout"] = sn if sn.positive?
          degisti(s, l)
        end
        g.add(w)
        lambda do
          girdi = al(s).find { |x| bosta_turu(x) == tur }
          sn = girdi.nil? || girdi["enabled"] == false ? 0 : girdi["timeout"].to_i
          unless secenek.include?(sn)
            secenek << sn
            w.model.append(ad.call(sn))
          end
          w.selected = secenek.index(sn)
        end
      end
      hepsi = -> { sessizce { goster.each(&:call) } }
      hepsi.call
      @tazele[s.kimlik] = hepsi
      [g]
    end

    # --- Yedekler ve bakım ---

    def ozel_bakim
      den = grup_yap("Denetim")
      Denetim.hepsi(@hypr, @kabuk, @degisken).each do |durum, baslik, alt|
        r = eylem_satiri(baslik, alt)
        im = Gtk::Image.new(icon_name: { iyi: "object-select-symbolic", uyari: "dialog-warning-symbolic", kotu: "dialog-error-symbolic" }[durum])
        im.add_css_class(durum.to_s)
        r.add_prefix(im)
        den.add(r)
      end

      is = grup_yap("Bakım")
      [["Kabuğu yeniden başlat", "Çubuk ve paneller birkaç saniye kaybolur", -> { arkada(-> { caelestia("shell", "-r", "-d") }) { bildir("Kabuk yeniden başladı") } }],
       ["Hyprland ayarlarını yeniden yükle", nil, -> { Soket.yenile; bildir("Yeniden yüklendi") }],
       ["Caelestia'nın kendi ayarları", "Ağ, Bluetooth ve ses aygıtları orada", -> { arkada(-> { ipc("nexus", "open") }) }],
       ["Ayar klasörünü aç", Yol.ayar("caelestia"), -> { Gio::AppInfo.launch_default_for_uri("file://#{Yol.ayar("caelestia")}") }]].each do |b, a, is_yap|
        r = eylem_satiri(b, a)
        r.activatable = true
        r.add_suffix(Gtk::Image.new(icon_name: "go-next-symbolic"))
        r.signal_connect("activated") { guvenli { is_yap.call } }
        is.add(r)
      end

      yed = grup_yap("Yedekler", "Her oturumda ilk değişiklikten önce kendiliğinden alınır")
      yed.header_suffix = dugme("list-add-symbolic", "Şimdi yedekle") do
        @hypr.kaydet
        Yedek.al
        sayfayi_yenile(:bakim)
        bildir("Yedek alındı")
      end
      l = Yedek.liste
      yed.add(eylem_satiri("Henüz yedek yok")) if l.empty?
      l.first(20).each do |k|
        r = eylem_satiri(k.zaman.strftime("%d.%m.%Y  %H:%M:%S"), "#{k.tur} · #{k.dosyalar.size} dosya")
        r.add_suffix(dugme("document-revert-symbolic", "Bu yedeğe dön") do
          onayla("Bu yedeğe dönülsün mü?", "Şimdiki ayarlarınız da önce yedeklenir.", "Geri dön") do
            Yedek.geri_yukle(k)
            @hypr.unut_ve_yukle
            Soket.yenile if Soket.var?
            @gecmis.clear
            hepsini_yenile
            bildir("Yedek geri yüklendi")
          end
        end)
        r.add_suffix(dugme("user-trash-symbolic", "Yedeği sil") do
          onayla("Yedek silinsin mi?", "Bu işlem geri alınamaz.", "Sil", tehlikeli: true) do
            Yedek.sil(k)
            sayfayi_yenile(:bakim)
          end
        end)
        yed.add(r)
      end
      [den, is, yed]
    end
  end
end
