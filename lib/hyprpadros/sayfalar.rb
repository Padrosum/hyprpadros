# frozen_string_literal: true
require_relative "kisayollar"
module HyprPadros
  # Bütün ayarların tanımı. Arayüz ve arama buradan üretilir; yeni ayar eklemek bir satırdır.
  module Sayfalar
    Satir = Struct.new(:depo, :yol, :tur, :baslik, :alt, :o, keyword_init: true) do
      def kimlik = "#{depo}:#{yol}"
    end
    Grup = Struct.new(:baslik, :alt, :satirlar)
    Sayfa = Struct.new(:kimlik, :baslik, :simge, :bolum, :gruplar)

    LISTE = []

    class Kurucu
      def initialize(sayfa) = @s = sayfa

      def grup(baslik = nil, alt = nil)
        @s.gruplar << Grup.new(baslik, alt, [])
        yield
      end

      # Elle yazılmış bölüm: Pencere'deki `ozel_<ad>` yöntemi doldurur. `sozler` aramada bulunur.
      def ozel(ad, *sozler) = @s.gruplar << Grup.new(ad, sozler, nil)

      def ekle(depo, yol, tur, baslik, alt = nil, **o)
        @s.gruplar.last.satirlar << Satir.new(depo:, yol:, tur:, baslik:, alt:, o:)
      end

      def ac(yol, baslik, alt = nil) = ekle(depo(yol), yol, :anahtar, baslik, alt)
      def sayi(yol, aralik, baslik, alt = nil, **o) = ekle(depo(yol), yol, :sayi, baslik, alt, aralik:, **o)
      def yuzde(yol, aralik, baslik, alt = nil, **o) = ekle(depo(yol), yol, :sayi, baslik, alt, aralik:, adim: 5, carpan: 100, birim: "%", **o)
      def sec(yol, secenekler, baslik, alt = nil) = ekle(depo(yol), yol, :secim, baslik, alt, secenekler:)
      def metin(yol, baslik, alt = nil) = ekle(depo(yol), yol, :metin, baslik, alt)
      def sirali(yol, adlar, baslik) = ekle(:kabuk, yol, :sirali, baslik, nil, adlar:)
      def font(yollar, baslik, alt = nil) = ekle(:kabuk, Array(yollar).first, :font, baslik, alt, yollar: Array(yollar))
      def uygulama(yol, baslik, alt = nil, **o) = ekle(depo(yol), yol, :uygulama, baslik, alt, **o)

      private

      def depo(yol) = yol.include?(":") ? :hypr : (yol.include?(".") ? :kabuk : :degisken)
    end

    def self.sayfa(kimlik, baslik, simge, bolum, &blok)
      s = Sayfa.new(kimlik, baslik, simge, bolum, [])
      Kurucu.new(s).instance_eval(&blok)
      LISTE << s
    end

    BIRIMLER = { "Auto" => "Otomatik", "Celsius" => "Celsius", "Fahrenheit" => "Fahrenheit", "Kelvin" => "Kelvin" }.freeze
    GECISLER = { "Crossfade" => "Yumuşak geçiş", "ChromaticBloom" => "Renk patlaması", "ColourDistance" => "Renk uzaklığı",
                 "Crosshatch" => "Çapraz tarama", "Crosswarp" => "Çapraz bükülme", "Directional" => "Kaydırma",
                 "DirectionalWipe" => "Silme", "FadeColour" => "Renge karışma", "Glitch" => "Bozulma",
                 "GlitchDisplace" => "Kayan bozulma", "HeatMelt" => "Erime", "InkSplash" => "Mürekkep sıçraması",
                 "InkwellDrop" => "Mürekkep damlası", "Iris" => "Diyafram", "Morph" => "Dönüşüm",
                 "ParametricGlitch" => "Dalgalı bozulma", "Perlin" => "Bulut", "Pixelate" => "Pikselleşme",
                 "PixelfadeWave" => "Piksel dalgası", "PlasmaFlow" => "Plazma", "PolkaDotsCurtain" => "Puantiye",
                 "PuzzleRight" => "Yapboz", "RandomSquares" => "Rastgele kareler", "Smoke" => "Duman",
                 "SoftWarpFade" => "Yumuşak bükülme", "VoronoiShatter" => "Kırılma", "ZoomBlurPull" => "Yakınlaşma" }.freeze

    sayfa :genel, "Genel bakış", "user-home-symbolic", nil do
      ozel :genel, "Sürümler", "Hızlı ayarlar", "Rahatsız etme", "Oyun modu", "Uyanık tut"
    end

    sayfa :duvar, "Duvar kâğıdı ve renkler", "preferences-desktop-wallpaper-symbolic", "Görünüm" do
      ozel :duvar, "Duvar kâğıdı", "Resim seç", "Rastgele"
      grup "Geçiş" do
        sec "background.wallpaperTransition", GECISLER, "Değişirken", "Yeni duvar kâğıdına geçiş biçimi"
        ac "background.wallpaperEnabled", "Duvar kâğıdını kabuk çizsin", "Kapatırsanız başka bir duvar kâğıdı programı kullanabilirsiniz"
      end
      ozel :renkler, "Renk düzeni", "Tema", "Koyu", "Açık", "Catppuccin", "Nord", "Gruvbox", "Dracula", "Tokyo Night", "Rose Pine"
    end

    sayfa :kabuk, "Kabuk görünümü", "preferences-desktop-appearance-symbolic", "Görünüm" do
      grup "Biçim" do
        yuzde "appearance.rounding.scale", 0..200, "Köşe yuvarlaklığı"
        yuzde "appearance.spacing.scale", 50..200, "Öğeler arası boşluk"
        yuzde "appearance.padding.scale", 50..200, "İç boşluk"
        yuzde "appearance.font.scale", 70..160, "Yazı boyutu"
        yuzde "appearance.anim.durations.scale", 0..200, "Animasyon süresi", "Küçük değer daha hızlıdır"
        yuzde "appearance.deformScale", 0..200, "Esneme", "Paneller açılırken ne kadar esnesin"
      end
      grup "Saydamlık" do
        ac "appearance.transparency.enabled", "Saydam paneller"
        yuzde "appearance.transparency.base", 30..100, "Zemin opaklığı"
        yuzde "appearance.transparency.layers", 0..100, "Katman opaklığı"
      end
      grup "Ekran çerçevesi" do
        sayi "border.thickness", 0..40, "Kalınlık", nil, birim: "px"
        sayi "border.rounding", 0..80, "İç köşe yuvarlaklığı", nil, birim: "px"
        sayi "border.smoothing", 0..60, "Birleşme yumuşaklığı", "Panel çerçeveye bağlanırken oluşan kavis", birim: "px"
        sayi "border.screenRounding", 0..60, "Ekran köşeleri", nil, birim: "px"
      end
      grup "Yazı tipleri" do
        font %w[body title headline label].map { |x| "appearance.font.#{x}.family" }, "Arayüz"
        font "appearance.font.mono.family", "Eş aralıklı"
        font "appearance.font.clock", "Saat"
        font "appearance.font.workspaces", "Çalışma alanı adları"
      end
    end

    sayfa :imlec, "Fare imleci", "input-mouse-symbolic", "Görünüm" do
      ozel :imlec, "İmleç teması", "İmleç boyutu", "İmleç kur", "Cursor", "Bibata"
      grup "Davranış" do
        sayi "cursor:inactive_timeout", 0..30, "Durunca gizle", "0 hiç gizlemez", birim: "sn"
        ac "cursor:hide_on_key_press", "Yazarken gizle"
        ac "cursor:no_warps", "Odak değişince imleci taşıma"
      end
    end

    sayfa :masaustu, "Masaüstü öğeleri", "preferences-system-time-symbolic", "Görünüm" do
      grup "Masaüstü saati" do
        ac "background.desktopClock.enabled", "Saati göster"
        sec "background.desktopClock.position",
            { "top-left" => "Sol üst", "top-center" => "Üst orta", "top-right" => "Sağ üst", "middle-left" => "Sol orta",
              "middle-center" => "Orta", "middle-right" => "Sağ orta", "bottom-left" => "Sol alt",
              "bottom-center" => "Alt orta", "bottom-right" => "Sağ alt" }, "Konum"
        yuzde "background.desktopClock.scale", 50..300, "Boyut"
        ac "background.desktopClock.invertColors", "Renkleri ters çevir"
      end
      grup "Saatin zemini ve gölgesi" do
        ac "background.desktopClock.background.enabled", "Zemin"
        yuzde "background.desktopClock.background.opacity", 0..100, "Zemin opaklığı"
        ac "background.desktopClock.background.blur", "Zemini bulanıklaştır"
        ac "background.desktopClock.shadow.enabled", "Gölge"
        yuzde "background.desktopClock.shadow.opacity", 0..100, "Gölge opaklığı"
        yuzde "background.desktopClock.shadow.blur", 0..100, "Gölge yumuşaklığı"
      end
      grup "Ses görselleştirici", "Çalan müziğe göre duvar kâğıdında hareket eden çubuklar" do
        ac "background.visualiser.enabled", "Göster"
        ac "background.visualiser.autoHide", "Pencere açıkken gizle"
        ac "background.visualiser.blur", "Arkasını bulanıklaştır"
        sayi "services.visualiserBars", 10..150, "Çubuk sayısı", nil, adim: 5
        yuzde "background.visualiser.rounding", 0..200, "Çubuk yuvarlaklığı"
        yuzde "background.visualiser.spacing", 0..300, "Çubuk aralığı"
        yuzde "background.visualiser.centerGap", 0..80, "Orta boşluk"
      end
    end

    sayfa :pencereler, "Pencereler", "focus-windows-symbolic", "Masaüstü" do
      grup "Boşluk ve kenarlık" do
        sayi "general:gaps_in", 0..40, "Pencereler arası boşluk", nil, birim: "px"
        sayi "general:gaps_out", 0..80, "Ekran kenarı boşluğu", nil, birim: "px"
        sayi "singleWindowGapsOut", 0..80, "Tek pencerede kenar boşluğu", "Alanda yalnız bir pencere varken geçerli", birim: "px"
        sayi "general:gaps_workspaces", 0..100, "Çalışma alanları arası boşluk", nil, birim: "px"
        sayi "general:border_size", 0..10, "Kenarlık kalınlığı", nil, birim: "px"
        ac "general:resize_on_border", "Kenarından tutup boyutlandır"
      end
      grup "Köşe ve opaklık" do
        sayi "decoration:rounding", 0..40, "Köşe yuvarlaklığı", nil, birim: "px"
        sayi "decoration:rounding_power", 1..10, "Köşe biçimi", "2 daire, büyük değerler kareye yakın", adim: 0.5, basamak: 1
        yuzde "windowOpacity", 40..100, "Pencere opaklığı", "Bütün pencerelere uygulanır; tam ekranda geçersizdir"
        ac "decoration:dim_inactive", "Etkin olmayanları karart"
        yuzde "decoration:dim_strength", 0..100, "Karartma"
      end
      grup "Yerleşim" do
        sec "general:layout", { "dwindle" => "Sarmal (dwindle)", "master" => "Ana pencere (master)", "scrolling" => "Kayan sütunlar (scrolling)", "monocle" => "Tek pencere (monocle)" }, "Düzen"
        ac "dwindle:preserve_split", "Bölme yönünü koru", "Sarmal düzen"
        ac "dwindle:smart_split", "Bölme yönünü imleç belirlesin", "Sarmal düzen"
        yuzde "master:mfact", 20..80, "Ana pencerenin payı", "Ana pencere düzeni"
        yuzde "scrolling:column_width", 20..100, "Sütun genişliği", "Kayan sütun düzeni"
      end
      grup "Yüzen pencerelerde yapışma" do
        ac "general:snap:enabled", "Kenarlara yapıştır"
        sayi "general:snap:window_gap", 0..50, "Pencereye uzaklık", nil, birim: "px"
        sayi "general:snap:monitor_gap", 0..50, "Ekran kenarına uzaklık", nil, birim: "px"
      end
      grup "Odak" do
        ac "misc:focus_on_activate", "Dikkat isteyen pencereye geç"
        sec "misc:on_focus_under_fullscreen", { 0 => "Arkada kalsın", 1 => "Tam ekranı devralsın", 2 => "Tam ekrandan çıkılsın" }, "Tam ekranın arkasında pencere açılınca"
        ac "misc:enable_swallow", "Terminali yut", "Terminalden açılan pencere, terminalin yerine geçer"
        metin "misc:swallow_regex", "Yutulacak pencere sınıfı", "Örneğin ^(kitty)$"
      end
    end

    sayfa :efektler, "Efektler", "applications-graphics-symbolic", "Masaüstü" do
      grup "Animasyon" do
        ac "animations:enabled", "Animasyonlar"
        ac "misc:animate_manual_resizes", "Boyutlandırırken canlandır"
        ac "misc:animate_mouse_windowdragging", "Sürüklerken canlandır"
      end
      grup "Bulanıklık" do
        ac "decoration:blur:enabled", "Saydam pencerelerin arkasını bulanıklaştır"
        sec "decoration:blur:variant", { 0 => "Klasik", 1 => "Buzlu cam", 2 => "Dalgacık", 3 => "Damlalar", 4 => "Su", 5 => "Sıvı kavanozu",
                                         6 => "Prizma", 7 => "Sıcak hava", 8 => "Akrilik", 9 => "Kutup ışığı", 10 => "Pus" }, "Tür"
        sayi "decoration:blur:size", 1..30, "Güç"
        sayi "decoration:blur:passes", 1..6, "Geçiş sayısı", "Yüksek değer daha yumuşaktır ve ekran kartını daha çok yorar"
        yuzde "decoration:blur:vibrancy", 0..100, "Renk canlılığı"
        yuzde "decoration:blur:noise", 0..20, "Kumlanma", nil, adim: 1
        ac "decoration:blur:popups", "Menüler"
        ac "decoration:blur:special", "Özel çalışma alanı", "Ekran kartını en çok yoran seçenek"
        ac "decoration:blur:xray", "Yalnız duvar kâğıdını göster", "Yüzen pencereler arkadaki pencereleri değil, duvar kâğıdını gösterir"
      end
      grup "Gölge ve parıltı" do
        ac "decoration:shadow:enabled", "Gölge"
        sayi "decoration:shadow:range", 0..60, "Gölge genişliği", nil, birim: "px"
        sayi "decoration:shadow:render_power", 1..4, "Gölgenin sönümü", "Yüksek değerde gölge daha hızlı kaybolur"
        ac "decoration:glow:enabled", "Kenar parıltısı"
        sayi "decoration:glow:range", 0..60, "Parıltı genişliği", nil, birim: "px"
      end
      grup "Eğlencelik" do
        ac "decoration:wobble:enabled", "Jöle pencereler"
        yuzde "decoration:wobble:intensity", 0..200, "Sallanma"
        ac "decoration:motion_blur:enabled", "Hareket bulanıklığı"
        sayi "decoration:motion_blur:samples", 1..32, "Hareket bulanıklığı kalitesi"
      end
    end

    sayfa :ekranlar, "Ekranlar", "video-display-symbolic", "Masaüstü" do
      ozel :ekranlar, "Çözünürlük", "Yenileme hızı", "Hz", "Ölçek", "Yön", "Monitör", "Uyarlanabilir eşitleme"
      grup "Bütün ekranlar" do
        sec "misc:vrr", { 0 => "Kapalı", 1 => "Açık", 2 => "Yalnız tam ekranda", 3 => "Tam ekran oyun ve videoda" }, "Değişken yenileme hızı (VRR)", "Ekranın kendi ayarı varsa o geçerlidir"
        ac "general:allow_tearing", "Yırtılmaya izin ver", "Oyunlarda gecikmeyi azaltır; pencere kuralı da gerekir"
        ac "misc:mouse_move_enables_dpms", "Fare oynayınca ekranı aç"
        ac "misc:key_press_enables_dpms", "Tuşa basınca ekranı aç"
        ac "xwayland:force_zero_scaling", "Eski uygulamaları ölçekleme", "X11 pencereleri netleşir ama küçük görünebilir"
      end
    end

    sayfa :girdi, "Klavye, fare, dokunmatik", "input-keyboard-symbolic", "Masaüstü" do
      ozel :klavye, "Klavye düzeni", "Türkçe", "Dil değiştirme"
      grup "Klavye" do
        ac "input:numlock_by_default", "Açılışta NumLock açık olsun"
        sayi "input:repeat_delay", 100..1000, "Tuş yineleme gecikmesi", nil, adim: 10, birim: "ms"
        sayi "input:repeat_rate", 5..100, "Yineleme hızı", nil, birim: "/sn"
      end
      grup "Fare" do
        yuzde "input:sensitivity", -100..100, "İmleç hızı"
        sec "input:accel_profile", { "" => "Varsayılan", "flat" => "Sabit (ivmesiz)", "adaptive" => "Uyarlanan" }, "İvme"
        ac "input:natural_scroll", "Doğal kaydırma"
        sayi "input:scroll_factor", 0.1..5, "Kaydırma hızı", nil, adim: 0.1, basamak: 1, birim: "×"
        ac "input:left_handed", "Solak düzen"
        sec "input:follow_mouse", { 0 => "Tıklayınca", 1 => "Üzerine gelince", 2 => "Ayrık: klavye tıklananda", 3 => "Tamamen ayrı" }, "Pencere odağı"
        ac "misc:middle_click_paste", "Orta tuşla yapıştır"
      end
      grup "Dokunmatik yüzey" do
        ac "touchpadDisableTyping", "Yazarken kapat"
        ac "input:touchpad:natural_scroll", "Doğal kaydırma"
        sayi "touchpadScrollFactor", 0.1..3, "Kaydırma hızı", nil, adim: 0.1, basamak: 1, birim: "×"
        ac "input:touchpad:tap-to-click", "Dokunarak tıkla"
        ac "input:touchpad:tap-and-drag", "Dokunup sürükle"
        ac "input:touchpad:clickfinger_behavior", "İki parmakla sağ tık", "Tıklama bölgeye göre değil, parmak sayısına göre"
        sec "input:touchpad:drag_3fg", { 0 => "Kapalı", 1 => "Üç parmak", 2 => "Dört parmak" }, "Parmakla sürükleme"
      end
      grup "Parmak hareketleri" do
        sayi "workspaceSwipeFingers", 3..5, "Alan değiştirme", "Yana kaydırma", birim: "parmak"
        sayi "gestureFingers", 3..5, "Özel alan", "Yukarı ve aşağı kaydırma", birim: "parmak"
        sayi "gestureFingersMore", 3..5, "Uykuya geçme", "Aşağı kaydırma", birim: "parmak"
        sayi "gestures:workspace_swipe_distance", 100..1500, "Kaydırma mesafesi", nil, adim: 50, birim: "px"
      end
    end

    sayfa :kisayollar, "Kısayollar", "preferences-desktop-keyboard-shortcuts-symbolic", "Masaüstü" do
      ozel :kisayollar, *(defined?(Kisayollar) ? Kisayollar::ADLAR.values + ["Superwhisper", "Sesle yazma", "Dikte"] : [])
    end

    sayfa :uygulamalar, "Uygulamalar ve başlangıç", "view-app-grid-symbolic", "Masaüstü" do
      grup "Kısayolların açtığı uygulamalar" do
        uygulama "terminal", "Terminal", nil, esle: "general.apps.terminal"
        uygulama "browser", "Tarayıcı"
        uygulama "fileExplorer", "Dosya yöneticisi", nil, esle: "general.apps.explorer"
        uygulama "editor", "Metin düzenleyici"
        uygulama "audioSettings", "Ses ayarları", nil, esle: "general.apps.audio"
        uygulama "general.apps.playback", "Medya oynatıcı", "Ekran kayıtlarını açar"
      end
      ozel :baslangic, "Başlangıçta aç", "Otomatik başlat"
    end

    sayfa :cubuk, "Çubuk", "sidebar-show-symbolic", "Kabuk" do
      grup "Davranış" do
        ac "bar.persistent", "Hep görünsün"
        ac "bar.showOnHover", "Kenara gelince aç", "Hep görünmüyorsa geçerli"
        ac "bar.popouts.activeWindow", "Pencere önizlemesi"
        ac "bar.popouts.tray", "Tepsi menüleri"
        ac "bar.popouts.statusIcons", "Durum simgesi ayrıntıları"
      end
      grup "Üzerinde kaydırma" do
        ac "bar.scrollActions.workspaces", "Çalışma alanı değiştir"
        ac "bar.scrollActions.volume", "Sesi değiştir"
        ac "bar.scrollActions.brightness", "Parlaklığı değiştir"
      end
      grup "Çalışma alanları" do
        sayi "bar.workspaces.shown", 1..10, "Gösterilen alan"
        sec "bar.workspaces.displayType", { "Shapes" => "Şekiller", "Text" => "Yazı", "Icons" => "Simgeler" }, "Gösterim"
        ac "bar.workspaces.showWindows", "Pencere simgeleri"
        sayi "bar.workspaces.maxWindowIcons", 0..15, "En çok pencere simgesi"
        ac "bar.workspaces.showUnoccupied", "Boş alanları göster"
        ac "bar.workspaces.occupiedBg", "Dolu alanlara zemin"
        ac "bar.workspaces.activeIndicator", "Etkin alan göstergesi"
        ac "bar.workspaces.activeTrail", "Gösterge iz bıraksın"
        ac "bar.workspaces.perMonitor", "Her ekranın alanları ayrı"
      end
      grup "Saat ve etkin pencere" do
        ac "bar.clock.showDate", "Tarih"
        ac "bar.clock.showSeconds", "Saniye"
        ac "bar.clock.showIcon", "Takvim simgesi"
        ac "bar.clock.background", "Saate zemin"
        ac "bar.activeWindow.compact", "Kısa pencere başlığı"
        ac "bar.activeWindow.inverted", "Pencere başlığını ters yönde yaz"
      end
      grup "Sistem tepsisi" do
        ac "bar.tray.compact", "Sıkışık"
        ac "bar.tray.background", "Zemin"
        ac "bar.tray.recolour", "Simgeleri temaya boya"
      end
      sirali_grup = { "logo" => "Logo", "workspaces" => "Çalışma alanları", "spacer" => "Boşluk", "activeWindow" => "Etkin pencere",
                      "tray" => "Sistem tepsisi", "clock" => "Saat", "statusIcons" => "Durum simgeleri", "power" => "Güç düğmesi" }
      grup "Çubuktaki sıra", "Yukarıdan aşağıya" do
        sirali "bar.entries", sirali_grup, "Çubuktaki öğeler"
      end
      grup "Durum simgeleri" do
        sirali "bar.statusIcons", { "lockStatus" => "Caps / Num Lock", "audio" => "Ses", "microphone" => "Mikrofon", "kbLayout" => "Klavye düzeni",
                                    "network" => "Ağ", "bluetooth" => "Bluetooth", "battery" => "Pil" }, "Durum simgeleri"
      end
    end

    sayfa :paneller, "Başlatıcı ve paneller", "view-grid-symbolic", "Kabuk" do
      grup "Başlatıcı" do
        ac "launcher.enabled", "Etkin"
        ac "launcher.showOnHover", "Alt kenara gelince aç"
        sayi "launcher.maxShown", 3..15, "Gösterilen sonuç"
        sayi "launcher.maxWallpapers", 3..15, "Gösterilen duvar kâğıdı"
        ac "launcher.useFuzzy.apps", "Uygulamalarda yaklaşık arama", "Yazım hatasını hoş görür"
        ac "launcher.useFuzzy.wallpapers", "Duvar kâğıtlarında yaklaşık arama"
        ac "launcher.enableDangerousActions", "Kapatma ve yeniden başlatma komutları", "Başlatıcıdan bilgisayarı kapatmaya izin verir"
        ac "launcher.vimKeybinds", "Vim tuşları", "Ctrl + J / K ile gezinme"
        metin "launcher.actionPrefix", "Komut öneki"
      end
      grup "Kontrol paneli" do
        ac "dashboard.enabled", "Etkin"
        ac "dashboard.showOnHover", "Üst kenara gelince aç"
        ac "dashboard.showDashboard", "Özet sekmesi"
        ac "dashboard.showMedia", "Medya sekmesi"
        ac "dashboard.showPerformance", "Performans sekmesi"
        ac "dashboard.showWeather", "Hava durumu sekmesi"
        ac "dashboard.showClockSeconds", "Saatte saniye"
        sayi "dashboard.resourceUpdateInterval", 250..5000, "Kaynak yenileme aralığı", nil, adim: 250, birim: "ms"
      end
      grup "Performans sekmesinde" do
        ac "dashboard.performance.showCpu", "İşlemci"
        ac "dashboard.performance.showGpu", "Ekran kartı"
        ac "dashboard.performance.showMemory", "Bellek"
        ac "dashboard.performance.showStorage", "Depolama"
        ac "dashboard.performance.showNetwork", "Ağ"
        ac "dashboard.performance.showBattery", "Pil"
      end
      grup "Yan panel ve araçlar" do
        ac "sidebar.enabled", "Bildirim paneli"
        ac "sidebar.showOnHover", "Bildirim panelini kenara gelince aç"
        ac "utilities.enabled", "Araç paneli"
        ac "utilities.showOnHover", "Araç panelini köşeye gelince aç"
        ac "utilities.cards.keepAwake", "Uyanık tut kartı"
        ac "utilities.cards.recorder", "Ekran kaydı kartı"
        ac "utilities.cards.quickToggles", "Hızlı düğmeler kartı"
      end
      grup "Hızlı düğmeler" do
        sirali "utilities.quickToggles", { "wifi" => "Wi-Fi", "bluetooth" => "Bluetooth", "mic" => "Mikrofon", "settings" => "Ayarlar", "gameMode" => "Oyun modu",
                                           "wallpaperPlaying" => "Hareketli duvar kâğıdı", "dnd" => "Rahatsız etme", "vpn" => "VPN" }, "Hızlı düğmeler"
      end
      grup "Oturum menüsü" do
        ac "session.enabled", "Etkin"
        ac "session.vimKeybinds", "Vim tuşları"
      end
    end

    sayfa :bildirim, "Bildirimler ve göstergeler", "preferences-system-notifications-symbolic", "Kabuk" do
      grup "Bildirimler" do
        ac "notifs.expire", "Kendiliğinden kapansın"
        sayi "notifs.defaultExpireTimeout", 1..30, "Ekranda kalma süresi", nil, carpan: 0.001, birim: "sn"
        sec "notifs.fullscreen", { "On" => "Göster", "Off" => "Gösterme" }, "Tam ekrandayken"
        sayi "notifs.fullscreenExpireTimeout", 1..30, "Tam ekranda kalma süresi", nil, carpan: 0.001, birim: "sn"
        ac "notifs.openExpanded", "Açık gelsin"
        ac "notifs.actionOnClick", "Tıklayınca ilk eylemi çalıştır"
        sayi "notifs.groupPreviewNum", 1..10, "Grupta önizlenen bildirim"
      end
      grup "Ses ve parlaklık göstergesi" do
        ac "osd.enabled", "Etkin"
        ac "osd.showOnHover", "Kenara gelince aç"
        ac "osd.enableBrightness", "Parlaklık"
        ac "osd.enableMicrophone", "Mikrofon"
        sayi "osd.hideDelay", 0.5..10, "Gizlenme süresi", nil, carpan: 0.001, adim: 0.5, basamak: 1, birim: "sn"
      end
      grup "Kısa mesajlar", "Bir şey değişince köşede beliren küçük bilgi" do
        sayi "utilities.maxToasts", 1..10, "Aynı anda en çok"
        ac "utilities.toasts.configLoaded", "Kabuk ayarı yüklendi", "Bu programda ayar değiştirdikçe çıkan mesaj budur"
        ac "utilities.toasts.chargingChanged", "Şarj takıldı / çıktı"
        ac "utilities.toasts.audioOutputChanged", "Ses çıkışı değişti"
        ac "utilities.toasts.audioInputChanged", "Mikrofon değişti"
        ac "utilities.toasts.capsLockChanged", "Caps Lock"
        ac "utilities.toasts.numLockChanged", "Num Lock"
        ac "utilities.toasts.kbLayoutChanged", "Klavye düzeni"
        ac "utilities.toasts.gameModeChanged", "Oyun modu"
        ac "utilities.toasts.dndChanged", "Rahatsız etme"
        ac "utilities.toasts.vpnChanged", "VPN"
        ac "utilities.toasts.nowPlaying", "Çalan parça"
      end
    end

    sayfa :kilit, "Kilit ve güç", "system-lock-screen-symbolic", "Sistem" do
      ozel :bosta, "Boşta kalınca", "Ekranı kapat", "Uyku", "Otomatik kilit"
      grup do
        ac "general.idle.lockBeforeSleep", "Uykudan önce kilitle"
        ac "general.idle.inhibitWhenAudio", "Ses çalarken boşta sayma"
        ac "general.idle.inhibitWhenCharging", "Şarjdayken boşta sayma"
        sayi "general.battery.criticalLevel", 1..20, "Kritik pil düzeyi", nil, birim: "%"
      end
      grup "Kilit ekranı" do
        ac "lock.useWallpaper", "Duvar kâğıdını göster"
        ac "lock.hideNotifs", "Bildirimleri gizle"
        ac "lock.enableSessionControls", "Kapatma düğmeleri"
        ac "lock.recolourLogo", "Logoyu temaya boya"
        ac "lock.enableFprint", "Parmak izi"
        ac "lock.enableFaceAuth", "Yüz tanıma", "Howdy ya da Visage kurulu olmalı"
      end
    end

    sayfa :hizmetler, "Bölge ve hizmetler", "weather-few-clouds-symbolic", "Sistem" do
      grup "Bölge" do
        metin "services.weatherLocation", "Hava durumu konumu", "Şehir ya da enlem,boylam; boşsa konumdan bulunur"
        sec "services.weatherUnits", BIRIMLER, "Hava sıcaklığı birimi"
        sec "services.clockFormat", { "Auto" => "Dile göre", "TwelveHour" => "12 saat", "TwentyFourHour" => "24 saat" }, "Saat biçimi"
      end
      grup "Ses ve parlaklık" do
        yuzde "services.maxVolume", 50..200, "En yüksek ses", "Kabuktaki kaydırıcının üst sınırı"
        yuzde "services.audioIncrement", 1..25, "Ses adımı", "Kabukta kaydırınca", adim: 1
        yuzde "services.brightnessIncrement", 1..25, "Parlaklık adımı", nil, adim: 1
        sayi "volumeStep", 1..25, "Ses tuşlarının adımı", nil, birim: "%"
        sayi "volumeMax", 50..200, "Ses tuşlarıyla en yüksek ses", nil, adim: 5, birim: "%"
      end
      grup "Müzik" do
        metin "services.defaultPlayer", "Öncelikli oynatıcı"
        sec "services.lyricsBackend", { "Auto" => "Otomatik", "Local" => "Yalnız yerel dosyalar", "LRCLIB" => "LRCLIB", "NetEase" => "NetEase" }, "Şarkı sözü kaynağı"
      end
      grup "Donanım bilgisi" do
        sec "services.gpuType", { "Auto" => "Otomatik", "Nvidia" => "NVIDIA", "Generic" => "AMD / Intel", "None" => "Gösterme" }, "Ekran kartı"
        sec "services.sensorUnits", BIRIMLER, "Donanım sıcaklığı birimi"
        sec "services.dataUnits", { "Binary" => "İkili (GiB)", "Decimal" => "Ondalık (GB)" }, "Veri birimi"
      end
    end

    sayfa :bakim, "Yedekler ve bakım", "document-save-symbolic", "Sistem" do
      ozel :bakim, "Yedek al", "Geri yükle", "Denetim", "Kabuğu yeniden başlat", "Hyprland'i yeniden yükle"
    end
  end
end
