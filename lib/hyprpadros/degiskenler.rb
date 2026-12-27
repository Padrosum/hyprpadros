# frozen_string_literal: true
require_relative "hypr"

module HyprPadros
  # Caelestia'nın Hyprland değişkenleri (uygulamalar, kısayollar): ~/.config/caelestia/hypr-vars.lua
  class Degiskenler
    def initialize = yukle

    def yukle
      v = Lua.degiskenleri_oku(Yol.ayar("hypr"), Yol.degiskenler)
      @varsayilan = v["varsayilan"]
      @kullanici = v["kullanici"]
      @hata = nil
    rescue AyarHatasi => e
      @varsayilan ||= {}
      @kullanici ||= {}
      @hata = e
    end

    attr_reader :hata

    def varsayilan(ad) = @varsayilan[ad]
    def ham(ad) = @kullanici[ad]
    def al(ad) = @kullanici.fetch(ad) { @varsayilan[ad] }
    def adlar = @varsayilan.keys

    def yaz(ad, deger) = duzenle { |t| t.yaz(ad, deger) }

    def hepsini_yaz(degerler)
      duzenle do |t|
        degerler.each { |ad, d| t.yaz(ad, d) }
        t
      end
    end

    def sifirla(ad) = ham(ad).nil? ? nil : duzenle { |t| t.sil(ad) }

    private

    # Yazar, Hyprland'e yeniden yükletir; Hyprland hata bildirirse eski dosyayı geri koyar.
    def duzenle
      raise @hata if @hata

      eski = Dosya.oku(Yol.degiskenler)
      yeni = yield(Lua::Tablo.new(eski.to_s.strip.empty? ? "return {\n}\n" : eski)).to_s
      once = Soket.var? ? Soket.hatalar : ""
      Yedek.oturum_basi
      Dosya.yaz(Yol.degiskenler, yeni)
      yukle
      if @hata
        geri_koy(eski)
        raise AyarHatasi, "Değişiklik dosyayı bozdu, geri aldım."
      end
      return unless Soket.var?

      Soket.yenile
      sonra = Soket.hatalar
      return if sonra.empty? || sonra == once

      geri_koy(eski)
      Soket.yenile
      raise AyarHatasi, "Hyprland kabul etmedi, geri aldım: #{sonra.lines.first.strip}"
    end

    def geri_koy(eski)
      eski ? Dosya.yaz(Yol.degiskenler, eski) : FileUtils.rm_f(Yol.degiskenler)
      yukle
    end
  end
end
