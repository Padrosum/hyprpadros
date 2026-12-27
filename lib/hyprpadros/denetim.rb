# frozen_string_literal: true
require_relative "hypr"

module HyprPadros
  # Kurulumun sağlığı: [durum, başlık, açıklama] satırları. durum: :iyi, :uyari, :kotu
  module Denetim
    module_function

    def komut?(ad) = ENV["PATH"].to_s.split(":").any? { |d| File.executable?(File.join(d, ad)) }

    def hepsi(hypr, kabuk, degisken)
      l = []
      if Soket.var?
        h = Soket.hatalar
        l << (h.empty? ? [:iyi, "Hyprland ayarları hatasız", nil] : [:kotu, "Hyprland ayar hatası bildiriyor", h.lines.first(3).join.strip])
      else
        l << [:kotu, "Hyprland oturumu bulunamadı", "Pencere ve ekran ayarları uygulanamaz."]
      end
      l << if hypr.bagli? then [:iyi, "HyprPadros ayarları Hyprland'e bağlı", nil]
           elsif File.exist?(Yol.bizim_lua) then [:kotu, "HyprPadros ayarları yüklenmiyor", "hyprland.lua içindeki satır kaybolmuş (Caelestia güncellemesi silmiş olabilir). İlk değişiklikte yeniden eklenir."]
           else [:iyi, "Hyprland dosyanıza henüz dokunulmadı", "İlk pencere ya da ekran ayarında bir satır eklenir."]
           end
      l << (degisken.hata ? [:kotu, "hypr-vars.lua okunamadı", degisken.hata.message] : [:iyi, "Kısayol ve uygulama değişkenleri okunuyor", nil])
      l << (komut?("caelestia") ? [:iyi, "Caelestia komutu kurulu", nil] : [:kotu, "caelestia komutu yok", "Duvar kâğıdı ve renk düzeni değiştirilemez."])
      if (s = kabuk_surumu) && s != kabuk.surum
        l << [:uyari, "Kabuk sürümü #{s}, ayar listesi #{kabuk.surum} için hazırlandı", "Yeni ayarlar görünmeyebilir."]
      end
      l << [:uyari, "HyprMod ayarı da var", "Aynı ayar iki yerdeyse HyprPadros'unki geçerlidir."] if File.exist?(Yol.hyprmod)
      l
    end

    def kabuk_surumu
      @kabuk_surumu ||= IO.popen(%w[pacman -Q caelestia-shell], err: File::NULL, &:read)[/ (?:\d+:)?([\d.]+)-/, 1]
    rescue Errno::ENOENT
      nil
    end
  end
end
