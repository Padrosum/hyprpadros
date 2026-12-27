# HyprPadros

Hyprland ve Caelestia kabuğu için Türkçe ayarlar uygulaması. Ruby, GTK 4 ve libadwaita ile yazıldı; renklerini Caelestia'nın o anki temasından alır.

```sh
git clone https://github.com/Padrosum/hyprpadros && cd hyprpadros
./kur.sh            # bu kullanıcı için kurar
hyprpadros          # açar
hyprpadros --denetle
```

Gerekenler: Hyprland (Lua ayarlı, 0.57 ile sınandı), Caelestia 2.6, Ruby 3.4, GTK 4, libadwaita ve `lua`.

## Ayarlar nereye yazılıyor?

| Ne | Dosya |
|---|---|
| Çubuk, paneller, bildirimler, kilit | `~/.config/caelestia/shell.json` |
| Kısayollar, varsayılan uygulamalar | `~/.config/caelestia/hypr-vars.lua` (yorumlarınız korunur) |
| Pencere, efekt, girdi, ekran, kişisel kısayollar | `~/.config/caelestia/hyprpadros.json` ve ondan üretilen `hyprpadros.lua` |

İlk Hyprland ayarında `~/.config/hypr/hyprland.lua` sonuna `hyprpadros.lua` dosyasını yükleyen bir satır eklenir. En son yüklendiği için aynı ayarı HyprMod da veriyorsa HyprPadros'unki geçerlidir.

- Her oturumda ilk değişiklikten önce `~/.local/share/hyprpadros/yedekler` altına yedek alınır.
- Hyprland'in reddettiği değişiklik geri alınır.
- Ekran ayarı 15 saniye içinde onaylanmazsa eski hâline döner.

## Geliştirme

Yeni ayar eklemek için `lib/hyprpadros/sayfalar.rb` içine bir satır yeter. Şemalar `sema/` altında, `araclar/` içindeki betiklerle yeni sürümden üretilir.

```sh
ruby test/sinama.rb                        # ekransız
HYPRPADROS_DENEME=1 ruby test/arayuz.rb    # ayrı bir Hyprland oturumunda; ayarları değiştirir
HYPRPADROS_DENEME=1 ruby test/canli.rb     # aynı şekilde
```

## Fare imleci

Kurulu imleç temaları önizlemeleriyle listelenir. İndirilen paketler (`.tar.gz`, `.tar.xz`, `.zip`) artı düğmesiyle `~/.icons` altına kurulur; bunun için `bsdtar` (libarchive) gerekir.

## Superwhisper

Kuruluysa Kısayollar sayfasında sesle yazma tuşları da görünür. Değerleri `superwhisper shortcuts` komutu tutar. Superwhisper tuşlarını `~/.config/hypr/bindings.lua` dosyasına yazar; Caelestia bunu yüklemediği için HyprPadros yükler.

## Lisans

GPL-3.0-or-later, bkz. [LICENSE](LICENSE). `sema/kabuk.json` [Caelestia kabuğunun](https://github.com/caelestia-dots/shell) (GPL-3.0) kaynağından, `sema/hypr.json` `python-hyprland-schema` paketinden (MIT, © 2026 Ivo Šmerek) üretildi. HyprPadros bu projelerden bağımsızdır.
