#!/usr/bin/env ruby
# frozen_string_literal: true
# Superwhisper tuşlarının arayüz sınaması. Gerçek tuşları değiştirir: yalnız ayrı bir deneme oturumunda,
# HYPRPADROS_DENEME=1 ile ve ayrı bir ev klasöründe çalışan superwhisper ile koşulur. `wtype` gerekir.
abort "Yalnız deneme oturumunda çalıştırın (HYPRPADROS_DENEME=1)." unless ENV["HYPRPADROS_DENEME"] == "1"
require "adwaita"
require_relative "../lib/hyprpadros/pencere"
include HyprPadros

$stdout.sync = true
$hata = 0
def esit(b, g, ne)
  return puts("✓ #{ne}") if b == g

  $hata += 1
  puts "✗ #{ne}  beklenen #{b.inspect}, gelen #{g.inspect}"
end

def bul(w, tur, &kosul)
  return w if w.is_a?(tur) && (kosul.nil? || kosul.call(w))

  c = w.first_child
  while c
    r = bul(c, tur, &kosul) and return r
    c = c.next_sibling
  end
end

def bagli(maske, tus) = Soket.json("binds").any? { |b| b["modmask"] == maske && b["key"].casecmp?(tus) }

u = Adwaita::Application.new("uk.padrosum.HyprPadros.Sinama2", :default_flags)
u.signal_connect("activate") do |x|
  w = Pencere.new(x, :kisayollar)
  w.goster
  sw = w.instance_variable_get(:@sw)
  dlg = -> { w.pencere.visible_dialog }
  dugme = ->(ad) { bul(dlg.call, Gtk::Button) { |b| b.label == ad } }
  yazi = -> { bul(dlg.call, Adwaita::EntryRow).text }
  ac = ->(id) { w.superwhisper_duzenle(id, id) }
  adimlar = [
    [900, lambda {
      esit false, sw.bagli?, "başta bağlı değil"
      esit false, bagli(0, "Escape"), "başta tuş çalışmıyor"
      bul(w.pencere, Gtk::Button) { |b| b.label == "Bağla" }.activate
    }],
    [900, lambda {
      esit true, sw.bagli?, "Bağla düğmesi bağladı"
      esit nil, bul(w.pencere, Gtk::Button) { |b| b.label == "Bağla" }, "uyarı satırı kayboldu"
      esit "", Soket.hatalar, "Hyprland hatasız"
      ac.call("hold")
    }],
    [700, -> { spawn("wtype", "-k", "F9") }],
    [500, lambda {
      esit "F9", yazi.call, "tek başına F9 yakalandı"
      dugme.call("Kaydet").activate
    }],
    [900, lambda {
      esit ["F9", true], [sw.al("hold"), bagli(0, "F9")], "F9 kaydedildi ve Hyprland'e bağlandı"
      ac.call("hold")
    }],
    [700, -> { spawn("wtype", "-k", "Control_R") }],
    [500, lambda {
      esit "RightControl", yazi.call, "tek başına sağ Ctrl yakalandı"
      dugme.call("Vazgeç").activate
    }],
    [700, -> { ac.call("toggle") }],
    [700, -> { spawn("wtype", "-M", "logo", "-k", "e", "-m", "logo") }],
    [500, lambda {
      esit "Super+E", yazi.call, "Super + E yakalandı"
      esit true, !!bul(dlg.call, Gtk::Label) { |l| l.text.include?("Dosya yöneticisi") }, "çakışma uyarısı"
      dugme.call("Kaydet").activate
    }],
    [900, lambda {
      esit ["Super+E", ""], [sw.al("toggle"), Degiskenler.new.al("kbFileExplorer")], "tuş eski sahibinden alınıp Superwhisper'a verildi"
      esit 1, Soket.json("binds").count { |b| b["modmask"] == 64 && b["key"].casecmp?("e") }, "tuş tek işe bağlı"
      2.times { w.geri_al }
      esit ["", "SUPER + E"], [sw.al("toggle"), Degiskenler.new.al("kbFileExplorer")], "ikisi de geri alındı"
      ac.call("toggle")
      bul(dlg.call, Adwaita::EntryRow).text = "SUPER + left"
      esit false, dugme.call("Kaydet").sensitive?, "desteklenmeyen tuş kaydedilemiyor"
      bul(dlg.call, Adwaita::EntryRow).text = "SUPER + 3"
      esit false, dugme.call("Kaydet").sensitive?, "sabit kısayolun tuşu kaydedilemiyor"
      dugme.call("Vazgeç").activate
    }],
    [700, lambda {
      ac.call("paste_last")
      bul(dlg.call, Adwaita::EntryRow).text = "SUPER + T"
      # Superwhisper'ın reddettiği durum: eski sahip tuşunu geri almalı.
      def sw.yaz(id, d) = id == "paste_last" && !d.empty? ? raise(AyarHatasi, "deneme reddi") : super
      dugme.call("Kaydet").activate
    }],
    [900, lambda {
      esit ["", "SUPER + T"], [sw.al("paste_last"), Degiskenler.new.al("kbTerminal")], "ret olunca tuş eski sahibinde kaldı"
      w.kisayol_duzenle("kbBrowser", "Tarayıcı", 0)
      bul(dlg.call, Adwaita::EntryRow).text = "F9"
      esit true, !!bul(dlg.call, Gtk::Label) { |l| l.text.include?("Superwhisper: Basılı") }, "öteki yönde de uyarıyor"
      dugme.call("Vazgeç").activate
    }],
    [700, lambda {
      w.superwhisper_yaz("mouse", "Mouse5")
      esit true, bagli(0, "mouse:276"), "fare düğmesi bağlandı"
      w.superwhisper_yaz("mouse", "")
      w.superwhisper_yaz("cancel", "Escape")
      ac.call("cancel")
    }],
    [700, -> { spawn("wtype", "-k", "Escape") }],
    [500, lambda {
      esit "Escape", dlg.call && yazi.call, "Escape pencereyi kapatmadan yakalandı"
      dugme.call("Kaldır").activate
    }],
    [900, lambda {
      esit "", sw.al("cancel"), "tuş kaldırıldı"
      Soket.yenile
      esit ["", true], [Soket.hatalar, bagli(0, "F9")], "yeniden yüklemeden sonra da bağlı"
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
puts $hata.zero? ? "Superwhisper sınaması geçti." : "#{$hata} HATA"
exit $hata.zero?
