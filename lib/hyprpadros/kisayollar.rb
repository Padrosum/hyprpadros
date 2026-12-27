# frozen_string_literal: true
require_relative "hypr"

module HyprPadros
  module Kisayollar
    DEGISTIRICILER = { "SHIFT" => 1, "CTRL" => 4, "ALT" => 8, "SUPER" => 64 }.freeze
    SIRA = %w[CTRL SUPER SHIFT ALT].freeze

    GRUPLAR = {
      "Uygulamalar" => { "kbTerminal" => "Terminal", "kbBrowser" => "Tarayıcı", "kbEditor" => "Metin düzenleyici",
                         "kbFileExplorer" => "Dosya yöneticisi", "kbAudioSettings" => "Ses ayarları" },
      "Kabuk" => { "kbLauncher" => "Başlatıcı", "kbSession" => "Oturum menüsü", "kbShowSidebar" => "Bildirim paneli",
                   "kbClearNotifs" => "Bildirimleri temizle", "kbShowPanels" => "Bütün panelleri göster",
                   "kbLock" => "Ekranı kilitle", "kbRestoreLock" => "Kilit ekranını kurtar", "kbSleep" => "Uykuya geç" },
      "Pencere" => { "kbCloseWindow" => "Kapat", "kbWindowFullscreen" => "Tam ekran",
                     "kbWindowBorderedFullscreen" => "Büyüt (kenarlıklı)", "kbToggleWindowFloating" => "Yüzdür / yerleştir",
                     "kbPinWindow" => "Bütün alanlara sabitle", "kbWindowPip" => "Resim içinde resim",
                     "kbCenterWindow" => "Ortala", "kbNormalizeWindow" => "Uygun boyuta getir",
                     "kbMoveWindow" => "Sürükleyerek taşı", "kbResizeWindow" => "Sürükleyerek boyutlandır",
                     "kbWindowDecreaseWidth" => "Daralt", "kbWindowIncreaseWidth" => "Genişlet",
                     "kbWindowDecreaseHeight" => "Kısalt", "kbWindowIncreaseHeight" => "Uzat" },
      "Pencere grupları" => { "kbWindowCycleNext" => "Sonraki pencere", "kbWindowCyclePrev" => "Önceki pencere",
                              "kbWindowGroupCycleNext" => "Grupta sonraki", "kbWindowGroupCyclePrev" => "Grupta önceki",
                              "kbToggleGroup" => "Grup yap / boz", "kbUngroup" => "Gruptan çıkar", "kbGroupLockActive" => "Grubu kilitle" },
      "Çalışma alanları" => { "kbNextWs" => "Sonraki alan", "kbPrevWs" => "Önceki alan", "kbNextWsGroup" => "Sonraki onluk",
                              "kbPrevWsGroup" => "Önceki onluk", "kbMoveWinToWsNext" => "Pencereyi sonraki alana taşı",
                              "kbMoveWinToWsPrev" => "Pencereyi önceki alana taşı", "kbMoveWinToWsSpecial" => "Pencereyi özel alana taşı",
                              "kbMoveWinFromWsSpecial" => "Pencereyi özel alandan çıkar" },
      "Özel alanlar" => { "kbSpecialWs" => "Özel alan", "kbSystemMonitorWs" => "Sistem izleyici", "kbMusicWs" => "Müzik",
                          "kbCommunicationWs" => "İletişim", "kbTodoWs" => "Yapılacaklar" },
      "Ekran görüntüsü ve kayıt" => { "kbScreenshot" => "Bütün ekran", "kbScreenshotFreeze" => "Dondurup alan seç",
                                      "kbScreenshotRegion" => "Alan seç", "kbRecord" => "Ekranı kaydet",
                                      "kbRecordSound" => "Sesle kaydet", "kbRecordRegion" => "Alanı kaydet", "kbColorPicker" => "Renk seç" },
      "Medya" => { "kbMediaToggle" => "Oynat / duraklat", "kbMediaNext" => "Sonraki", "kbMediaPrev" => "Önceki",
                   "kbMediaStop" => "Durdur", "kbVolumeMute" => "Sesi kapat" },
      "Pano ve emoji" => { "kbClipboard" => "Pano geçmişi", "kbClipboardDel" => "Panodan sil",
                           "kbClipboardPasteLatest" => "Son kopyayı yazarak yapıştır", "kbEmoji" => "Emoji seç" }
    }.freeze

    # Yalnız değiştirici tuş alan girdiler: sonuna 0-9 eklenir.
    RAKAMLI = { "kbGoToWs" => "Alana git", "kbMoveWinToWs" => "Pencereyle birlikte git",
                "kbMoveWinToWsSilent" => "Pencereyi gönder, yerinde kal", "kbGoToWsGroup" => "Onluğa git",
                "kbMoveWinToWsGroup" => "Pencereyi onluğa taşı" }.freeze
    RAKAMLI_SECENEK = ["SUPER", "SUPER + SHIFT", "SUPER + ALT", "CTRL + SUPER", "CTRL + SUPER + ALT",
                       "CTRL + SUPER + SHIFT", "SUPER + SHIFT + ALT", "ALT", "CTRL + ALT"].freeze

    ADLAR = GRUPLAR.values.reduce(:merge).freeze

    # Hyprland Türkçe harfleri kendi yazımıyla değil, xkb adıyla tanır.
    TURKCE = { "ş" => "scedilla", "ı" => "idotless", "ğ" => "gbreve", "ü" => "udiaeresis", "ö" => "odiaeresis", "ç" => "ccedilla" }.freeze
    BUYUK = { "Ş" => "ş", "Ğ" => "ğ", "Ü" => "ü", "Ö" => "ö", "Ç" => "ç", "İ" => "i" }.freeze

    module_function

    # "shift+super + a" -> "SUPER + SHIFT + A"; tanınmayan biçimde nil.
    def duzelt(metin)
      p = metin.to_s.split("+").map(&:strip)
      return if p.empty? || p.any?(&:empty?)

      *mod, tus = p
      mod = mod.map { |m| { "CONTROL" => "CTRL", "WIN" => "SUPER", "MOD4" => "SUPER" }.fetch(m.upcase, m.upcase) }
      tus = BUYUK.fetch(tus, tus)
      tus = TURKCE.fetch(tus, tus)
      return unless mod.all? { |m| DEGISTIRICILER.key?(m) } && tus.match?(/\A[\w:]+\z/)

      tus = tus.upcase if tus.size == 1
      ((SIRA & mod) + [tus]).join(" + ")
    end

    # Karşılaştırma için [maske, tuş].
    def anahtar(metin)
      d = duzelt(metin) or return
      *mod, tus = d.split(" + ")
      [mod.sum { |m| DEGISTIRICILER[m] }, tus.downcase]
    end

    # Ekranda gösterilen hâli: "SUPER + scedilla" -> "SUPER + Ş"
    def goster(metin) = metin.to_s.gsub(/[a-z]+\z/) { |x| (h = TURKCE.key(x)) ? (h == "ı" ? "I (ı)" : BUYUK.key(h)) : x }

    # Bu tuşu kullanan başka kısayol: [tür, ad, etiket]; yoksa nil.
    # :degisken, :kisisel ve :superwhisper buradan kaldırılabilir; :sabit yalnız bildirilir.
    def cakisma(metin, degiskenler, hypr, haric: nil, sw: nil)
      a = anahtar(metin) or return
      return if haric && Array(degiskenler.al(haric)).any? { |t| anahtar(t) == a }

      ADLAR.each { |ad, b| return [:degisken, ad, b] if ad != haric && Array(degiskenler.al(ad)).any? { |t| anahtar(t) == a } }
      hypr.durum["kisayollar"].each { |k| return [:kisisel, k["tus"], k["komut"]] if anahtar(k["tus"]) == a }
      if (id = sw&.tutan(a)) then return [:superwhisper, id, "Superwhisper: #{Superwhisper::TUSLAR[id][0]}"] end
      RAKAMLI.each { |ad, b| return [:sabit, ad, b] if a[1].match?(/\A\d\z/) && anahtar("#{degiskenler.al(ad)} + #{a[1]}") == a }
      return [:sabit, nil, "Pencere odağı / taşıma"] if %w[left right up down].include?(a[1]) && [64, 65].include?(a[0])

      [:sabit, nil, "Caelestia, HyprMod ya da hypr-user.lua"] if canli?(a)
    end

    def canli?(anahtar)
      return false unless Soket.var?

      Soket.json("binds").any? do |b|
        tus = b["keycode"].to_i.positive? ? "code:#{b["keycode"]}" : b["key"].to_s.downcase
        [b["modmask"], tus] == anahtar && b["submap"].to_s.empty?
      end
    end
  end
end
