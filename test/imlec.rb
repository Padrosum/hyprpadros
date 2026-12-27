#!/usr/bin/env ruby
# frozen_string_literal: true
# Fare imleci sayfasının arayüz sınaması. İmleci gerçekten değiştirir: yalnız deneme oturumunda,
# HYPRPADROS_DENEME=1 ile koşulur. İsteğe bağlı klasöre imleçli ekran görüntüsü bırakır (`grim`).
abort "Yalnız deneme oturumunda çalıştırın (HYPRPADROS_DENEME=1)." unless ENV["HYPRPADROS_DENEME"] == "1"
require "adwaita"
require "digest"
require_relative "../lib/hyprpadros/pencere"
include HyprPadros
$stdout.sync = true
$hata = 0
def esit(b, g, ne)
  return puts("✓ #{ne}") if b == g

  $hata += 1
  puts "✗ #{ne}  beklenen #{b.inspect}, gelen #{g.inspect}"
end

def hepsi(w, tur)
  l = w.is_a?(tur) ? [w] : []
  c = w.first_child
  while c
    l += hepsi(c, tur)
    c = c.next_sibling
  end
  l
end

u = Adwaita::Application.new("uk.padrosum.HyprPadros.Sinama3", :default_flags)
u.signal_connect("activate") do |x|
  w = Pencere.new(x, :imlec)
  w.goster
  ayar = Gio::Settings.new("org.gnome.desktop.interface")
  depo = w.instance_variable_get(:@depolar)[:imlec]
  kart = ->(ad) { hepsi(w.pencere, Gtk::Button).find { |b| b.has_css_class?("imlec-karti") && File.basename(b.tooltip_text) == ad } }
  secili = -> { hepsi(w.pencere, Gtk::Button).select { |b| b.has_css_class?("imlec-karti") && b.has_css_class?("secili") }.map { |b| File.basename(b.tooltip_text) } }
  resim = lambda do |ad|
    y = File.join(ARGV[0] || Dir.tmpdir, "imlec-#{ad}.png")
    # Yalnız imlecin çevresi: kartların görünümü sonucu etkilemesin.
    im = Soket.json("cursorpos")
    system("grim", "-c", "-g", "#{im["x"].to_i - 40},#{im["y"].to_i - 40} 120x120", y) or raise "grim çalışmadı"
    Digest::SHA256.file(y).hexdigest
  end
  ilk = depo.al["tema"]
  t1, t2 = (Imlec.temalar.map(&:ad) - [ilk]).then { |l| [l.first, l.last] }
  r = {}
  adimlar = [
    [1200, lambda {
      esit Imlec.temalar.size, hepsi(w.pencere, Gtk::Button).count { |b| b.has_css_class?("imlec-karti") }, "her temanın kartı var"
      m = Soket.json("monitors").find { |e| e["focused"] }
      Soket.calistir("hl.dispatch(hl.dsp.cursor.move({ x = #{m["x"] + 90}, y = #{m["y"] + m["height"] - 120} }))")
      kart.call(t1).activate
    }],
    [1200, lambda {
      esit [t1], secili.call, "seçilen kart işaretli"
      v = Degiskenler.new
      esit [t1, t1, t1], [v.al("cursorTheme"), ayar["cursor-theme"], Hypr.new.durum.dig("imlec", "tema")], "üç yere de yazıldı"
      esit true, File.read(Yol.bizim_lua).include?(%(hl.env("XCURSOR_THEME", "#{t1}"))), "yeni uygulamalar için ortam değişkeni"
      hepsi(w.pencere, Adwaita::ComboRow).find { |c| c.title == "Boyut" }.selected = Imlec::BOYUTLAR.index(64)
    }],
    [1200, lambda {
      esit [t1, 64], depo.al.values_at("tema", "boyut"), "boyut değişti, tema korundu"
      esit 64, ayar["cursor-size"], "boyut masaüstüne bildirildi"
      r[1] = resim.call("1")
      Soket.yenile
    }],
    [900, lambda {
      esit "", Soket.hatalar, "Hyprland hatasız"
      esit r[1], resim.call("1b"), "yeniden yüklemeden sonra imleç aynı"
      kart.call(t2).activate
    }],
    [1200, lambda {
      r[2] = resim.call("2")
      esit [t2, 64], depo.al.values_at("tema", "boyut"), "tema değişti, boyut korundu"
      esit false, r[1] == r[2], "ekrandaki imleç değişti"
      w.geri_al
      esit [t1, 64], depo.al.values_at("tema", "boyut"), "geri al önceki imlece döndü"
      w.geri_al while w.instance_variable_get(:@gecmis).any?
      esit [nil, nil, ilk], [Hypr.new.durum["imlec"], Degiskenler.new.ham("cursorTheme"), depo.al["tema"]], "hepsi geri alınınca iz kalmadı"
      esit [ilk], secili.call, "kart da geri döndü"
      x.quit
    }]
  ]
  ilerle = lambda do
    ms, is = adimlar.shift
    next unless ms

    GLib::Timeout.add(ms) do
      begin
        is.call
      rescue StandardError => e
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
puts $hata.zero? ? "İmleç sınaması geçti." : "#{$hata} HATA"
exit $hata.zero?
