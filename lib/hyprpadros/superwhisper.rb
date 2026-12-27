# frozen_string_literal: true
# SPDX-License-Identifier: GPL-3.0-or-later
require "open3"
require "timeout"
require_relative "hypr"
require_relative "kisayollar"

module HyprPadros
  # Superwhisper'ın tuşları. Değerleri kendi komutu tutar ve denetler; dosyalarına dokunmayız.
  # Superwhisper tuşları ~/.config/hypr/bindings.lua'ya yazar (Omarchy düzeni). Caelestia bu dosyayı
  # yüklemez; `bagla` onu hyprpadros.lua üzerinden yükletir.
  class Superwhisper
    TUSLAR = {
      "hold" => ["Basılı tutarak konuş", "Tuşu bırakınca yazıya döker"],
      "toggle" => ["Başlat / bitir", "Bir kez basınca başlar, yeniden basınca biter"],
      "cancel" => ["Vazgeç", "Süren kaydı atar"],
      "send" => ["Bitir ve gönder", "Konuşma tuşu basılıyken: metni yazar, ardından Enter'a basar"],
      "paste_last" => ["Son metni yeniden yapıştır", nil]
    }.freeze
    FARE = { "" => "Kapalı", "Mouse4" => "Geri düğmesi", "Mouse5" => "İleri düğmesi" }.freeze
    YAN = { "Super_R" => "RightSuper", "Control_R" => "RightControl", "Alt_R" => "RightAlt", "ISO_Level3_Shift" => "RightAlt",
            "Shift_R" => "RightShift", "Super_L" => "LeftSuper", "Control_L" => "LeftControl", "Alt_L" => "LeftAlt",
            "Shift_L" => "LeftShift" }.freeze
    YAN_AD = { "RightSuper" => "Sağ Super", "RightControl" => "Sağ Ctrl", "RightAlt" => "Sağ Alt (AltGr)", "RightShift" => "Sağ Shift",
               "LeftSuper" => "Sol Super", "LeftControl" => "Sol Ctrl", "LeftAlt" => "Sol Alt", "LeftShift" => "Sol Shift" }.freeze
    OZEL = %w[Space Escape Return Tab BackSpace].to_h { |t| [t.downcase, t] }.merge("enter" => "Return", "esc" => "Escape").freeze

    # "SUPER + SHIFT + B" -> "Super+Shift+B"; Superwhisper'ın tanımadığı tuşta nil.
    def self.duzelt(metin)
      *mod, tus = metin.to_s.split("+").map(&:strip)
      return if tus.to_s.empty?
      return YAN_AD.keys.find { |y| y.casecmp?(tus) } if mod.empty? && YAN_AD.keys.any? { |y| y.casecmp?(tus) }

      tus = OZEL[tus.downcase] || tus.upcase
      return unless OZEL.value?(tus) || tus.match?(/\A([A-Z0-9]|F([1-9]|1\d|2[0-4]))\z/)

      mod = mod.map { |m| { "CONTROL" => "CTRL" }.fetch(m.upcase, m.upcase) }
      return unless mod.all? { |m| Kisayollar::DEGISTIRICILER.key?(m) }
      return if tus.match?(/\A[A-Z0-9]\z/) && (mod - ["SHIFT"]).empty?

      ((Kisayollar::SIRA & mod).map(&:capitalize) + [tus]).join("+")
    end

    def self.goster(tus) = YAN_AD[tus] || tus.to_s.split("+").then { |p| Kisayollar.duzelt(p.join("+")) || tus.to_s }

    def initialize(hypr)
      @hypr = hypr
      yukle
    end

    attr_reader :hata

    # Masaüstünden açılan programın PATH'inde ~/.local/bin olmayabilir.
    def komut
      yollar = ENV["PATH"].to_s.split(":") + [File.join(Yol.ev, ".local/bin")]
      yollar.map { |d| File.join(d, "superwhisper") }.find { |y| File.file?(y) && File.executable?(y) }
    end

    def var? = !komut.nil?

    def yukle
      @hata = nil
      @tuslar = var? ? calistir("show") : {}
    rescue AyarHatasi => e
      @tuslar = {}
      @hata = e
    end

    def al(id) = @tuslar[id].to_s
    alias ham al

    def yaz(id, deger)
      bagla unless bagli?
      @tuslar = calistir("set", id, deger.to_s.empty? ? "none" : deger)
    end

    # Bu [maske, tuş] Superwhisper'da hangi işe bağlı?
    def tutan(anahtar) = TUSLAR.keys.find { |id| !al(id).empty? && Kisayollar.anahtar(al(id)) == anahtar }

    def dosya = Yol.ayar("hypr", "bindings.lua")

    def bagli?
      return false unless File.exist?(dosya)

      @hypr.durum["superwhisper"] == true ||
        Dosya.oku(Yol.hyprland).to_s.lines.any? { |s| !s.strip.start_with?("--") && s.match?(/["'\/]bindings(\.lua)?["']/) }
    end

    # Superwhisper'ın seçili tuşlarını Hyprland'de çalışır hâle getirir.
    def bagla
      Dosya.yaz(dosya, "-- Superwhisper tuşlarını buraya yazar; HyprPadros yükler.\n") unless File.exist?(dosya)
      @tuslar = calistir("apply")
      @hypr.durum["superwhisper"] = true
      @hypr.kaydet!
      Soket.yenile
      return if (h = Soket.hatalar).empty?

      @hypr.durum.delete("superwhisper")
      @hypr.kaydet!
      Soket.yenile
      raise AyarHatasi, "Superwhisper bağlanamadı, geri aldım: #{h.lines.first.strip}"
    end

    private

    HATALAR = { /already assigned/ => "Bu tuş başka bir kısayolda kullanılıyor.", /used to paste/ => "Bu tuş yapıştırmak için kullanılıyor.",
                /must use a different/ => "Bu tuş Superwhisper'ın başka bir işinde kullanılıyor.",
                /needs a keyboard chord/ => "Bu iş için tek başına Ctrl, Alt, Shift ya da Super olmaz." }.freeze

    def calistir(*k)
      cikti, hata, son = Timeout.timeout(10) { Open3.capture3(komut, "shortcuts", *k) }
      unless son.success?
        m = [hata, cikti].join("\n")[/Error: "?(.*?)"?$/, 1] || "yanıt alınamadı"
        raise AyarHatasi, HATALAR.find { |d, _| m.match?(d) }&.last || "Superwhisper kabul etmedi: #{m}"
      end
      JSON.parse(cikti).fetch("shortcuts")
    rescue Timeout::Error, JSON::ParserError, KeyError, SystemCallError
      raise AyarHatasi, "Superwhisper yanıt vermedi."
    end
  end
end
