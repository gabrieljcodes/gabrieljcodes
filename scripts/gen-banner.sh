#!/usr/bin/env bash
set -euo pipefail

# Generate 2560x640 Retina dark & light GitHub profile banners for gabrieljcodes
# Requires: resvg, magick (ImageMagick 7), JetBrainsMono Nerd Font (or DejaVu Sans Mono)

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SRC_ART="${1:-${ROOT_DIR}/assets/src/prism-drafting-dark.png}"
OUT_DARK="${ROOT_DIR}/assets/profile-banner-dark.png"
OUT_LIGHT="${ROOT_DIR}/assets/profile-banner-light.png"

if [ ! -f "$SRC_ART" ]; then
  echo "Error: source artwork not found at $SRC_ART" >&2
  exit 1
fi

TMP_DIR="$(mktemp -d)"
trap 'rm -rf "$TMP_DIR"' EXIT

# Typography constants (pixel-identical coordinates between dark & light)
EYEBROW="systems · graphics · self-hosted software"
TITLE="gabrieljcodes"
SUBTITLE="Building lean, GPU-native and system-level tools on Linux · Rio de Janeiro, BR"
SPECS="relais · telaio · DLSS-Studio · Rust · Go · AGPL-3.0"

# 1. Prepare right-side artwork crop/scale (same exact geometry for dark & light)
# Source is 1344x756 -> scale to x660 (1173x660) anchored east so prism, compass, protractor & beams frame cleanly
magick "$SRC_ART" -resize x660 -gravity east -crop 1173x640+0+0 +repage "$TMP_DIR/art-dark-raw.png"

# 2. Build dark right-side plate seamlessly fused to #09090B on its left edge
magick -size 2560x640 xc:"#09090B" \
  "$TMP_DIR/art-dark-raw.png" -gravity east -composite \
  "$TMP_DIR/base-dark.png"

# 3. Build light right-side plate WITHOUT inverting beam hues:
#    a) Crush dark background grain (<11% luminance) to pure black BEFORE negating,
#       so the inverted light paper background is spotless #F8F8F9 with crisp charcoal engraving
magick "$TMP_DIR/art-dark-raw.png" \
  -colorspace Gray \
  -level 12%,95% \
  -negate \
  -gamma 1.15 \
  +level-colors '#1C1C21,#F8F8F9' \
  "$TMP_DIR/art-light-grisaille.png"

#    b) Extract saturation masks: wide halo mask to clear inverted dark glow, crisp core mask for beams
magick "$TMP_DIR/art-dark-raw.png" \
  -colorspace HSB -channel G -separate +channel \
  -level 8%,42% \
  -blur 0x5 \
  "$TMP_DIR/beams-halo-mask.png"

magick "$TMP_DIR/art-dark-raw.png" \
  -colorspace HSB -channel G -separate +channel \
  -level 16%,68% \
  -blur 0x1.0 \
  "$TMP_DIR/beams-mask.png"

#    c) Lift the negated dark halos underneath the colored beams back toward light paper
#       so cobalt, emerald, and amber read as clean luminous refracted color (not muddy black)
magick "$TMP_DIR/art-light-grisaille.png" \
  \( -size 1173x640 xc:"#F8F8F9" "$TMP_DIR/beams-halo-mask.png" -alpha off -compose CopyOpacity -composite \) \
  -compose Over -composite \
  "$TMP_DIR/art-light-clean.png"

#    d) Extract pure vivid beam hues (preserving cobalt/emerald/amber) and deepen for light paper
magick "$TMP_DIR/art-dark-raw.png" \
  -modulate 78,175,100 \
  "$TMP_DIR/beams-mask.png" -alpha off -compose CopyOpacity -composite \
  "$TMP_DIR/beams-color-light.png"

#    e) Composite refracted beams cleanly over the grisaille plate with Multiply
magick "$TMP_DIR/art-light-clean.png" \
  "$TMP_DIR/beams-color-light.png" -compose Multiply -composite \
  \( "$TMP_DIR/beams-color-light.png" -channel A -evaluate multiply 0.65 +channel \) -compose Over -composite \
  -alpha off \
  "$TMP_DIR/art-light-raw.png"

magick -size 2560x640 xc:"#F8F8F9" \
  "$TMP_DIR/art-light-raw.png" -gravity east -composite \
  "$TMP_DIR/base-light.png"

