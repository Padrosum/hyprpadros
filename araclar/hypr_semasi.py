#!/usr/bin/env python3
"""python-hyprland-schema paketinden Hyprland seçeneklerini çıkarır: python3 araclar/hypr_semasi.py > sema/hypr.json"""
import json
import hyprland_schema as h

print(json.dumps({"surum": h.HYPRLAND_VERSION, "ayarlar": {o.key: {k: v for k, v in {
    "tur": o.type, "varsayilan": o.default, "en_az": o.min, "en_cok": o.max,
    "secenekler": getattr(o, "enum_values", None)}.items() if v is not None} for o in h.OPTIONS}},
    indent=1, ensure_ascii=False, default=str))
