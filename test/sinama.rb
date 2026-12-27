#!/usr/bin/env ruby
# frozen_string_literal: true
# Ekransız sınamalar: ruby test/sinama.rb
require "tmpdir"
require "etc"
%w[kabuk degiskenler ekranlar kisayollar superwhisper imlec sayfalar denetim].each { |d| require_relative "../lib/hyprpadros/#{d}" }
include HyprPadros

$say = 0
def esit(beklenen, gelen, ne)
  $say += 1
  return if beklenen == gelen

  abort "HATA: #{ne}\n  beklenen: #{beklenen.inspect}\n  gelen:    #{gelen.inspect}"
end

def hata_verir(ne)
  yield
  abort "HATA: #{ne}: hata bekleniyordu"
rescue AyarHatasi
  $say += 1
end

Dir.mktmpdir do |ev|
  ENV.update("HOME" => ev, "XDG_CONFIG_HOME" => nil, "XDG_STATE_HOME" => nil, "XDG_DATA_HOME" => nil,
             "XDG_CACHE_HOME" => nil, "HYPRLAND_INSTANCE_SIGNATURE" => nil)

  # İmleç: Xcursor okuma ve paketten kurma
  kare = ->(b, renk) { [36, 0xfffd0002, b, 1, b, b, 0, 0, 0].pack("V9") + renk * (b * b) }
  xcur = lambda do |*b|
    yer = 16 + (12 * b.size)
    toc = b.map { |x| [0xfffd0002, x, yer].pack("V3").tap { yer += 36 + (x * x * 4) } }.join
    "Xcur".b + [16, 0x10000, b.size].pack("V3") + toc + b.map { |x| kare.call(x, [x, 0, 0, 255].pack("C4")) }.join
  end
  File.binwrite(d = File.join(ev, "x"), xcur.call(24, 32, 48))
  esit [32, 48, 48, 24], [30, 48, 99, 8].map { |b| Imlec.goruntu(d, b).en }, "uygun imleç boyutu"
  esit 32, Imlec.goruntu(d, 32).pikseller.getbyte(0), "doğru kare okundu"
  File.binwrite(d, xcur.call(24)[0, 100])
  esit nil, Imlec.goruntu(d, 24), "yarım dosya"
  File.write(d, "resim değil")
  esit nil, Imlec.goruntu(d, 24), "bozuk dosya"
  FileUtils.mkdir_p(c = File.join(ev, "paket", "Güzel İmleç", "cursors"))
  File.binwrite(File.join(c, "left_ptr"), xcur.call(24))
  File.symlink("left_ptr", File.join(c, "default"))
  File.symlink("/etc/passwd", File.join(c, "text"))
  File.write(File.join(c, "../index.theme"), "[Icon Theme]\nName=Güzel\n")
  system("tar", "-czf", "#{ev}/p.tar.gz", "-C", "#{ev}/paket", ".") or abort "tar"
  adlar = Imlec.kur("#{ev}/p.tar.gz")
  esit 1, adlar.size, "paketten bir tema kuruldu"
  esit true, adlar[0].match?(Imlec::AD), "tema adı güvenli"
  esit "Güzel", Imlec.temalar.find { |t| t.ad == adlar[0] }&.baslik, "kurulan tema listede"
  k = File.join(ev, ".icons", adlar[0], "cursors")
  esit [true, false], [File.symlink?("#{k}/default"), File.symlink?("#{k}/text")], "dışarı çıkan bağ atıldı, içerideki kaldı"
  esit [adlar[0]], Dir.children("#{ev}/.icons"), "geçici klasör kalmadı"
  hata_verir("ikinci kurulum") { Imlec.kur("#{ev}/p.tar.gz") }
  File.write("#{ev}/bos.zip", "x")
  hata_verir("bozuk paket") { Imlec.kur("#{ev}/bos.zip") }

  # Lua üretimi
  esit 'hl({ "a\\"b\\\\" })', "hl(#{Lua.kaynak(['a"b\\'])})", "Lua metin kaçışı"
  esit({ "decoration" => { "blur" => { "size" => 8 }, "rounding" => 4 } }, Lua.ic_ice("decoration:blur:size" => 8, "decoration:rounding" => 4), "iç içe tablo")
  esit "{\n    [\"tap-to-click\"] = true,\n}", Lua.kaynak("tap-to-click" => true), "tireli anahtar"

  # hypr-vars.lua düzenleyicisi
  asil = "-- benim notum\nreturn {\n    terminal     = \"kitty\", -- güzel, hızlı }\n    kbX = { \"SUPER + A\", \"ALT + B\" },\n    editor = \"kate\"\n}\n"
  t = Lua::Tablo.new(asil)
  esit %w[terminal kbX editor], t.girdiler.map(&:ad), "girdiler"
  esit asil.sub('"kitty"', '"foot"'), Lua::Tablo.new(asil).yaz("terminal", "foot").to_s, "yerinde değiştirme yorumu korur"
  esit asil.sub('{ "SUPER + A", "ALT + B" }', '"SUPER + C"'), Lua::Tablo.new(asil).yaz("kbX", "SUPER + C").to_s, "listeyi değiştirme"
  yeni = Lua::Tablo.new(asil).yaz("volumeStep", 5).to_s
  esit asil.sub("\"kate\"\n}", "\"kate\",\n    volumeStep = 5,\n}"), yeni, "sona ekleme"
  esit asil, Lua::Tablo.new(yeni).sil("volumeStep").to_s.sub("\"kate\",", "\"kate\""), "silme"
  esit "return {\n    a = 1,\n}\n", Lua::Tablo.new("return {}\n").yaz("a", 1).to_s, "boş tabloya ekleme"
  yorumlu = "return {\n    a = 1 -- son\n}\n"
  esit "return {\n    a = 1, -- son\n    b = 2,\n}\n", Lua::Tablo.new(yorumlu).yaz("b", 2).to_s, "yorumlu son satırdan sonra ekleme"
  hata_verir("kod içeren dosya") { Lua::Tablo.new("local x = 1\nreturn { a = x }\n") }
  hata_verir("kapanmayan tablo") { Lua::Tablo.new("return { a = 1") }

  # shell.json
  k = Kabuk.new
  esit true, k.al("bar.persistent"), "varsayılan"
  k.yaz("bar.persistent", false)
  k.yaz("bar.clock.showDate", true)
  esit({ "bar" => { "persistent" => false, "clock" => { "showDate" => true } } }, JSON.parse(File.read(Yol.kabuk)), "iç içe yazma")
  k.sifirla("bar.clock.showDate")
  esit({ "bar" => { "persistent" => false } }, JSON.parse(File.read(Yol.kabuk)), "boş nesne toplanır")
  File.write(Yol.kabuk, '{"benim": {"ozel": 1}}')
  k.yaz("osd.enabled", false)
  esit 1, JSON.parse(File.read(Yol.kabuk)).dig("benim", "ozel"), "bilinmeyen anahtar korunur"
  File.write(Yol.kabuk, "{bozuk")
  hata_verir("bozuk JSON'a yazma") { k.yaz("osd.enabled", true) }
  esit "{bozuk", File.read(Yol.kabuk), "bozuk dosya ezilmez"

  # yedek
  File.write(Yol.kabuk, '{"a":1}')
  Yedek.al
  File.write(Yol.kabuk, '{"a":2}')
  Yedek.geri_yukle(Yedek.liste.first)
  esit '{"a":1}', File.read(Yol.kabuk), "geri yükleme"
  esit "geri yükleme öncesi", Yedek.liste.first.tur, "geri yüklemeden önce yedek"
  File.write(Yol.kabuk, "{}")

  # değişkenler ve kısayollar
  FileUtils.mkdir_p(Yol.ayar("hypr"))
  File.write(Yol.ayar("hypr", "variables.lua"), "return { kbTerminal = \"SUPER + T\", kbLock = { \"SUPER + L\", \"ALT + Z\" }, kbGoToWs = \"SUPER\", windowOpacity = 0.95 }")
  d = Degiskenler.new
  esit nil, d.hata, "değişkenler okunur"
  d.yaz("kbTerminal", "SUPER + Return")
  esit "SUPER + Return", Degiskenler.new.al("kbTerminal"), "değişken yazılır"
  d.sifirla("kbTerminal")
  esit "SUPER + T", d.al("kbTerminal"), "değişken sıfırlanır"
  h = Hypr.new
  esit "SUPER + SHIFT + A", Kisayollar.duzelt("shift+super + a"), "kısayol biçimi"
  esit "SUPER + scedilla", Kisayollar.duzelt("super + Ş"), "Türkçe harf"
  esit "SUPER + Ş", Kisayollar.goster("SUPER + scedilla"), "Türkçe harf gösterimi"
  esit "SUPER + Tab", Kisayollar.goster("SUPER + Tab"), "öteki adlar değişmez"
  { "super + shift + b" => "Super+Shift+B", "F9" => "F9", "rightcontrol" => "RightControl", "CTRL+space" => "Ctrl+Space", "esc" => "Escape",
    "SUPER + 1" => "Super+1", "B" => nil, "SHIFT + B" => nil, "SUPER + ş" => nil, "SUPER + code:87" => nil, "F25" => nil, "" => nil, "SUPER + " => nil }.each do |g, b|
    esit b, Superwhisper.duzelt(g), "Superwhisper biçimi #{g.inspect}"
  end
  esit "Sağ Super", Superwhisper.goster("RightSuper"), "Superwhisper tek tuş gösterimi"
  esit "SUPER + SHIFT + B", Superwhisper.goster("Super+Shift+B"), "Superwhisper gösterimi"
  esit nil, Kisayollar.duzelt("SUPER + "), "eksik kısayol"
  esit nil, Kisayollar.duzelt("HYPER + A"), "bilinmeyen değiştirici"
  esit "Ekranı kilitle", Kisayollar.cakisma("ALT + z", d, h)&.last, "çakışma"
  esit nil, Kisayollar.cakisma("ALT + z", d, h, haric: "kbLock"), "kendisiyle çakışmaz"
  esit "Alana git", Kisayollar.cakisma("SUPER + 3", d, h)&.last, "rakam çakışması"

  # üretilen Lua dosyası
  File.write(Yol.hyprland, "-- asıl\n")
  h.durum["secenekler"]["general:gaps_in"] = 4
  h.durum["ekranlar"]["DP-1"] = { "mode" => "1920x1080@60", "scale" => 1.0 }
  h.durum["kisayollar"] << { "tus" => "SUPER + F9", "komut" => "echo \"merhaba\"" }
  h.durum["baslangic"] << { "komut" => "firefox" }
  h.kaydet!
  h.bagla
  esit 1, File.read(Yol.hyprland).scan("require(\"hyprpadros\")").size, "tek kez bağlanır"
  esit true, system("luac", "-p", Yol.bizim_lua, Yol.hyprland), "Lua sözdizimi"
  esit 4, Hypr.new.ham("general:gaps_in"), "durum geri okunur"

  # ekran
  esit true, Ekran.olcekler(2560, 1440).include?(1.25), "1440p'de 1,25"
  esit false, Ekran.olcekler(1366, 768).include?(1.25), "tam sayı vermeyen ölçek elenir"
  FileUtils.mkdir_p(File.dirname(Yol.hyprmod))
  File.write(Yol.hyprmod, "hl.monitor({\n output = \"DP-1\",\n mode = \"modeline 497.25 2560 2608 2640 2720 1440 1443 1448 1525 +hsync -vsync\",\n})\nhl.monitor({ output = \"X\", disabled = true })")
  h.durum["ekranlar"].clear
  e = Ekran.new({ "name" => "DP-1", "width" => 2560, "height" => 1440, "refreshRate" => 119.8, "x" => 1920, "y" => 0, "scale" => 1.0,
                  "transform" => 0, "vrr" => false, "disabled" => false, "availableModes" => ["2560x1440@60.01Hz", "1920x1080@120.00Hz"] }, h)
  esit "2560 × 1440  ·  119,88 Hz (özel kip)", e.kipler.first.etiket, "özel kip tanınır"
  esit true, e.kural("scale" => 1.25)["mode"].start_with?("modeline 497.25"), "ölçek değişince özel kip korunur"
  esit "1920x0", e.kural["position"], "konum korunur"
  kapali = Ekran.new({ "name" => "eDP-1", "width" => 0, "height" => 0, "refreshRate" => 60.0, "x" => -1, "y" => -1, "scale" => 1.0, "transform" => 0,
                       "vrr" => false, "disabled" => true, "availableModes" => ["640x480@60.01Hz", "1920x1200@60.01Hz"] }, h)
  esit "1920x1200@60.01", kapali.kural("disabled" => false)["mode"], "kapalı ekran en yüksek kipiyle açılır"
