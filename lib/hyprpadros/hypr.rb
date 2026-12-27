# frozen_string_literal: true
require "socket"
require_relative "dosya"
require_relative "lua"
require_relative "yedek"

module HyprPadros
  # Çalışan Hyprland ile soket üzerinden konuşur (hyprctl'in kullandığı yol).
  module Soket
    module_function

    def yol
      im = ENV["HYPRLAND_INSTANCE_SIGNATURE"]
      im && File.join(ENV.fetch("XDG_RUNTIME_DIR", "/run/user/#{Process.uid}"), "hypr", im, ".socket.sock")
    end

    def var? = !yol.nil? && File.socket?(yol)

    def gonder(komut)
      raise AyarHatasi, "Çalışan bir Hyprland oturumu bulunamadı." unless var?

      UNIXSocket.open(yol) do |s|
        s.write(komut)
        s.close_write
        s.read.force_encoding("UTF-8")
      end
    rescue SystemCallError => e
      raise AyarHatasi, "Hyprland yanıt vermedi: #{e.message}"
    end

    def json(komut) = JSON.parse(gonder("j/#{komut}"))

    def calistir(lua)
      yanit = gonder("/eval #{lua}").strip
      raise AyarHatasi, "Hyprland değeri kabul etmedi: #{yanit.sub(/\Aerror:.*?:\d+:\s*/m, "")}" unless yanit == "ok"
    end

    def yenile
      yanit = gonder("/reload").strip
      raise AyarHatasi, "Hyprland yeniden yüklenemedi: #{yanit}" unless yanit == "ok"
    end

    def hatalar = gonder("/configerrors").strip.then { |h| h == "no errors" ? "" : h }
  end

  # Hyprland seçenekleri, ekranlar, kişisel kısayollar ve başlangıç komutları.
  # Durum hyprpadros.json'da durur; hyprpadros.lua ondan üretilir ve en son yüklenir.
  class Hypr
    BAGLAMA = 'if package.searchpath("hyprpadros", package.path) then require("hyprpadros") end'

    def initialize
      @sema = JSON.parse(File.read(File.join(KOK, "sema/hypr.json")))["ayarlar"]
      yukle
    end

    attr_reader :sema, :durum

    def yukle
      return if @kirli

      @durum = { "secenekler" => {}, "ekranlar" => {}, "kisayollar" => [], "baslangic" => [] }.merge(Dosya.json(Yol.bizim_json))
    end

    def ham(yol) = @durum["secenekler"][yol]

    def al(yol)
      d = ham(yol)
      return d unless d.nil?

      oku_canli(yol).then { |v| v.nil? ? sema.dig(yol, "varsayilan") : v }
    end

    def oku_canli(yol)
      return unless Soket.var?

      j = Soket.json("getoption #{yol}")
      return j["css"].split.first.to_i if j.key?("css")

      return j["str"] == "[[EMPTY]]" ? "" : j["str"] if j.key?("str")

      %w[bool int float].each { |t| return j[t] if j.key?(t) }
      nil
    rescue JSON::ParserError
      nil
    end

    # Hemen uygular; dosyaya `kaydet` yazar. Böylece kaydırıcı sürüklenirken disk dövülmez.
    def yaz(yol, deger)
      Soket.calistir("hl.config(#{Lua.kaynak(Lua.ic_ice(yol => deger))})")
      Yedek.oturum_basi
      @durum["secenekler"][yol] = deger
      @kirli = true
    end

    def sifirla(yol)
      return if ham(yol).nil?

      @durum["secenekler"].delete(yol)
      kaydet!
      Soket.yenile
    end

    def ekran_uygula(ad, kural) = Soket.calistir("hl.monitor(#{Lua.kaynak({ "output" => ad }.merge(kural))})")

    def ekran_kaydet(ad, kural)
      @durum["ekranlar"][ad] = kural
      kaydet!
    end

    def liste_yaz(ad, liste)
      eski = @durum[ad]
      @durum[ad] = liste
      kaydet!
      Soket.yenile
      return if (h = Soket.hatalar).empty?

      @durum[ad] = eski
      kaydet!
      Soket.yenile
      raise AyarHatasi, "Hyprland kabul etmedi, geri aldım: #{h.lines.first.strip}"
    end

    # Bekleyen değişikliği atıp dosyadakini okur (yedekten dönünce).
    def unut_ve_yukle
      @kirli = false
      yukle
    end

    def kirli? = !!@kirli
    def kaydet = kirli? && kaydet!

    def kaydet!
      Yedek.oturum_basi
      bagla
      Dosya.yaz(Yol.bizim_json, "#{JSON.pretty_generate(@durum)}\n")
      Dosya.yaz(Yol.bizim_lua, lua)
      @kirli = false
    end

    def bagli? = Dosya.oku(Yol.hyprland).to_s.lines.any? { |s| !s.strip.start_with?("--") && s.include?('require("hyprpadros")') }

    def bagla
      return if bagli?

      eski = Dosya.oku(Yol.hyprland)
      raise AyarHatasi, "#{Yol.hyprland} yok; Caelestia ayarları kurulu görünmüyor." unless eski

      Yedek.oturum_basi
      Dosya.yaz(Yol.hyprland, "#{eski.rstrip}\n\n-- HyprPadros ayarları (en son yüklenir, öncekileri ezer)\n#{BAGLAMA}\n")
    end

    def lua
      b = ["-- Bu dosyayı HyprPadros yazar; elle yaptığınız değişiklikler kaybolur.",
           "-- Kendi eklemeleriniz için: ~/.config/caelestia/hypr-user.lua", ""]
      sec = @durum["secenekler"]
      b << "hl.config(#{Lua.kaynak(Lua.ic_ice(sec))})" unless sec.empty?
      if (im = @durum["imlec"])
        b << "hl.env(\"XCURSOR_THEME\", #{Lua.metin(im["tema"])})" << "hl.env(\"XCURSOR_SIZE\", #{Lua.metin(im["boyut"].to_s)})"
      end
      @durum["ekranlar"].each { |ad, k| b << "hl.monitor(#{Lua.kaynak({ "output" => ad }.merge(k))})" }
      @durum["kisayollar"].each do |k|
        b << "hl.unbind(#{Lua.metin(k["tus"])})"
        b << "hl.bind(#{Lua.metin(k["tus"])}, hl.dsp.exec_cmd(#{Lua.metin(k["komut"])}))"
      end
      unless @durum["baslangic"].empty?
        b << 'hl.on("hyprland.start", function()'
        @durum["baslangic"].each { |x| b << "    hl.exec_cmd(#{Lua.metin(x["komut"])})" }
        b << "end)"
      end
      if @durum["superwhisper"]
        b << "-- Superwhisper tuşlarını bu dosyaya yazar"
        b << "local sw = #{Lua.metin(Yol.ayar("hypr", "bindings.lua"))}"
        b << 'local f = io.open(sw); if f then f:close(); dofile(sw) end'
      end
      "#{b.join("\n")}\n"
    end
  end
end
