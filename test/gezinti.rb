#!/usr/bin/env ruby
# frozen_string_literal: true
# Her sayfayı açıp ekran görüntüsü alır; yalnız deneme oturumunda: HYPRPADROS_DENEME=1 ruby test/gezinti.rb KLASÖR
abort "Yalnız deneme oturumunda çalışır (HYPRPADROS_DENEME=1)." unless ENV["HYPRPADROS_DENEME"]
require "adwaita"
require_relative "../lib/hyprpadros/pencere"
klasor = ARGV.fetch(0)
secili = ARGV[1..].map(&:to_sym)
u = Adwaita::Application.new("uk.padrosum.HyprPadros.Gezinti", :default_flags)
u.signal_connect("activate") do |x|
  w = HyprPadros::Pencere.new(x)
  w.goster
  sayfalar = HyprPadros::Sayfalar::LISTE.map(&:kimlik)
  sayfalar &= secili unless secili.empty?
  i = -1
  GLib::Timeout.add(1300) do
    system("grim", "-o", ENV.fetch("EKRAN", "HEADLESS-9"), File.join(klasor, "#{sayfalar[i]}.png")) if i >= 0
    i += 1
    if sayfalar[i] then w.git(sayfalar[i]); true
    else x.quit; false
    end
  end
end
u.run([])