end

# Sayfalardaki her ayar gerçek şemada var mı, seçenekleri ve aralıkları geçerli mi?
kabuk_s = JSON.parse(File.read(File.join(KOK, "sema/kabuk.json")))["ayarlar"]
hypr_s = JSON.parse(File.read(File.join(KOK, "sema/hypr.json")))["ayarlar"]
satirlar = Sayfalar::LISTE.flat_map(&:gruplar).filter_map(&:satirlar).flatten
esit satirlar.size, satirlar.map(&:kimlik).uniq.size, "yinelenen ayar yok"
beklenen = { anahtar: %w[bool], sayi: %w[int float qreal cssgap], secim: %w[enum choice string QString], metin: %w[string QString],
             font: %w[QString], sirali: %w[EntryList], uygulama: %w[QStringList] }
satirlar.each do |s|
  next if s.depo == :degisken

  yollar = s.o[:yollar] || [s.yol]
  yollar.each do |y|
    next if s.depo == :kabuk && Kabuk::EK.key?(y)

    t = (s.depo == :kabuk ? kabuk_s : hypr_s)[y] or abort "HATA: şemada yok: #{y}"
    esit true, beklenen.fetch(s.tur).include?(t["tur"]), "#{y} türü #{t["tur"]}, satır #{s.tur}"
    esit [], s.o[:secenekler].keys - t["degerler"], "#{y} seçenekleri" if t["degerler"]
    esit t["secenekler"].size, s.o[:secenekler].size, "#{y} seçenek sayısı" if t["tur"] == "choice"
    next unless s.tur == :sayi

    c = (s.o[:carpan] || 1).to_f
    esit true, s.o[:aralik].begin / c >= t["en_az"] - 1e-9, "#{y} alt sınır" if t["en_az"]
    esit true, s.o[:aralik].end / c <= t["en_cok"] + 1e-9, "#{y} üst sınır" if t["en_cok"]
  end
end
if File.exist?(gercek = "#{Dir.home(Etc.getlogin)}/.config/hypr/variables.lua")
  adlar = File.read(gercek).scan(/^\s+(\w+)\s*=/).flatten
  esit [], satirlar.select { |s| s.depo == :degisken }.map(&:yol) - adlar, "Hyprland değişkenleri"
  esit [], (Kisayollar::ADLAR.keys + Kisayollar::RAKAMLI.keys) - adlar, "kısayol adları"
  esit [], adlar.grep(/^kb/) - Kisayollar::ADLAR.keys - Kisayollar::RAKAMLI.keys, "eksik kısayol yok"
end
puts "#{$say} denetim geçti, #{satirlar.size} ayar tanımlı."
