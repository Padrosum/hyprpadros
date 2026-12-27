# frozen_string_literal: true
require_relative "dosya"

module HyprPadros
  # Ayar dosyalarının tarihli kopyaları. Oturumun ilk değişikliğinden önce kendiliğinden alınır.
  module Yedek
    EN_COK_OTOMATIK = 30
    Kayit = Struct.new(:klasor, :zaman, :tur, :dosyalar)

    module_function

    def klasor = Yol.veri("hyprpadros", "yedekler")

    def dosyalar
      { "shell.json" => Yol.kabuk, "hypr-vars.lua" => Yol.degiskenler, "hyprpadros.json" => Yol.bizim_json,
        "hyprpadros.lua" => Yol.bizim_lua, "hyprland.lua" => Yol.hyprland, "hyprland-gui.lua" => Yol.hyprmod,
        "hypr-user.lua" => Yol.ayar("caelestia", "hypr-user.lua") }
    end

    def al(tur = "elle")
      zaman = Time.now
      ad = zaman.strftime("%Y-%m-%d_%H-%M-%S-%L")
      ad = ad.succ while File.exist?(File.join(klasor, ad))
      hedef = File.join(klasor, ad)
      FileUtils.mkdir_p(hedef)
      File.chmod(0o700, klasor)
      var = dosyalar.select { |_, y| File.file?(y) }
      var.each { |a, y| FileUtils.cp(y, File.join(hedef, a)) }
      Dosya.yaz(File.join(hedef, "liste.json"), JSON.pretty_generate("zaman" => zaman.to_i, "tur" => tur, "dosyalar" => var.keys))
      eskileri_at
      ad
    end

    def oturum_basi
      return if @alindi

      al("otomatik")
      @alindi = true
    end

    def sifirla_oturum = @alindi = false

    def liste
      Dir[File.join(klasor, "*", "liste.json")].filter_map do |y|
        j = JSON.parse(File.read(y))
        Kayit.new(File.dirname(y), Time.at(j["zaman"]), j["tur"], j["dosyalar"])
      rescue JSON::ParserError
        nil
      end.sort_by(&:klasor).reverse
    end

    # Önce bugünkü hâli yedekler, sonra seçilen yedeği yerine koyar.
    def geri_yukle(kayit)
      al("geri yükleme öncesi")
      dosyalar.each do |ad, yol|
        if kayit.dosyalar.include?(ad)
          Dosya.yaz(yol, File.read(File.join(kayit.klasor, ad), encoding: "UTF-8"))
        elsif ad.start_with?("hyprpadros.")
          FileUtils.rm_f(yol)
        end
      end
    end

    def sil(kayit)
      raise ArgumentError unless File.dirname(kayit.klasor) == klasor

      FileUtils.rm_r(kayit.klasor)
    end

    def eskileri_at = liste.select { |k| k.tur == "otomatik" }.drop(EN_COK_OTOMATIK).each { |k| sil(k) }
  end
end
