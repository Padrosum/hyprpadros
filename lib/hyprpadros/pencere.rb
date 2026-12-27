# frozen_string_literal: true
require "open3"
%w[kabuk degiskenler ekranlar kisayollar superwhisper imlec sayfalar denetim tema satirlar ozel].each { |d| require_relative d }

module HyprPadros
  class Pencere
    include Satirlar
    include Ozel

    def initialize(uygulama, ilk_sayfa = nil)
      @kabuk = Kabuk.new
      @hypr = Hypr.new
      @degisken = Degiskenler.new
      @sw = Superwhisper.new(@hypr)
      @depolar = { kabuk: @kabuk, hypr: @hypr, degisken: @degisken, superwhisper: @sw, imlec: Imlec.new(@hypr, @degisken) }
      @gecmis = []
      @tazele = {}
      @satir = {}
      @sayfalar = {}
      @bekleyen = {}
      Tema.kur
      kur(uygulama)
      dosyalari_izle
      git((ilk_sayfa || :genel).to_sym)
    end

    attr_reader :pencere

    def goster = @pencere.present

    # --- Satırların kullandığı işlemler ---

    def al(s) = @depolar.fetch(s.depo).al(s.yol)
    def ham(s) = @depolar.fetch(s.depo).ham(s.yol)

    def degisti(s, deger)
      return if @sessiz || al(s) == deger

      guvenli(-> { @tazele[s.kimlik]&.call }) do
        gecmise_ekle(s.depo, s.yol)
        # Boş seçim "belirtme" demek; Hyprland boş değeri kabul etmiyor.
        if s.depo == :hypr && s.tur == :secim && deger == "" then @hypr.sifirla(s.yol)
        else
          (s.o || {})[:yollar] ? s.o[:yollar].each { |y| @kabuk.yaz(y, deger) } : @depolar[s.depo].yaz(s.yol, deger)
        end
        kaydet_ertele if s.depo == :hypr
        @tazele[s.kimlik]&.call unless s.tur == :sirali
      end
    end

    def sifirla(s)
      gecmise_ekle(s.depo, s.yol)
      ((s.o || {})[:yollar] || [s.yol]).each { |y| @depolar[s.depo].sifirla(y) }
      @kabuk.sifirla(s.o[:esle]) if (s.o || {})[:esle]
      @tazele[s.kimlik]&.call
    end

    # Aynı ayarda art arda gelen değişiklikler (kaydırıcı) tek adım sayılır.
    def gecmise_ekle(depo, yol)
      son = @gecmis.last
      return if son && son[0] == depo && son[1] == yol && Time.now - son[3] < 1.5 && (son[3] = Time.now)

      @gecmis << [depo, yol, Marshal.load(Marshal.dump(@depolar[depo].ham(yol))), Time.now]
      @gecmis.shift if @gecmis.size > 100
      @geri.sensitive = true
    end

    def geri_al
      depo, yol, eski = @gecmis.pop
      @geri.sensitive = !@gecmis.empty?
      return unless depo

      eski.nil? ? @depolar[depo].sifirla(yol) : @depolar[depo].yaz(yol, eski)
      kaydet_ertele if depo == :hypr
      hepsini_tazele
      bildir("Geri alındı")
    end

    # Kaydırıcı dururken bir kez çalıştırır.
    def ertele(ad, ms = 120, &blok)
      GLib::Source.remove(@bekleyen.delete(ad)[0]) if @bekleyen[ad]
      kimlik = GLib::Timeout.add(ms) do
        @bekleyen.delete(ad)
        blok.call
        false
      end
      @bekleyen[ad] = [kimlik, blok]
    end

    def kaydet_ertele = ertele(:kaydet, 800) { guvenli { @hypr.kaydet } }

    def bekleyenleri_bitir
      while (ad = @bekleyen.keys.first)
        kimlik, blok = @bekleyen.delete(ad)
        GLib::Source.remove(kimlik)
        blok.call
      end
      guvenli { @hypr.kaydet }
    end

    def sessizce
      eski = @sessiz
      @sessiz = true
      yield
    ensure
      @sessiz = eski
    end

    def guvenli(hatada = nil)
      yield
    rescue AyarHatasi => e
      bildir(e.message)
      hatada&.call
    rescue StandardError => e
      warn "#{e.class}: #{e.message}\n#{e.backtrace.first(8).join("\n")}"
      bildir("Beklenmeyen hata: #{e.message}")
      hatada&.call
    end

    def bildir(metin)
      t = Adwaita::Toast.new(metin.gsub("&", "&amp;").gsub("<", "&lt;"))
      t.timeout = 4
      @bildirimler.add_toast(t)
    end

    # Yavaş işi arka planda yapar, sonucu arayüz döngüsünde verir.
    def arkada(is, &sonra)
      Thread.new do
        sonuc = is.call
        GLib::Idle.add { guvenli { sonra&.call(sonuc) }; false }
      rescue StandardError => e
        GLib::Idle.add { guvenli { raise e }; false }
      end
    end

    def caelestia(*k)
      cikti, hata, durum = Open3.capture3("caelestia", *k)
      raise AyarHatasi, "caelestia #{k.first}: #{hata.strip.lines.last || "başarısız"}" unless durum.success?

      cikti
    rescue Errno::ENOENT
      raise AyarHatasi, "caelestia komutu bulunamadı."
    end

    # Kabuk kapalıysa boş döner.
    def ipc(*k)
      caelestia("shell", *k).strip
    rescue AyarHatasi
      ""
    end

    def onayla(baslik, govde, dugme, tehlikeli: false)
      d = Adwaita::AlertDialog.new(baslik, govde)
      d.add_response("vazgec", "Vazgeç")
      d.add_response("evet", dugme)
      d.set_response_appearance("evet", tehlikeli ? :destructive : :suggested)
      d.signal_connect("response") { |_, y| guvenli { yield } if y == "evet" }
      d.present(@pencere)
    end

    # --- Sayfalar ---

    def git(kimlik, satir = nil)
      s = Sayfalar::LISTE.find { |x| x.kimlik == kimlik } || Sayfalar::LISTE.first
      unless @sayfalar[s.kimlik]
        @sayfalar[s.kimlik] = sayfa_kur(s)
        @yigin.add_named(@sayfalar[s.kimlik], s.kimlik.to_s)
      end
      @yigin.visible_child_name = s.kimlik.to_s
      @baslik.title = s.baslik
      @bolme.show_content = true
      @simdiki = s.kimlik
      # Arama sonuçları açıkken seçim sonuçta kalır.
      r = @yan_hedef.find { |_, h| h[0] == s.kimlik && h.size == 3 }&.first
      @yan.select_row(r) if r
      satiri_goster(satir) if satir
    end

    def sayfa_kur(s)
      p = Adwaita::PreferencesPage.new
      s.gruplar.each do |g|
        if g.satirlar.nil?
          guvenli { send(:"ozel_#{g.baslik}").each { |w| p.add(w) } }
        else
          w = grup_yap(g.baslik, g.alt)
          g.satirlar.each { |x| w.add(satir_kur(x)) }
          p.add(w)
        end
      end
      p
    end

    def sayfayi_yenile(kimlik)
      return unless (eski = @sayfalar.delete(kimlik))

      kap = eski.first_child
      kap = kap.first_child until kap.nil? || kap.is_a?(Gtk::ScrolledWindow)
      yer = kap&.vadjustment&.value
      @yigin.remove(eski)
      return true unless @simdiki == kimlik

      git(kimlik)
      if yer&.positive?
        yeni = @sayfalar[kimlik].first_child
        yeni = yeni.first_child until yeni.nil? || yeni.is_a?(Gtk::ScrolledWindow)
        GLib::Timeout.add(60) { yeni&.vadjustment&.value = yer; false }
      end
      true
    end

    def hepsini_yenile
      [@kabuk, @degisken, @sw].each(&:yukle)
      acik = @simdiki
      @sayfalar.keys.each { |k| sayfayi_yenile(k) unless k == acik }
      @tazele.clear
      @satir.clear
      sayfayi_yenile(acik)
    end

    def hepsini_tazele = @tazele.values.each { |t| guvenli { t.call } }

    def satiri_goster(kimlik)
      GLib::Timeout.add(150) do
        if (w = @satir[kimlik])
          w.grab_focus
          w.add_css_class("vurgu")
          GLib::Timeout.add(1600) { w.remove_css_class("vurgu"); false }
        end
        false
      end
    end

    private

    def kur(uygulama)
      @pencere = Adwaita::ApplicationWindow.new(uygulama)
      @pencere.title = "HyprPadros"
      @pencere.set_default_size(1120, 780)
      @pencere.set_size_request(380, 420)
      @bildirimler = Adwaita::ToastOverlay.new
      @bolme = Adwaita::NavigationSplitView.new
      @bolme.min_sidebar_width = 250
      @bolme.max_sidebar_width = 290
      @bolme.sidebar = Adwaita::NavigationPage.new(yan_panel, "HyprPadros")
      @bolme.content = icerik
      @bildirimler.child = @bolme
      @pencere.content = @bildirimler
      dar = Adwaita::Breakpoint.new(Adwaita::BreakpointCondition.parse("max-width: 720sp"))
      dar.add_setter(@bolme, "collapsed", true)
      @pencere.add_breakpoint(dar)
      @pencere.signal_connect("close-request") { bekleyenleri_bitir; false }
      kisayollari_kur
    end

    def yan_panel
      t = Adwaita::ToolbarView.new
      b = Adwaita::HeaderBar.new
      ara_dug = Gtk::ToggleButton.new
      ara_dug.icon_name = "system-search-symbolic"
      ara_dug.tooltip_text = "Ayar ara (Ctrl + F)"
      b.pack_start(ara_dug)
      menu = Gio::Menu.new
      menu.append("HyprPadros hakkında", "app.hakkinda")
      md = Gtk::MenuButton.new
      md.icon_name = "open-menu-symbolic"
      md.tooltip_text = "Menü"
      md.menu_model = menu
      b.pack_end(md)
      t.add_top_bar(b)
      @ara = Gtk::SearchEntry.new
      @ara.placeholder_text = "Ayar ara"
      @ara.hexpand = true
      @cubuk = Gtk::SearchBar.new
      @cubuk.child = @ara
      @cubuk.connect_entry(@ara)
      ara_dug.bind_property("active", @cubuk, "search-mode-enabled", %i[bidirectional])
      t.add_top_bar(@cubuk)
      @yan = Gtk::ListBox.new
      @yan.add_css_class("navigation-sidebar")
      @yan.selection_mode = :single
      @yan.signal_connect("row-activated") do |_, r|
        k, satir = @yan_hedef[r]
        git(k, satir) if k
      end
      @ara.signal_connect("search-changed") { yani_doldur(@ara.text) }
      @ara.signal_connect("activate") do
        r = @yan.get_row_at_index(0)
        r&.activate
      end
      yani_doldur("")
      kay = Gtk::ScrolledWindow.new
      kay.child = @yan
      kay.vexpand = true
      t.content = kay
      t
    end

    # Türkçe harfleri ve büyük/küçük ayrımını yok sayar: "golge" → "Gölge".
    def sade(m) = m.to_s.tr("İIıŞşĞğÜüÖöÇçÂâ", "iiissgguuooccaa").downcase

    def yani_doldur(sorgu)
      @yan_hedef = {}
      @yan.remove_all
      kelimeler = sade(sorgu).split
      if kelimeler.empty?
        bolum = nil
        Sayfalar::LISTE.each do |s|
          bolum_satiri(bolum = s.bolum) if s.bolum != bolum
          yan_satiri(s.baslik, nil, s.simge, [s.kimlik, nil, s.bolum])
        end
        return
      end
      arama_sonuclari(kelimeler).first(40).each { |b, a, simge, hedef| yan_satiri(b, a, simge, hedef) }
      yan_satiri("Sonuç yok", nil, "edit-find-symbolic", [nil]) if @yan_hedef.empty?
    end

    def arama_sonuclari(kelimeler)
      uyar = ->(*m) { x = sade(m.compact.join(" ")); kelimeler.all? { |k| x.include?(k) } }
      Sayfalar::LISTE.flat_map do |s|
        sonuc = []
        sonuc << [s.baslik, nil, s.simge, [s.kimlik]] if uyar.call(s.baslik)
        s.gruplar.each do |g|
          if g.satirlar.nil?
            next if s.kimlik == :kisayollar

            g.alt.each { |soz| sonuc << [soz, s.baslik, s.simge, [s.kimlik]] if uyar.call(soz) }
          else
            g.satirlar.each { |x| sonuc << [x.baslik, [s.baslik, g.baslik].compact.join(" › "), s.simge, [s.kimlik, x.kimlik]] if uyar.call(x.baslik, x.alt, g.baslik) }
          end
        end
        if s.kimlik == :kisayollar
          Kisayollar::ADLAR.each { |ad, b| sonuc << [b, "Kısayollar", s.simge, [s.kimlik, "degisken:#{ad}"]] if uyar.call(b, "kısayol") }
        end
        sonuc
      end
    end

    # set_header_func kullanılmıyor: liste bellekten atılırken Ruby'yi çöp toplama sırasında çağırıp programı çökertiyor.
    def bolum_satiri(ad)
      e = Gtk::Label.new(ad)
      e.xalign = 0
      e.margin_top = 8
      e.add_css_class("bolum-adi")
      r = Gtk::ListBoxRow.new
      r.child = e
      r.selectable = r.activatable = false
      r.can_focus = false
      @yan.append(r)
    end

    def yan_satiri(baslik, alt, simge, hedef)
      k = Gtk::Box.new(:horizontal, 12)
      k.margin_top = k.margin_bottom = 4
      k.append(Gtk::Image.new(icon_name: simge))
      y = Gtk::Box.new(:vertical, 0)
      y.valign = :center
      e = Gtk::Label.new(baslik)
      e.xalign = 0
      e.ellipsize = :end
      y.append(e)
      if alt
        a = Gtk::Label.new(alt)
        a.xalign = 0
        a.ellipsize = :end
        %w[caption dim-label].each { |c| a.add_css_class(c) }
        y.append(a)
      end
      k.append(y)
      r = Gtk::ListBoxRow.new
      r.child = k
      @yan_hedef[r] = hedef
      @yan.append(r)
      @yan.select_row(r) if hedef[0] == @simdiki && hedef[1].nil? && alt.nil?
    end

    def icerik
      t = Adwaita::ToolbarView.new
      b = Adwaita::HeaderBar.new
      @geri = Gtk::Button.new(icon_name: "edit-undo-symbolic")
      @geri.tooltip_text = "Son değişikliği geri al (Ctrl + Z)"
      @geri.sensitive = false
      @geri.signal_connect("clicked") { guvenli { geri_al } }
      b.pack_end(@geri)
      t.add_top_bar(b)
      @yigin = Gtk::Stack.new
      @yigin.transition_type = :crossfade
      @yigin.transition_duration = 140
      @yigin.vhomogeneous = false
      t.content = @yigin
      @baslik = Adwaita::NavigationPage.new(t, "Genel bakış")
    end

    def kisayollari_kur
      d = Gtk::EventControllerKey.new
      d.signal_connect("key-pressed") do |_, tus, _, durum|
        next false unless durum.to_i.anybits?(1 << 2)

        case Gdk::Keyval.to_name(tus)
        when "f"
          @cubuk.search_mode = true
          @ara.grab_focus
          true
        when "z"
          next false if @pencere.focus.is_a?(Gtk::Text) # yazı kutusunun kendi geri alması

          guvenli { geri_al }
          true
        when "q", "w"
          @pencere.close
          true
        else false
        end
      end
      @pencere.add_controller(d)
    end

    # Ayar dışarıdan (Caelestia'nın kendi ayarları, metin düzenleyici) değişirse ekrandakiler de yenilenir.
    def dosyalari_izle
      @izleyiciler = [File.dirname(Yol.kabuk), File.dirname(Yol.duzen), File.dirname(Yol.duvar)].select { |k| File.directory?(k) }.map do |k|
        i = Gio::File.open(path: k).monitor_directory(:none)
        i.signal_connect("changed") do |_, dosya, *_|
          ad = File.basename(dosya.path.to_s)
          ertele(:"dis_#{ad}", 250) { distan_degisti(ad) } if %w[shell.json hypr-vars.lua hyprpadros.json scheme.json path.txt].include?(ad)
        end
        i
      end
    end

    def distan_degisti(ad)
      guvenli do
        case ad
        when "shell.json" then @kabuk.yukle
        when "hypr-vars.lua" then @degisken.yukle
        when "hyprpadros.json" then @hypr.yukle
        when "scheme.json" then Tema.kur
        end
        on = { "shell.json" => "kabuk:", "hypr-vars.lua" => "degisken:", "hyprpadros.json" => "hypr:", "scheme.json" => "ozel:renkler", "path.txt" => "ozel:duvar" }[ad]
        @tazele.each { |k, t| t.call if k.start_with?(on) }
        @tazele["ozel:genel"]&.call if %w[scheme.json path.txt].include?(ad)
      end
    end
  end
end
