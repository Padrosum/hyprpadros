#!/usr/bin/env ruby
# frozen_string_literal: true
# Çalışan Hyprland'de her seçeneği yazıp geri okur. Günlük oturumda değil, ayrı bir deneme oturumunda çalıştırın:
#   HYPRPADROS_DENEME=1 ruby test/canli.rb
abort "Bu sınama ayarları değiştirir; yalnız deneme oturumunda HYPRPADROS_DENEME=1 ile çalışır." unless ENV["HYPRPADROS_DENEME"]
%w[kabuk degiskenler ekranlar sayfalar].each { |d| require_relative "../lib/hyprpadros/#{d}" }
include HyprPadros

h = Hypr.new
hata = 0
satirlar = Sayfalar::LISTE.flat_map(&:gruplar).filter_map(&:satirlar).flatten.select { |s| s.depo == :hypr }
satirlar.each do |s|
  degerler = case s.tur
             when :anahtar then [true, false]
             when :secim then s.o[:secenekler].keys - [""]
             when :metin then ["^(kitty)$", ""]
             when :sayi
               c = (s.o[:carpan] || 1).to_f
               tam = %w[int cssgap].include?(h.sema[s.yol]["tur"])
               [s.o[:aralik].begin, s.o[:aralik].end].map { |x| tam ? (x / c).round : (x / c).to_f }
             end
  degerler.each do |d|
    h.yaz(s.yol, d)
    o = h.oku_canli(s.yol)
    next if o == d || (d.is_a?(Float) && (o - d).abs < 1e-4) || (d == "" && [nil, "", "[[EMPTY]]"].include?(o))

    hata += 1
    puts "#{s.yol}: #{d.inspect} yazıldı, #{o.inspect} okundu"
  rescue AyarHatasi => e
    hata += 1
    puts "#{s.yol}: #{e.message}"
  end
end
h.kaydet!
Soket.yenile
puts "Yeniden yükleme sonrası hata: #{Soket.hatalar.inspect}"
bozuk = h.durum["secenekler"].count { |k, v| (o = h.oku_canli(k)) != v && !(v.is_a?(Float) && (o - v).abs < 1e-4) && v != "" }
puts "#{satirlar.size} seçenek, #{hata} yazma hatası, dosyadan yüklenince tutmayan: #{bozuk}"
h.durum["secenekler"].keys.each { |k| h.durum["secenekler"].delete(k) }
h.kaydet!
Soket.yenile
exit(hata.zero? && bozuk.zero? ? 0 : 1)
