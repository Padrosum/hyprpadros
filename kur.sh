#!/usr/bin/env bash
# HyprPadros'u bu kullanıcı için kurar: ./kur.sh   (kaldırmak için: ./kur.sh kaldir)
set -euo pipefail
kok="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
veri="${XDG_DATA_HOME:-$HOME/.local/share}"
ad=uk.padrosum.HyprPadros
komut="$HOME/.local/bin/hyprpadros"
masaustu="$veri/applications/$ad.desktop"
simge="$veri/icons/hicolor/scalable/apps/$ad.svg"

if [ "${1:-}" = kaldir ]; then
    rm -f "$komut" "$masaustu" "$simge"
    echo "Kaldırıldı. Ayarlarınız ve yedekleriniz ($veri/hyprpadros) duruyor."
    exit
fi

command -v ruby >/dev/null || { echo "ruby gerekli: sudo pacman -S ruby" >&2; exit 1; }
command -v lua >/dev/null || { echo "lua gerekli: sudo pacman -S lua" >&2; exit 1; }
if ! ruby -e 'Gem::Specification.find_by_name("adwaita")' 2>/dev/null; then
    echo "adwaita gem'i kuruluyor..."
    gem install --user-install adwaita
fi
mkdir -p "$(dirname "$komut")" "$(dirname "$masaustu")" "$(dirname "$simge")"
ln -sfn "$kok/bin/hyprpadros" "$komut"
cp "$kok/veri/$ad.svg" "$simge"
cat > "$masaustu" <<EOF
[Desktop Entry]
Type=Application
Name=HyprPadros
GenericName=Hyprland ayarları
Comment=Hyprland ve Caelestia ayarları
Exec="$kok/bin/hyprpadros"
Icon=$ad
Terminal=false
Categories=Settings;DesktopSettings;
Keywords=ayarlar;settings;hyprland;caelestia;duvar kağıdı;ekran;kısayol;
StartupWMClass=$ad
EOF
echo "Kuruldu. Başlatıcıda “HyprPadros” diye aratın ya da uçbirimde hyprpadros yazın."
