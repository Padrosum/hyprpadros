#!/usr/bin/env ruby
# frozen_string_literal: true
# Arayüzü gerçekten kullanır, sonucu dosyada ve Hyprland'de denetler. Yalnız deneme oturumunda:
#   HYPRPADROS_DENEME=1 ruby test/arayuz.rb
abort "Yalnız deneme oturumunda çalışır (HYPRPADROS_DENEME=1)." unless ENV["HYPRPADROS_DENEME"]
require "adwaita"
require_relative "../lib/hyprpadros/pencere"
include HyprPadros

$hata = 0
def esit(beklenen, gelen, ne)
  tamam = beklenen == gelen
  $hata += 1 unless tamam
  puts "#{tamam ? "✓" : "✗"} #{ne}#{"  beklenen #{beklenen.inspect}, gelen #{gelen.inspect}" unless tamam}"
end
def kabuk_json = JSON.parse(File.read(Yol.kabuk))
def secenek(y) = Hypr.new.oku_canli(y)
def bul(w, tur, &k)
  return w if w.is_a?(tur) && (k.nil? || k.call(w))

  c = w.first_child
  while c
    b = bul(c, tur, &k)
    return b if b

    c = c.next_sibling
  end
  nil
end

u = Adwaita::Application.new("uk.padrosum.HyprPadros.Sinama", :default_flags)
u.signal_connect("activate") do |x|
  w = Pencere.new(x)
  w.goster
  p = w.pencere
  satir = ->(k) { w.instance_variable_get(:@satir).fetch(k) }
  diyalog = -> { p.visible_dialog }
  ekran = Soket.json("monitors").first["name"]
  ekran_hali = -> { Soket.json("monitors").find { |m| m["name"] == ekran } }
  adimlar = [
    [900, -> { w.git(:cubuk) }],
    [400, -> { satir["kabuk:bar.persistent"].active = false }],
    [300, lambda {
      esit false, kabuk_json.dig("bar", "persistent"), "anahtar shell.json'a yazıldı"
      esit ["kitty"], kabuk_json.dig("general", "apps", "terminal"), "var olan ayar korundu"
      w.geri_al
      esit nil, kabuk_json["bar"], "geri alma anahtarı kaldırdı"
      esit true, satir["kabuk:bar.persistent"].active?, "satır da geri döndü"
      bul(satir["kabuk:bar.statusIcons"], Gtk::Switch) { |s| s.mapped? }.active = false
      esit false, kabuk_json.dig("bar", "statusIcons", 0, "enabled"), "sıralı listede kapatma"
      w.geri_al
      w.git(:pencereler)
    }],
    [400, lambda {
      k = bul(satir["hypr:general:gaps_in"], Gtk::Scale)
      [12, 15, 21].each { |v| k.value = v }
    }],
    [500, -> { esit 21, secenek("general:gaps_in"), "kaydırıcı Hyprland'de anında geçerli" }],
    [1200, lambda {
      esit true, File.read(Yol.bizim_lua).include?("gaps_in = 21"), "kaydırıcı dosyaya yazıldı"
      esit 21, secenek("general:gaps_in"), "HyprMod'un değerini ezdi"
      esit "", Soket.hatalar, "Hyprland hatasız"
      w.geri_al
    }],
    [1200, lambda {
      esit 9, secenek("general:gaps_in"), "geri alma eski değere döndürdü"
      k = bul(satir["degisken:windowOpacity"], Gtk::Scale)
      k.value = 80
    }],
    [900, lambda {
      esit 0.8, Degiskenler.new.al("windowOpacity"), "pencere opaklığı hypr-vars.lua'da"
      esit true, File.read(Yol.degiskenler).include?('terminal     = "kitty"'), "elle yazılan satır korundu"
      w.geri_al
      w.git(:girdi)
    }],
    [500, lambda {
      s = satir["hypr:input:accel_profile"]
      s.selected = 1
      esit "flat", secenek("input:accel_profile"), "ivme seçimi"
      s.selected = 0
      esit "", secenek("input:accel_profile"), "ivme varsayılana döndü"
      f = bul(p, Adwaita::ComboRow) { |r| r.title == "Türkçe klavye" }
      f.selected = 1
      esit %w[tr f], [secenek("input:kb_layout"), secenek("input:kb_variant")], "F klavye"
      f.selected = 0
      esit ["tr", ""], [secenek("input:kb_layout"), secenek("input:kb_variant")], "Q klavyeye dönüş"
      w.git(:kisayollar)
    }],
    [900, -> { w.kisayol_duzenle("kbBrowser", "Tarayıcı", 0) }],
    [900, -> { spawn("wtype", "-M", "logo", "-k", "t", "-m", "logo") }],
    [700, lambda {
      g = bul(diyalog.call, Adwaita::EntryRow)
      esit "SUPER + T", g.text, "tuş yakalandı, Hyprland kısayolu çalıştırmadı"
      u2 = bul(diyalog.call, Gtk::Label) { |l| l.has_css_class?("uyari") }
      esit true, u2.text.include?("Terminal"), "çakışma uyarısı"
      spawn("wtype", "-M", "logo", "-M", "shift", "-k", "b", "-m", "shift", "-m", "logo")
    }],
    [700, lambda {
      esit "SUPER + SHIFT + B", bul(diyalog.call, Adwaita::EntryRow).text, "Shift'li tuş"
      bul(diyalog.call, Gtk::Button) { |b| b.label == "Kaydet" }.activate
    }],
    [900, lambda {
      esit "SUPER + SHIFT + B", Degiskenler.new.al("kbBrowser"), "kısayol kaydedildi"
      esit true, Soket.json("binds").any? { |b| b["modmask"] == 65 && b["key"].casecmp?("b") }, "Hyprland yeni kısayolu tanıyor"
      w.geri_al
      esit nil, Degiskenler.new.ham("kbBrowser"), "kısayol geri alındı"
      w.kisayol_duzenle("kbNextWs", "Sonraki alan", 1)
    }],
    [700, -> { spawn("wtype", "-M", "logo", "-k", "e", "-m", "logo") }],
    [600, -> { bul(diyalog.call, Gtk::Button) { |b| b.label == "Kaydet" }.activate }],
    [1200, lambda {
      v = Degiskenler.new
      esit ["SUPER + mouse_down", "SUPER + E", "SUPER + Page_Down"], v.al("kbNextWs"), "ikinci tuş değişti, ötekiler durdu"
      esit "", v.al("kbFileExplorer"), "tuş eski sahibinden alındı"
      esit 1, Soket.json("binds").count { |b| b["modmask"] == 64 && b["key"].casecmp?("e") }, "tuş tek işe bağlı"
      2.times { w.geri_al }
      esit [nil, nil], [Degiskenler.new.ham("kbNextWs"), Degiskenler.new.ham("kbFileExplorer")], "ikisi de geri alındı"
      w.kisayol_duzenle("kbWindowCyclePrev", "Önceki pencere", 0)
    }],
    [700, -> { spawn("wtype", "-M", "ctrl", "-M", "shift", "-k", "ISO_Left_Tab", "-m", "shift", "-m", "ctrl") }],
    [600, lambda {
      esit "CTRL + SHIFT + Tab", bul(diyalog.call, Adwaita::EntryRow).text, "Shift + Tab yakalandı"
      bul(diyalog.call, Gtk::Button) { |b| b.label == "Kaldır" }.activate
    }],
    [900, lambda {
      esit "", Degiskenler.new.al("kbWindowCyclePrev"), "kısayol kaldırıldı"
      esit "", Soket.hatalar, "boş kısayolda Hyprland hatasız"
      w.geri_al
      w.kisayol_duzenle("kbLauncher", "Başlatıcı", 0)
      bul(diyalog.call, Adwaita::EntryRow).text = "SUPER + ş"
    }],
    [500, -> { bul(diyalog.call, Gtk::Button) { |b| b.label == "Kaydet" }.activate }],
    [900, lambda {
      esit true, Soket.json("binds").any? { |b| b["modmask"] == 64 && b["key"] == "scedilla" }, "Türkçe harfli kısayol bağlandı"
      w.kisayol_duzenle("kbLauncher", "Başlatıcı", 0)
    }],
    [700, -> { spawn("wtype", "-k", "Super_L") }],
    [600, lambda {
      esit "SUPER + SUPER_L", bul(diyalog.call, Adwaita::EntryRow).text, "tek başına Super başlatıcıya atanabiliyor"
      bul(diyalog.call, Gtk::Button) { |b| b.label == "Vazgeç" }.activate
      w.geri_al
      h = w.instance_variable_get(:@hypr)
      h.liste_yaz("kisayollar", [{ "tus" => "SUPER + F9", "komut" => "touch #{Yol.onbellek("f9")}" }])
      esit true, Soket.json("binds").any? { |b| b["key"].casecmp?("F9") }, "kişisel kısayol bağlandı"
    }],
    # Tuş yakalama penceresi kapanana kadar Hyprland kısayolları susturulmuş durumda.
    [700, lambda {
      spawn("wtype", "-M", "logo", "-k", "F9", "-m", "logo")
      w.git(:kilit)
    }],
    [700, lambda {
      esit true, File.exist?(Yol.onbellek("f9")), "kişisel kısayol komutu çalıştırdı"
      FileUtils.rm_f(Yol.onbellek("f9"))
      w.instance_variable_get(:@hypr).liste_yaz("kisayollar", [])
      r = bul(p, Adwaita::ComboRow) { |c| c.title == "Uykuya geç" }
      r.selected = 0
      l = kabuk_json.dig("general", "idle", "timeouts")
      esit [3, false, 180], [l.size, l[2]["enabled"], l[0]["timeout"]], "uyku kapandı, ötekiler korundu"
      w.geri_al
      File.write(Yol.kabuk, JSON.generate(kabuk_json.merge("lock" => { "hideNotifs" => true })))
    }],
    [700, lambda {
      esit true, satir["kabuk:lock.hideNotifs"].active?, "dışarıdan değişiklik ekrana yansıdı"
      satir["kabuk:lock.hideNotifs"].active = false
      w.sifirla(Sayfalar::Satir.new(depo: :kabuk, yol: "lock.hideNotifs"))
      esit nil, kabuk_json["lock"], "sıfırlama"
      w.instance_variable_get(:@ara).text = "golge genis"
    }],
    [500, lambda {
      h = w.instance_variable_get(:@yan_hedef).values
      esit [:efektler, "hypr:decoration:shadow:range"], h.first, "Türkçe harfsiz arama"
      w.instance_variable_get(:@ara).text = ""
      e = Ekran.hepsi(w.instance_variable_get(:@hypr)).find { |a| a.ad == ekran }
      @once = ekran_hali.call["scale"]
      w.send(:ekran_dene, e, "scale" => 1.25)
    }],
    [900, -> { esit 1.25, ekran_hali.call["scale"], "ölçek denemesi uygulandı" }],
    [4500, lambda {
      esit @once, ekran_hali.call["scale"], "onay gelmeyince ekran eski hâline döndü"
      esit({}, Hypr.new.durum["ekranlar"], "onaysız ekran ayarı dosyaya yazılmadı")
      e = Ekran.hepsi(w.instance_variable_get(:@hypr)).find { |a| a.ad == ekran }
      w.send(:ekran_dene, e, "scale" => 1.25)
    }],
    [700, -> { bul(diyalog.call, Gtk::Button) { |b| b.label == "Kalsın" }.activate }],
    [900, lambda {
      esit 1.25, Hypr.new.durum.dig("ekranlar", ekran, "scale"), "onaylanan ekran ayarı kaydedildi"
      Soket.yenile
    }],
    [900, lambda {
      esit 1.25, ekran_hali.call["scale"], "yeniden yükleme sonrası da geçerli"
      h = w.instance_variable_get(:@hypr)
      h.ekran_uygula(ekran, h.durum["ekranlar"].delete(ekran).merge("scale" => @once))
      h.kaydet!
      p.close
    }]
  ]
  ilerle = lambda do
    ms, is = adimlar.shift
    next unless ms

    GLib::Timeout.add(ms) do
      begin
        is.call
      rescue Exception => e # rubocop:disable Lint/RescueException
        $hata += 1
        puts "✗ #{e.class}: #{e.message}\n  #{e.backtrace.first(3).join("\n  ")}"
      end
      ilerle.call
      false
    end
  end
  ilerle.call
end
u.run([])
puts $hata.zero? ? "Arayüz sınaması geçti." : "#{$hata} HATA"
exit $hata.zero?