# 4. Generate crisp vector SVG typography overlays (rendered via resvg)
cat > "$TMP_DIR/overlay-dark.svg" << EOF
<?xml version="1.0" encoding="UTF-8"?>
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 2560 640" width="2560" height="640" fill="none">
  <defs>
    <linearGradient id="blend-dark" x1="0%" y1="0%" x2="100%" y2="0%">
      <stop offset="0%" stop-color="#09090B" stop-opacity="1"/>
      <stop offset="53%" stop-color="#09090B" stop-opacity="1"/>
      <stop offset="61%" stop-color="#09090B" stop-opacity="0"/>
      <stop offset="100%" stop-color="#09090B" stop-opacity="0"/>
    </linearGradient>
  </defs>

  <rect x="0" y="0" width="2560" height="640" fill="url(#blend-dark)"/>

  <text x="108" y="154" font-family="JetBrainsMono Nerd Font, JetBrains Mono, DejaVu Sans Mono, monospace" font-size="28" font-weight="500" fill="#8A8A93" letter-spacing="1.6">${EYEBROW}</text>
  <text x="102" y="328" font-family="JetBrainsMono Nerd Font, JetBrains Mono, DejaVu Sans Mono, monospace" font-size="138" font-weight="700" fill="#F4F4F5" letter-spacing="-2.5">${TITLE}</text>
  <text x="108" y="424" font-family="JetBrainsMono Nerd Font, JetBrains Mono, DejaVu Sans Mono, monospace" font-size="27" font-weight="500" fill="#D4D4D8" letter-spacing="0.2">${SUBTITLE}</text>
  <text x="108" y="516" font-family="JetBrainsMono Nerd Font, JetBrains Mono, DejaVu Sans Mono, monospace" font-size="24" font-weight="500" fill="#8A8A93" letter-spacing="0.9">${SPECS}</text>
</svg>
EOF

cat > "$TMP_DIR/overlay-light.svg" << EOF
<?xml version="1.0" encoding="UTF-8"?>
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 2560 640" width="2560" height="640" fill="none">
  <defs>
    <linearGradient id="blend-light" x1="0%" y1="0%" x2="100%" y2="0%">
      <stop offset="0%" stop-color="#F8F8F9" stop-opacity="1"/>
      <stop offset="68%" stop-color="#F8F8F9" stop-opacity="1"/>
      <stop offset="74%" stop-color="#F8F8F9" stop-opacity="0"/>
      <stop offset="100%" stop-color="#F8F8F9" stop-opacity="0"/>
    </linearGradient>
  </defs>

  <rect x="0" y="0" width="2560" height="640" fill="url(#blend-light)"/>

  <text x="108" y="154" font-family="JetBrainsMono Nerd Font, JetBrains Mono, DejaVu Sans Mono, monospace" font-size="28" font-weight="500" fill="#71717A" letter-spacing="1.6">${EYEBROW}</text>
  <text x="102" y="328" font-family="JetBrainsMono Nerd Font, JetBrains Mono, DejaVu Sans Mono, monospace" font-size="138" font-weight="700" fill="#09090B" letter-spacing="-2.5">${TITLE}</text>
  <text x="108" y="424" font-family="JetBrainsMono Nerd Font, JetBrains Mono, DejaVu Sans Mono, monospace" font-size="27" font-weight="500" fill="#3F3F46" letter-spacing="0.2">${SUBTITLE}</text>
  <text x="108" y="516" font-family="JetBrainsMono Nerd Font, JetBrains Mono, DejaVu Sans Mono, monospace" font-size="24" font-weight="500" fill="#52525B" letter-spacing="0.9">${SPECS}</text>
</svg>
EOF

resvg "$TMP_DIR/overlay-dark.svg" "$TMP_DIR/overlay-dark.png"
resvg "$TMP_DIR/overlay-light.svg" "$TMP_DIR/overlay-light.png"

# 5. Final full-bleed 2560x640 sRGB opaque PNG24 outputs
magick "$TMP_DIR/base-dark.png" \
  "$TMP_DIR/overlay-dark.png" -gravity center -composite \
  -colorspace sRGB -alpha off -depth 8 PNG24:"$OUT_DARK"

magick "$TMP_DIR/base-light.png" \
  "$TMP_DIR/overlay-light.png" -gravity center -composite \
  -colorspace sRGB -alpha off -depth 8 PNG24:"$OUT_LIGHT"

magick identify -format "%f: %wx%h %[colorspace] channels=%[channels] opaque=%[opaque] size=%b\n" \
  "$OUT_DARK" "$OUT_LIGHT"
