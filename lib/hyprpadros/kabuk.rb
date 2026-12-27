# frozen_string_literal: true
require_relative "dosya"
require_relative "yedek"

module HyprPadros
  # Caelestia kabuğunun shell.json dosyası. Kabuk dosyayı izler, değişiklik anında görünür.
  # Bilmediğimiz anahtarlara dokunulmaz; dosya her yazmada yeniden okunur.
  class Kabuk
    # Kaynak kodda makroyla ya da iç içe listeyle tanımlanan varsayılanlar.
    EK = {
      "general.idle.timeouts" => [
        { "timeout" => 180, "idleAction" => "lock", "inhibitWhenAudio" => false, "inhibitWhenCharging" => false, "respectInhibitors" => true },
        { "timeout" => 300, "idleAction" => "dpms off", "returnAction" => "dpms on" },
        { "timeout" => 600, "idleAction" => ["suspendThenHibernate"] }
      ],
      "paths.wallpaperDir" => "~/Pictures/Wallpapers",
      "appearance.font.headline.family" => "GoogleSansFlex", "appearance.font.title.family" => "GoogleSansFlex",
      "appearance.font.body.family" => "GoogleSansFlex", "appearance.font.label.family" => "GoogleSansFlex",
      "appearance.font.mono.family" => "CaskaydiaCove NF"
    }.freeze

    def initialize
      j = JSON.parse(File.read(File.join(KOK, "sema/kabuk.json")))
      @sema = j["ayarlar"]
      @surum = j["surum"]
      yukle
    end

    attr_reader :sema, :surum

    def yukle = @veri = Dosya.json(Yol.kabuk)
    def bilinir?(yol) = @sema.key?(yol) || EK.key?(yol)
    def varsayilan(yol) = EK.fetch(yol) { @sema.fetch(yol)["varsayilan"] }

    def ham(yol)
      yol.split(".").reduce(@veri) { |h, p| h.is_a?(Hash) ? h[p] : (return nil) }
    end

    def al(yol) = ham(yol).then { |v| v.nil? ? varsayilan(yol) : v }

    def yaz(yol, deger)
      Yedek.oturum_basi
      yukle
      *ust, son = yol.split(".")
      hedef = ust.reduce(@veri) do |h, p|
        h[p] = {} unless h[p].is_a?(Hash)
        h[p]
      end
      hedef[son] = deger
      kaydet
    end

    # Anahtarı siler, böylece kabuğun kendi varsayılanı geçerli olur; boş kalan üst nesneleri toplar.
    def sifirla(yol)
      Yedek.oturum_basi
      yukle
      buda(@veri, yol.split("."))
      kaydet
    end

    private

    def buda(h, parcalar)
      ilk, *kalan = parcalar
      return h.delete(ilk) if kalan.empty?
      return unless h[ilk].is_a?(Hash)

      buda(h[ilk], kalan)
      h.delete(ilk) if h[ilk].empty?
    end

    def kaydet = Dosya.yaz(Yol.kabuk, "#{JSON.pretty_generate(@veri, indent: "    ")}\n")
  end
end
