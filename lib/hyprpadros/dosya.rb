# frozen_string_literal: true
require "fileutils"
require "json"

module HyprPadros
  SURUM = "1.0.0"
  KOK = File.expand_path("../..", __dir__)

  # Kullanıcıya olduğu gibi gösterilebilecek hata.
  class AyarHatasi < StandardError; end

  # Ortamdan okunan yollar. Her çağrıda okunur ki sınamalar ayrı bir ev klasörü kullanabilsin.
  module Yol
    module_function

    def ev = ENV.fetch("HOME")
    def xdg(ad, yedek) = (d = ENV[ad].to_s).empty? ? File.join(ev, yedek) : d
    def ayar(*p) = File.join(xdg("XDG_CONFIG_HOME", ".config"), *p)
    def durum(*p) = File.join(xdg("XDG_STATE_HOME", ".local/state"), *p)
    def veri(*p) = File.join(xdg("XDG_DATA_HOME", ".local/share"), *p)
    def onbellek(*p) = File.join(xdg("XDG_CACHE_HOME", ".cache"), *p)

    def kabuk = ayar("caelestia", "shell.json")
    def degiskenler = ayar("caelestia", "hypr-vars.lua")
    def bizim_lua = ayar("caelestia", "hyprpadros.lua")
    def bizim_json = ayar("caelestia", "hyprpadros.json")
    def hyprland = ayar("hypr", "hyprland.lua")
    def hyprmod = ayar("hypr", "hyprland-gui.lua")
    def duzen = durum("caelestia", "scheme.json")
    def duvar = durum("caelestia", "wallpaper", "path.txt")
  end

  module Dosya
    module_function

    # Yarım dosya bırakmadan yazar; sembolik bağı bozmaz, izinleri korur.
    def yaz(yol, metin)
      hedef = File.exist?(yol) ? File.realpath(yol) : yol
      FileUtils.mkdir_p(File.dirname(hedef))
      izin = File.exist?(hedef) ? File.stat(hedef).mode & 0o777 : 0o644
      gecici = "#{hedef}.hyprpadros-#{Process.pid}"
      File.open(gecici, "w", izin) do |f|
        f.write(metin)
        f.fsync
      end
      File.rename(gecici, hedef)
    ensure
      FileUtils.rm_f(gecici) if gecici
    end

    def oku(yol) = File.exist?(yol) ? File.read(yol, encoding: "UTF-8") : nil

    def json(yol)
      metin = oku(yol)
      return {} if metin.nil? || metin.strip.empty?

      veri = JSON.parse(metin)
      veri.is_a?(Hash) ? veri : raise(JSON::ParserError, "nesne değil")
    rescue JSON::ParserError
      raise AyarHatasi, "#{yol} geçerli JSON değil; üstüne yazmadım. Önce dosyayı düzeltin."
    end
  end
end
