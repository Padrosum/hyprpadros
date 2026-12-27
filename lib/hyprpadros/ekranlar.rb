# frozen_string_literal: true
require_relative "hypr"

module HyprPadros
  # Bağlı bir ekranın o anki hâli ve ondan üretilen Hyprland kuralı.
  class Ekran
    YONLER = ["Normal", "90°", "180°", "270°", "Aynalı", "Aynalı 90°", "Aynalı 180°", "Aynalı 270°"].freeze
    Kip = Struct.new(:deger, :etiket)

    def self.hepsi(hypr) = Soket.json("monitors all").map { |j| new(j, hypr) }

    attr_reader :ad, :j

    def initialize(j, hypr)
      @j = j
      @ad = j["name"]
      @hypr = hypr
    end

    def baslik
      s = [j["make"], j["model"]].reject { |x| x.to_s.empty? }.join(" ")
      s.empty? ? ad : s
    end

    def acik? = !j["disabled"]
    def dahili? = ad.match?(/\A(eDP|LVDS|DSI)/)
    def en = j["width"]
    def boy = j["height"]
    def hz = j["refreshRate"].to_f

    # Ekranda kapladığı alan (ölçek ve yön uygulanmış).
    def alan
      e, b = [en / j["scale"].to_f, boy / j["scale"].to_f].map(&:round)
      j["transform"].to_i.odd? ? [b, e] : [e, b]
    end

    # Özel modeline Hyprland'den okunamaz; kaydettiğimiz kuraldan ya da HyprMod'un dosyasından alınır.
    def ozel_kip
      k = @hypr.durum.dig("ekranlar", ad, "mode") || self.class.hyprmod_kipi(ad)
      k if k.to_s.start_with?("modeline")
    end

    def self.hyprmod_kipi(ad)
      Dosya.oku(Yol.hyprmod).to_s.scan(/hl\.monitor\(\{(.*?)\}\)/m).flatten
           .find { |b| b[/output\s*=\s*"([^"]*)"/, 1] == ad }&.slice(/mode\s*=\s*"([^"]*)"/, 1)
    end

    def kipler
      l = j["availableModes"].to_a.map { |m| m.delete_suffix("Hz") }.uniq
      l = l.sort_by { |m| m.split(/[x@]/).map(&:to_f).then { |g, y, h| [-g * y, -h] } }
      # Yapılandırmayla açılmış, listede olmayan kip de görünsün.
      if acik? && !ozel_kip && l.none? { |m| m.start_with?("#{en}x#{boy}@") && (m[/@(.*)/, 1].to_f - hz).abs < 1 }
        l.unshift(format("%dx%d@%.2f", en, boy, hz))
      end
      l = l.map { |m| Kip.new(m, etiket(m)) }
      ozel = ozel_kip
      if ozel
        saat, *x = ozel.split[1..].first(9).map(&:to_f)
        tazeleme = saat * 1_000_000 / (x[3] * x[7])
        l.unshift(Kip.new(ozel, format("%d × %d  ·  %.2f Hz (özel kip)", x[0], x[4], tazeleme).tr(".", ",")))
      end
      l
    end

    def etiket(m)
      g, y, h = m.split(/[x@]/)
      "#{g} × #{y}  ·  #{format("%.2f", h.to_f).tr(".", ",")} Hz"
    end

    def simdiki_kip
      k = @hypr.durum.dig("ekranlar", ad, "mode") || ozel_kip
      return k if k
      # Kapalı ekranın boyutu 0 gelir; en yüksek kipiyle açılsın.
      return kipler.first&.deger || "preferred" unless acik?

      kipler.min_by { |x| x.deger.split(/[x@]/).map(&:to_f).then { |g, y, h| (g - en).abs + (y - boy).abs + (h - hz).abs } }&.deger || "preferred"
    end

    # Yalnız Hyprland'in yuvarlamadan kabul edeceği ölçekler (1/120 adımı, tam sayı piksel).
    def self.olcekler(en, boy)
      return [1.0] unless en.to_i.positive? && boy.to_i.positive?

      (60..360).select { |k| (en * 120 % k).zero? && (boy * 120 % k).zero? }.map { |k| k / 120.0 }
    end

    # Yazılmayan alan Hyprland'de eski değerinde kalıyor; bu yüzden kural her zaman eksiksiz.
    def kural(degisen = {})
      eski = @hypr.durum.dig("ekranlar", ad) || {}
      { "disabled" => !acik?, "mode" => simdiki_kip, "position" => acik? ? "#{j["x"]}x#{j["y"]}" : "auto",
        "scale" => acik? ? j["scale"].to_f : 1.0, "transform" => j["transform"].to_i,
        "vrr" => j["vrr"] ? 1 : 0, "cm" => (j["colorManagementPreset"] || "srgb") }.merge(eski).merge(degisen)
    end
  end
end
