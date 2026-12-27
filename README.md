# HyprPadros

Hyprland ve Caelestia kabuğu için Türkçe ayarlar uygulaması. Ruby, GTK 4 ve libadwaita ile yazıldı; renklerini Caelestia'nın o anki temasından alır.

```sh
./kur.sh            # bu kullanıcı için kurar
hyprpadros          # açar
hyprpadros --denetle
```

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
