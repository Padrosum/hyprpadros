#!/usr/bin/env ruby
# frozen_string_literal: true
# Caelestia kabuğunun kaynak kodundan ayar şemasını çıkarır:
#   ruby araclar/kabuk_semasi.rb <kabuk kaynak klasörü> > sema/kabuk.json
# Çıktı: { "bar.persistent": { "tur": "bool", "varsayilan": true }, ... }
require "json"

kok = ARGV.fetch(0)
metin = Dir[File.join(kok, "plugin/src/Caelestia/Config/*.hpp")].sort.map { |f| File.read(f) }.join("\n")
metin = metin.gsub(%r{^\s*//.*$}, "")
SURUM = File.basename(File.realpath(kok))[/v?([\d.]+)\z/, 1]

enumlar = metin.scan(/^ENUM\((\w+),(.*?)^?\)/m).to_h { |ad, d| [ad, d.scan(/\w+/)] }

# Parantez dengesine bakarak makro argümanlarını ayırır.
def argumanlar(s, i)
  derinlik = 0
  parca = +""
  liste = []
  tirnak = false
  while i < s.size
    c = s[i]
    if tirnak
      parca << c
      tirnak = false if c == '"' && s[i - 1] != "\\"
    elsif c == '"'
      tirnak = true
      parca << c
    elsif "({[".include?(c)
      derinlik += 1
      parca << c unless derinlik == 1
    elsif ")}]".include?(c)
      derinlik -= 1
      return liste << parca.strip if derinlik.zero?
      parca << c
    elsif c == "," && derinlik == 1
      liste << parca.strip
      parca = +""
    else
      parca << c
    end
    i += 1
  end
end

def deger(tur, ham)
  case ham
  when "true" then true
  when "false" then false
  when /\A-?\d+\z/ then tur == "qreal" ? ham.to_f : ham.to_i
  when /\A-?\d*\.\d+\z/ then ham.to_f
  when /\Au"(.*)"_s\z/m then $1
  when "{}" then { "QStringList" => [], "QString" => "" }[tur]
  when /::(\w+)\z/ then $1
  when /\A\{/ then tur == "QStringList" ? ham.scan(/u"([^"]*)"_s/).flatten : nil
  end
end

siniflar = {}
metin.scan(/^class (\w+)[^;{]*\{/) do
  ad = $1
  bas = $~.end(0)
  govde = metin[bas...(metin.index(/^\};/, bas) || metin.size)]
  siniflar[ad] = govde.enum_for(:scan, /^\s*CONFIG_(GLOBAL_)?(ENUM_PROPERTY|PROPERTY|SUBOBJECT|LIST)\(/).map do
    e = $~
    [e[2], argumanlar(govde, e.end(0) - 1)]
  end
end

cikti = {}
gez = lambda do |sinif, on|
  siniflar.fetch(sinif, []).each do |cins, a|
    yol = (on + [a[1]]).join(".")
    case cins
    when "SUBOBJECT" then gez.(a[0], on + [a[1]])
    when "LIST"
      girdiler = a[2..].join(",").scan(/LIST_ENTRY\((\w+),\s*(true|false)\)/).map { |i, e| { "id" => i, "enabled" => e == "true" } }
      cikti[yol] = { "tur" => a[0], "varsayilan" => girdiler }
    when "ENUM_PROPERTY" then cikti[yol] = { "tur" => "enum", "degerler" => enumlar.fetch(a[0]), "varsayilan" => deger("enum", a[2]) }
    else cikti[yol] = { "tur" => a[0], "varsayilan" => deger(a[0], a[2]) }
    end
  end
end
gez.("ConfigRoot", [])
puts JSON.pretty_generate("surum" => SURUM, "ayarlar" => cikti)
