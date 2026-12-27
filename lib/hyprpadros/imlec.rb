# frozen_string_literal: true
# SPDX-License-Identifier: GPL-3.0-or-later
require "open3"
require "tmpdir"
require_relative "degiskenler"

module HyprPadros
  # Fare imleci: kurulu temalar, önizleme görüntüleri, uygulama ve paketten kurma.
  class Imlec
    BOYUTLAR = [16, 20, 24, 28, 32, 40, 48, 64, 72, 96].freeze
    # Aynı imlecin temadan temaya değişen adları.
    ORNEKLER = [%w[left_ptr default arrow], %w[pointer hand2 hand1], %w[text xterm ibeam], %w[wait watch progress], %w[move fleur all-scroll]].freeze
    # Caelestia bu adı tırnaksız olarak kabuk komutuna yazar; başka karakter kabul edilmez.
    AD = /\A[\w+][\w.+-]*\z/
    Tema = Struct.new(:ad, :baslik, :klasor)
    Goruntu = Struct.new(:en, :boy, :pikseller)

    def self.klasorler = [File.join(Yol.ev, ".icons"), Yol.veri("icons"), "/usr/share/icons"]

    def self.temalar
      klasorler.flat_map { |k| Dir[File.join(k, "*", "cursors")].sort }.filter_map do |y|
        k = File.dirname(y)
        ad = File.basename(k)
        next if ad == "default" || !ad.match?(AD) || ornek_dosyasi(k, ORNEKLER[0]).nil?

        Tema.new(ad, baslik(k) || ad, k)
      end.uniq(&:ad).sort_by { |t| t.baslik.downcase }
    end

    def self.baslik(klasor)
      f = File.join(klasor, "index.theme")
      File.read(f, encoding: "UTF-8").scrub[/^Name\s*=\s*(\S.*?)\s*$/, 1] if File.file?(f)
    end

    def self.ornek_dosyasi(klasor, adlar) = adlar.map { |a| File.join(klasor, "cursors", a) }.find { |y| File.file?(y) }

    # Xcursor dosyasındaki, istenen boyuta en uygun ilk kare; okunamazsa nil.
    def self.goruntu(yol, boyut)
      File.open(yol, "rb") do |f|
        imza, bas, _, adet = f.read(16)&.unpack("a4V3")
        return unless imza == "Xcur" && adet && adet < 10_000

        f.seek(bas)
        l = Array.new(adet) { f.read(12)&.unpack("V3") }.compact.select { |t, _, _| t == 0xfffd0002 }
        _, _, yer = l.select { |x| x[1] >= boyut }.min_by { |x| x[1] } || l.max_by { |x| x[1] }
        return unless yer

        f.seek(yer)
        bas, _, _, _, en, boy = f.read(36)&.unpack("V6")
        return unless en&.between?(1, 1024) && boy&.between?(1, 1024)

        f.seek(yer + bas)
        p = f.read(en * boy * 4)
        Goruntu.new(en, boy, p) if p&.bytesize == en * boy * 4
      end
    rescue SystemCallError
      nil
    end

    # Paketteki imleç temalarını ~/.icons altına kurar; kurulanların adını döndürür.
    def self.kur(paket)
      raise AyarHatasi, "Paketi açmak için bsdtar gerekli (libarchive)." unless ENV["PATH"].to_s.split(":").any? { |d| File.executable?(File.join(d, "bsdtar")) }

      hedef = klasorler.first
      FileUtils.mkdir_p(hedef)
      Dir.mktmpdir(".hyprpadros-", hedef) do |gecici|
        # bsdtar ".." içeren ve sembolik bağdan geçen yolları kendisi reddeder.
        _, _, son = Open3.capture3("bsdtar", "-x", "--no-same-owner", "-f", File.expand_path(paket), "-C", gecici)
        raise AyarHatasi, "Paket açılamadı; .tar.gz, .tar.xz ya da .zip olmalı." unless son.success?

        kok = File.realpath(gecici)
        bulunan = Dir[File.join(kok, "{,*/,*/*/,*/*/*/}cursors")].map { |y| File.dirname(y) }
                     .select { |k| k != kok && (o = ornek_dosyasi(k, ORNEKLER[0])) && goruntu(o, 24) }
        raise AyarHatasi, "Bu pakette imleç teması yok. Kaynak kod yerine hazır paketi indirin." if bulunan.empty?

        kurulu = bulunan.map { |k| yerlestir(k, hedef) }.compact
        raise AyarHatasi, "Bu imleç zaten kurulu." if kurulu.empty?

        kurulu
      end
    end

    def self.yerlestir(klasor, hedef)
      ad = File.basename(klasor).gsub(/[^\w.+-]+/, "-").sub(/\A[.-]+/, "")
      raise AyarHatasi, "Temanın adı kullanılamıyor." unless ad.match?(AD)
      return if File.exist?(File.join(hedef, ad))

      Dir.glob("**/*", File::FNM_DOTMATCH, base: klasor).each do |g|
        y = File.join(klasor, g)
        next unless File.symlink?(y)

        ic = File.exist?(y) && File.realpath(y).start_with?("#{klasor}/")
        File.unlink(y) unless ic
      end
      File.rename(klasor, File.join(hedef, ad))
      ad
    end
    private_class_method :yerlestir

    def initialize(hypr, degisken)
      @hypr = hypr
      @degisken = degisken
    end

    def yukle = nil
    def ham(_ = nil) = @hypr.durum["imlec"]

    # Elle seçilmediyse masaüstünün bildirdiği, kurulu olan ilk tema.
    def al(_ = nil)
      return ham if ham

      kurulu = self.class.temalar.map(&:ad)
      { "tema" => [masaustu["cursor-theme"], ENV["XCURSOR_THEME"], "Adwaita"].find { |a| kurulu.include?(a) } || kurulu.first.to_s,
        "boyut" => masaustu["cursor-size"].to_i.then { |b| b.positive? ? b : 24 } }
    end

    # Caelestia'nın açılışta kuracağı tema kurulu değilse adı.
    def eksik
      ad = @degisken.al("cursorTheme").to_s
      ad unless ad.empty? || self.class.temalar.any? { |t| t.ad == ad }
    end

    def yaz(_, deger)
      t, b = deger.values_at("tema", "boyut")
      raise AyarHatasi, "#{t} kurulu değil." unless self.class.temalar.any? { |x| x.ad == t }

      @onceki ||= [masaustu["cursor-theme"], masaustu["cursor-size"], al] unless ham
      # Caelestia açılışta imleci bu iki değişkenden kuruyor.
      @degisken.hepsini_yaz("cursorTheme" => t, "cursorSize" => b)
      @hypr.durum["imlec"] = { "tema" => t, "boyut" => b }
      @hypr.kaydet!
      uygula(t, b)
    end

    # Geri al: seçim kaldırılır, imleç önceki hâline döner.
    def sifirla(_ = nil)
      return unless ham

      @hypr.durum.delete("imlec")
      @hypr.kaydet!
      %w[cursorTheme cursorSize].each { |a| @degisken.sifirla(a) }
      return unless @onceki

      tema, boyut, gorunen = @onceki
      uygula(gorunen["tema"], gorunen["boyut"])
      masaustu["cursor-theme"] = tema
      masaustu["cursor-size"] = boyut
      @onceki = nil
    end

    private

    def masaustu = @masaustu ||= Gio::Settings.new("org.gnome.desktop.interface")

    def uygula(tema, boyut)
      yanit = Soket.gonder("/setcursor #{tema} #{boyut}").strip
      raise AyarHatasi, "İmleç yüklenemedi: #{yanit}" unless yanit == "ok"

      masaustu["cursor-theme"] = tema
      masaustu["cursor-size"] = boyut
    end
  end
end
