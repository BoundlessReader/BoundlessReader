#!/bin/bash
# Reader macOS installer and updater
# Usage: bash <(curl -fsSL "https://raw.githubusercontent.com/BoundlessReader/BoundlessReader/main/install.sh")
#
# Downloads the latest release from github.com/BoundlessReader/BoundlessReader, checks it
# against the SHA-256 GitHub publishes for the file and replaces Boundless.app (the app bundle keeps its name).
#
# Flags: --demo (preview, changes nothing) --discord --no-anim --plain --help --version
# Env:   BOUNDLESS_INSTALL_DIR (default /Applications), NO_COLOR, BOUNDLESS_NO_ANIM
# Test hooks: BOUNDLESS_FAKE_UNAME=<uname -s output>, BOUNDLESS_FAKE_WSL=1
set -euo pipefail

INSTALLER_VERSION="2.1.0"
# The repo as GitHub names it now. It was BoundlessReader/Boundless until 2026-11-12: that name still answers, but the addresses
# GitHub sends for the files carry the new one.
REPO="BoundlessReader/BoundlessReader"
OLD_REPO="BoundlessReader/Boundless"
DISCORD_URL="https://discord.gg/BDbk4AYV72"
DISCORD_API="https://discord.com/api/v10/invites/BDbk4AYV72?with_counts=true"
INSTALL_DIR="${BOUNDLESS_INSTALL_DIR:-/Applications}"
DEMO="${BOUNDLESS_DEMO:-0}"
NO_ANIM="${BOUNDLESS_NO_ANIM:-0}"
DISCORD_ONLY=0
FORCE_PLAIN=0

usage() {
  cat <<'EOF'
Reader installer

Usage: bash install.sh [options]

  --demo       Preview the installer without downloading or changing anything
  --discord    Open the Reader Discord invite
  --no-anim    Skip the animations
  --plain      Plain text output, no colors
  --version    Show the installer version
  -h, --help   Show this help

Set BOUNDLESS_INSTALL_DIR to install somewhere other than /Applications.
EOF
}

for arg in "$@"; do
  case "$arg" in
    --demo) DEMO=1 ;;
    --discord) DISCORD_ONLY=1 ;;
    --no-anim) NO_ANIM=1 ;;
    --plain) FORCE_PLAIN=1 ;;
    --version) echo "Reader installer $INSTALLER_VERSION"; exit 0 ;;
    -h|--help) usage; exit 0 ;;
    *) usage >&2; exit 2 ;;
  esac
done

# ── platform ──────────────────────────────────────────────────────────────────
UNAME_S="${BOUNDLESS_FAKE_UNAME:-$(uname -s)}"
OS_KIND=mac
if [ "${BOUNDLESS_FAKE_WSL:-0}" = 1 ]; then
  OS_KIND=windows
else
  case "$UNAME_S" in
    Darwin) ;;
    MINGW*|MSYS*|CYGWIN*) OS_KIND=windows ;;
    Linux)
      if [ -n "${WSL_DISTRO_NAME:-}" ] || grep -qi microsoft /proc/version 2>/dev/null; then
        OS_KIND=windows
      else
        OS_KIND=other
      fi ;;
    *) OS_KIND=other ;;
  esac
fi

# ── terminal capabilities ─────────────────────────────────────────────────────
ESC=$'\033'
R="${ESC}[0m"

utf8_ok() {
  case "${LC_ALL:-${LC_CTYPE:-${LANG:-UTF-8}}}" in
    *[Uu][Tt][Ff]-8*|*[Uu][Tt][Ff]8*) return 0 ;;
    *) return 1 ;;
  esac
}

MODE=anim
if [ ! -t 1 ] || [ -n "${NO_COLOR:-}" ] || [ "${TERM:-dumb}" = dumb ] || [ "$FORCE_PLAIN" = 1 ] || ! utf8_ok; then
  MODE=plain
elif [ "$NO_ANIM" = 1 ]; then
  MODE=still
fi

ROWS=24; COLS=80; TIER=full
if [ "$MODE" != plain ]; then
  sz=$(stty size 2>/dev/null </dev/tty || stty size 2>/dev/null || true)
  ROWS=${sz%% *}; COLS=${sz##* }
  case "$ROWS$COLS" in ''|*[!0-9]*) ROWS=24; COLS=80 ;; esac
  [ "$ROWS" -gt 0 ] || ROWS=24
  [ "$COLS" -gt 0 ] || COLS=80
  if [ "$COLS" -ge 58 ] && [ "$ROWS" -ge 32 ]; then TIER=full
  elif [ "$COLS" -ge 58 ] && [ "$ROWS" -ge 23 ]; then TIER=mid
  elif [ "$COLS" -ge 40 ] && [ "$ROWS" -ge 17 ]; then TIER=compact
  else MODE=plain
  fi
fi

CT=16
case "${TERM:-}" in *256color*|*kitty*|*ghostty*|*alacritty*|*wezterm*|*direct*) CT=256 ;; esac
case "${TERM_PROGRAM:-}" in Apple_Terminal|iTerm.app|WezTerm|ghostty|vscode|Hyper) CT=256 ;; esac
case "${COLORTERM:-}" in truecolor|24bit) CT=true ;; esac
case "${TERM_PROGRAM:-}" in iTerm.app|WezTerm|ghostty|vscode|Hyper) CT=true ;; esac
case "${TERM:-}" in *kitty*|*ghostty*|*alacritty*|*wezterm*|*direct*) CT=true ;; esac

LINKS=0
case "${TERM_PROGRAM:-}" in iTerm.app|WezTerm|ghostty|vscode|Hyper) LINKS=1 ;; esac
case "${TERM:-}" in *kitty*|*ghostty*|*wezterm*) LINKS=1 ;; esac

HAVE_TTY=0
if [ -t 0 ] || { [ -r /dev/tty ] && { : </dev/tty; } 2>/dev/null; }; then HAVE_TTY=1; fi

# ── cleanup ───────────────────────────────────────────────────────────────────
TMP=""
JOB_PID=""
STTY_SAVE=""
CURSOR_HIDDEN=0
CLEANED=0

cleanup() {
  [ "$CLEANED" = 1 ] && return 0
  CLEANED=1
  if [ -n "$JOB_PID" ]; then kill "$JOB_PID" 2>/dev/null || true; fi
  if [ -n "$STTY_SAVE" ]; then stty "$STTY_SAVE" 2>/dev/null </dev/tty || true; fi
  if [ "$CURSOR_HIDDEN" = 1 ]; then printf '%s[?25h' "$ESC"; fi
  if [ "$MODE" != plain ]; then printf '%s' "$R"; fi
  if [ -n "$TMP" ]; then
    if [ -d "$TMP/dmg/Boundless.app" ]; then hdiutil detach "$TMP/dmg" -quiet 2>/dev/null || hdiutil detach "$TMP/dmg" -force -quiet 2>/dev/null || true; fi
    rm -rf "$TMP"
  fi
}
trap cleanup EXIT
trap 'cleanup; printf "\n"; echo "Cancelled."; exit 130' INT
trap 'cleanup; exit 143' TERM
trap 'cleanup; exit 129' HUP

# ── colors ────────────────────────────────────────────────────────────────────
Q=0; CS=""
q256() {
  local r=$1 g=$2 b=$3 ri gi bi cr cg cb av gv gl dc dg
  ri=$(( r < 48 ? 0 : r < 115 ? 1 : (r - 35) / 40 ))
  gi=$(( g < 48 ? 0 : g < 115 ? 1 : (g - 35) / 40 ))
  bi=$(( b < 48 ? 0 : b < 115 ? 1 : (b - 35) / 40 ))
  cr=$(( ri > 0 ? 55 + 40 * ri : 0 )); cg=$(( gi > 0 ? 55 + 40 * gi : 0 )); cb=$(( bi > 0 ? 55 + 40 * bi : 0 ))
  av=$(( (r + g + b) / 3 ))
  gv=$(( av < 8 ? 0 : av > 238 ? 23 : (av - 3) / 10 )); gl=$(( 8 + 10 * gv ))
  dc=$(( (r-cr)*(r-cr) + (g-cg)*(g-cg) + (b-cb)*(b-cb) ))
  dg=$(( (r-gl)*(r-gl) + (g-gl)*(g-gl) + (b-gl)*(b-gl) ))
  if [ "$dg" -lt "$dc" ]; then Q=$(( 232 + gv )); else Q=$(( 16 + 36 * ri + 6 * gi + bi )); fi
}

q16() { # plain 16-color: red, gold (yellow), light text, dim grey
  local r=$1 g=$2 b=$3
  if [ "$r" -gt 200 ] && [ "$g" -lt 130 ]; then Q=31
  elif [ "$r" -gt 120 ] && [ $(( r - b )) -gt 50 ]; then Q=33
  elif [ $(( r + g + b )) -gt 480 ]; then Q=39
  else Q=90
  fi
}

rgb_seq() { # kind(38|48) r g b -> CS
  case "$CT" in
    true) CS="${ESC}[$1;2;$2;$3;$4m" ;;
    256) q256 "$2" "$3" "$4"; CS="${ESC}[$1;5;${Q}m" ;;
    *) if [ "$1" = 38 ]; then q16 "$2" "$3" "$4"; CS="${ESC}[${Q}m"; else CS=""; fi ;;
  esac
}

GF=()
GM=0; GW=8; GC=12


grad_make() { # base count r g b r g b ...
  local base=$1 n=$2 i t seg f ns r g b
  shift 2
  local -a st
  st=("$@")
  ns=$(( ${#st[@]} / 3 ))
  for (( i = 0; i < n; i++ )); do
    t=$(( i * (ns - 1) * 256 / (n - 1) ))
    seg=$(( t / 256 )); [ "$seg" -lt $(( ns - 1 )) ] || seg=$(( ns - 2 ))
    f=$(( t - seg * 256 ))
    r=$(( (st[seg*3] * (256 - f) + st[(seg+1)*3] * f) / 256 ))
    g=$(( (st[seg*3+1] * (256 - f) + st[(seg+1)*3+1] * f) / 256 ))
    b=$(( (st[seg*3+2] * (256 - f) + st[(seg+1)*3+2] * f) / 256 ))
    rgb_seq 38 "$r" "$g" "$b"; GF[base+i]=$CS
  done
}

# ── plain output helpers ──────────────────────────────────────────────────────
STEP_N=0
STEP_TOTAL=5
say() { printf '%s\n' "$1"; }
plain_step() { STEP_N=$(( STEP_N + 1 )); printf '[%d/%d] %s\n' "$STEP_N" "$STEP_TOTAL" "$1"; }

# ── unsupported platforms ─────────────────────────────────────────────────────
# Rendered by the panel code further down; the plain text version is here.
plain_unsupported() {
  if [ "$OS_KIND" = windows ]; then
    say "Sorry, Windows is not compatible yet."
    say "It has been delayed, please wait slightly longer."
    say "Thanks."
    say ""
    say "Updates and news: $DISCORD_URL"
  else
    say "This installer is for macOS."
    say "Downloads for other platforms: https://github.com/$REPO/releases/latest"
    say ""
    say "Need a hand? $DISCORD_URL"
  fi
}

# ── JSON helpers (osascript is always there on a Mac) ─────────────────────────
asset_field() { # json suffix url|digest|size
  osascript -l JavaScript - "$1" "$2" "$3" <<'JS' 2>/dev/null || true
function run(argv) {
  var release = JSON.parse(argv[0]);
  var assets = release.assets || [];
  for (var i = 0; i < assets.length; i++) {
    var name = assets[i].name || "";
    if (name.slice(-argv[1].length) === argv[1]) {
      if (argv[2] === "digest") return assets[i].digest || "";
      if (argv[2] === "size") return String(assets[i].size || "");
      return assets[i].browser_download_url || "";
    }
  }
  return "";
}
JS
}

json_field() { # json key
  osascript -l JavaScript - "$1" "$2" <<'JS' 2>/dev/null || true
function run(argv) {
  var o = JSON.parse(argv[0]);
  var parts = argv[1].split(".");
  for (var i = 0; i < parts.length && o != null; i++) o = o[parts[i]];
  return o == null ? "" : String(o);
}
JS
}

# ── art ───────────────────────────────────────────────────────────────────────
# The R mark (16 x 16 pixels, two pixel rows per text row) and the READER wordmark
# (5 x 7 glyphs), as rows of half block codes (0 empty, 1 upper, 2 lower, 3 full).
HB=(" " "▀" "▄" "█")
MARKC=(); MARKR=(); MARKW=16
WORDC=(); WORDR=(); WORDW=0
blocks() { # codes -> BLK
  local s=$1 i
  BLK=""
  for (( i = 0; i < ${#s}; i++ )); do BLK+="${HB[${s:i:1}]}"; done
}
art_init() {
  local out kind row
  out=$(awk '
  BEGIN {
    split("############....|##############..|####......#####.|####.......####.|####.......####.|####......#####.|##############..|#############...|####.#####......|####..#####.....|####...#####....|####....#####...|####.....#####..|####......#####.|####.......#####|####........####", mk, "|")
    for (q = 0; q < 8; q++) {
      s = ""
      for (x = 1; x <= 16; x++) s = s ((substr(mk[2 * q + 1], x, 1) == "#") + 2 * (substr(mk[2 * q + 2], x, 1) == "#"))
      print "M " s
    }
    L["R"] = "####.|#...#|#...#|####.|#.#..|#..#.|#...#"
    L["E"] = "#####|#....|#....|####.|#....|#....|#####"
    L["A"] = ".###.|#...#|#...#|#####|#...#|#...#|#...#"
    L["D"] = "####.|#...#|#...#|#...#|#...#|#...#|####."
    word = "READER"
    for (row = 0; row < 8; row++) ln[row] = ""
    for (i = 1; i <= length(word); i++) {
      ch = substr(word, i, 1); split(L[ch], rr, "|"); w = length(rr[1])
      for (row = 0; row < 8; row++) {
        seg = ""
        if (row < 7) seg = rr[row + 1]; else for (j = 0; j < w; j++) seg = seg "."
        ln[row] = ln[row] seg (i < length(word) ? "." : "")
      }
    }
    for (k = 0; k < 4; k++) {
      s = ""
      for (x = 1; x <= length(ln[0]); x++) {
        top = (substr(ln[2 * k], x, 1) == "#") ? 1 : 0
        bot = (substr(ln[2 * k + 1], x, 1) == "#") ? 1 : 0
        s = s (top + 2 * bot)
      }
      print "W " s
    }
  }')
  while IFS=' ' read -r kind row; do
    blocks "$row"
    case "$kind" in
      M) MARKC[${#MARKC[@]}]=$row; MARKR[${#MARKR[@]}]=$BLK ;;
      W) WORDC[${#WORDC[@]}]=$row; WORDR[${#WORDR[@]}]=$BLK ;;
    esac
  done <<EOF2
$out
EOF2
  WORDW=${#WORDC[0]}
}

SINT=()
tables_init() {
  SINT=($(awk 'BEGIN{for(i=0;i<256;i++) printf "%d ", 127*sin(i*6.283185307/256)}'))
}

# ── layout and palette ────────────────────────────────────────────────────────
INNER=66; MARG=""; NPANEL=28; NL=31; DW=37
STAGE_NAME=("Check for updates" "Download" "Verify checksum" "Install" "All set")
ST=(pending pending pending pending pending)
STD=("" "" "" "" "")
C_DIM=""; C_TXT=""; C_BODY=""; C_GOLD=""; C_GOLDB=""; C_GOLDD=""; C_RULE=""; C_ERR=""; C_SELBG=""; C_INK=""

layout_init() {
  local m
  case "$TIER" in
    full) INNER=$(( COLS - 4 )); [ "$INNER" -le 72 ] || INNER=72; NPANEL=28 ;;
    mid) INNER=$(( COLS - 4 )); [ "$INNER" -le 72 ] || INNER=72; NPANEL=19 ;;
    *) INNER=$(( COLS - 4 )); [ "$INNER" -le 48 ] || INNER=48; NPANEL=12 ;;
  esac
  DW=$(( INNER - 29 ))
  m=$(( (COLS - INNER) / 2 )); [ "$m" -ge 0 ] || m=0
  printf -v MARG '%*s' "$m" ''
  NL=$(( 1 + NPANEL + 2 ))
}

# Mint: bone text, dim grey, gold accent, hairline grey rules
palette_init() {
  rgb_seq 38 141 138 130; C_DIM=$CS
  rgb_seq 38 236 231 219; C_TXT=$CS
  rgb_seq 38 183 179 169; C_BODY=$CS
  rgb_seq 38 217 178 90;  C_GOLD=$CS
  rgb_seq 38 243 216 145; C_GOLDB=$CS
  rgb_seq 38 140 114 58;  C_GOLDD=$CS
  rgb_seq 38 58 57 53;    C_RULE=$CS
  rgb_seq 38 226 115 90;  C_ERR=$CS
  rgb_seq 48 217 178 90;  C_SELBG=$CS
  rgb_seq 38 11 11 12;    C_INK=$CS
  if [ "$CT" = 16 ]; then C_SELBG="${ESC}[43m"; C_INK="${ESC}[30m"; fi
  grad_make $GM 8 243 216 145  217 178 90  168 130 58
  grad_make $GW 4 243 216 145  217 178 90  168 130 58
  grad_make $GC 6 243 216 145  217 178 90  168 130 58
}

# ── frame state ───────────────────────────────────────────────────────────────
T=0            # frame counter
TV=0           # visual time (0 when animations are off)
SCREEN=progress
PCT=0          # progress fill, 0-100
AMP_AUTO=1     # 1 while work of unknown length runs (the bar sweeps)
STATUS=""
STATUS_R=""
FOOT1=""
FOOT2=""
MSG=()         # message screen body: "kind|text"
SEL=-1
MENU=()
PULSE=0
INTRO_END=0
LINES_OUT=()
FIRST_DRAW=1

clamp() { # value lo hi -> echoes via CL
  CL=$1
  [ "$CL" -ge "$2" ] || CL=$2
  [ "$CL" -le "$3" ] || CL=$3
}

LB=""; LWID=0; SPC=""
lp() { LB+="$1"; LWID=$(( LWID + $2 )); }
lsp() { if [ "$1" -gt 0 ]; then printf -v SPC '%*s' "$1" ''; LB+="$SPC"; LWID=$(( LWID + $1 )); fi; }

CURBG=""
start_row() { # row
  LB="${MARG}"
  LWID=0
}
end_row() { # row
  lsp $(( INNER - LWID ))
  LB+="${R}${ESC}[K"
  LINES_OUT[$1+1]=$LB
}

hair() { # n -> SPC holds n hairline characters
  printf -v SPC '%*s' "$1" ''
  SPC=${SPC// /─}
}

rule_row() { # row
  hair "$INNER"
  LINES_OUT[$1+1]="${MARG}${C_RULE}${SPC}${R}${ESC}[K"
}

# ── header art ────────────────────────────────────────────────────────────────
art_row() { # codes blocks colour reveal
  local w=${#1} n=$4
  [ "$n" -le "$w" ] || n=$w
  [ "$n" -ge 0 ] || n=0
  if [ "$n" -ge "$w" ]; then
    lp "${3}${2}" "$w"
  else
    blocks "${1:0:n}"
    lp "${3}${BLK}" "$n"
    lsp $(( w - n ))
  fi
}

row_mark() { # 0-7
  local rev=$(( (TV - 3) * 2 ))
  [ "$MODE" = anim ] || rev=99
  lsp $(( (INNER - MARKW) / 2 ))
  art_row "${MARKC[$1]}" "${MARKR[$1]}" "${GF[GM+$1]}" "$rev"
}

row_word() { # 0-3
  local rev=$(( (TV - 10) * 3 ))
  [ "$MODE" = anim ] || rev=99
  lsp $(( (INNER - WORDW) / 2 ))
  art_row "${WORDC[$1]}" "${WORDR[$1]}" "${GF[GW+$1]}" "$rev"
}

row_title_compact() {
  local i word="READER"
  lsp $(( (INNER - 11) / 2 ))
  for (( i = 0; i < 6; i++ )); do
    lp "${GF[GC+i]}${ESC}[1m${word:i:1}${R}" 1
    [ "$i" -ge 5 ] || lsp 1
  done
}

# a hairline with a spaced caps eyebrow in the middle
row_eyebrow() {
  local lab=" I N S T A L L E R " side rest
  side=$(( (INNER - ${#lab}) / 2 )); rest=$(( INNER - side - ${#lab} ))
  hair "$side"; lp "${C_RULE}${SPC}" "$side"
  lp "${C_DIM}${lab}" "${#lab}"
  hair "$rest"; lp "${C_RULE}${SPC}" "$rest"
}

# ── rows ──────────────────────────────────────────────────────────────────────
SPIN=("◐" "◓" "◑" "◒")
row_stage() { # idx
  local i=$1 nw dw name detail icon namec
  nw=18
  dw=$DW
  name=${STAGE_NAME[i]}; detail=${STD[i]}
  [ "${#name}" -le "$nw" ] || name=${name:0:nw}
  [ "${#detail}" -le "$dw" ] || detail=${detail:0:dw}
  case "${ST[i]}" in
    done) icon="${C_GOLD}✓"; namec="${C_BODY}" ;;
    active)
      if [ "$MODE" = anim ]; then icon="${C_GOLD}${SPIN[(TV / 2) % 4]}"; else icon="${C_GOLD}●"; fi
      namec="${C_TXT}${ESC}[1m" ;;
    error) icon="${C_ERR}✗"; namec="${C_ERR}" ;;
    *) icon="${C_DIM}○"; namec="${C_DIM}" ;;
  esac
  lsp 3; lp "${icon}${R}  " 3
  lp "${namec}${name}${R}" "${#name}"
  lsp $(( nw - ${#name} ))
  lsp 2
  lp "${C_DIM}${detail}${R}" "${#detail}"
}

# the progress line: gold on a dim hairline track; a soft gold sweep while the length is unknown
row_bar() {
  local bw=$(( INNER - 6 )) i filled pos d out="" gold=$C_GOLD
  [ "$PULSE" = 0 ] || gold=$C_GOLDB
  lsp 3
  if [ "$AMP_AUTO" = 1 ] && [ "${ST[1]}" != active ]; then
    pos=$(( bw / 2 ))
    [ "$MODE" != anim ] || pos=$(( (TV * 8 / 10) % (bw + 16) - 8 ))
    for (( i = 0; i < bw; i++ )); do
      d=$(( i - pos )); [ "$d" -ge 0 ] || d=$(( -d ))
      if [ "$d" -lt 3 ]; then out+="${gold}━"
      elif [ "$d" -lt 6 ]; then out+="${C_GOLDD}━"
      else out+="${C_RULE}─"
      fi
    done
  else
    filled=$(( bw * PCT / 100 ))
    for (( i = 0; i < bw; i++ )); do
      if [ "$i" -lt "$filled" ]; then out+="${gold}━"; else out+="${C_RULE}─"; fi
    done
  fi
  lp "${out}${R}" "$bw"
}

row_status() {
  local left=$STATUS right=$STATUS_R col=$C_TXT
  [ "${ST[4]}" != done ] || col=$C_GOLD
  lsp 3
  lp "${col}${ESC}[1m${left}${R}" "${#left}"
  lsp $(( INNER - LWID - ${#right} - 3 ))
  lp "${C_DIM}${right}${R}" "${#right}"
}

row_msg() { # index of message line
  local line=${MSG[$1]:-|} kind text w pad col
  kind=${line%%|*}; text=${line#*|}
  w=${#text}
  case "$kind" in
    title) col="${C_TXT}${ESC}[1m" ;;
    big)  col="${C_TXT}${ESC}[1m" ;;
    dim)  col="${C_DIM}" ;;
    link) col="${C_GOLD}${ESC}[4m" ;;
    err)  col="${C_ERR}${ESC}[1m" ;;
    grad) col="${C_GOLD}" ;;
    *)    col="${C_TXT}" ;;
  esac
  [ "$kind" != live ] || w=$(( w + 2 ))
  [ "$w" -le $(( INNER - 4 )) ] || { text=${text:0:INNER-4}; w=${#text}; }
  pad=$(( (INNER - w) / 2 )); lsp "$pad"
  if [ "$kind" = live ]; then
    lp "${C_GOLD}●${R} ${C_TXT}${text}${R}" "$w"
  elif [ "$kind" = link ] && [ "$LINKS" = 1 ]; then
    lp "${ESC}]8;;${text}${ESC}\\${col}${text}${R}${ESC}]8;;${ESC}\\" "$w"
  else
    lp "${col}${text}${R}" "$w"
  fi
}

# ── compose a frame ───────────────────────────────────────────────────────────
KIND=(); BODY_START=0; BODY_END=0
kinds_init() {
  case "$TIER" in
    full) KIND=(top blank m0 m1 m2 m3 m4 m5 m6 m7 blank h0 h1 h2 h3 blank eye blank s0 s1 s2 s3 s4 blank status bar blank bottom); BODY_START=18; BODY_END=25 ;;
    mid) KIND=(top blank h0 h1 h2 h3 blank eye blank s0 s1 s2 s3 s4 blank status bar blank bottom); BODY_START=9; BODY_END=16 ;;
    *) KIND=(top title blank s0 s1 s2 s3 s4 blank status bar bottom); BODY_START=3; BODY_END=10 ;;
  esac
}

compose() {
  local r kind mi nmsg off
  LINES_OUT[0]="${ESC}[K"
  nmsg=${#MSG[@]}
  off=0
  if [ "$SCREEN" = message ]; then
    off=$(( (BODY_END - BODY_START + 1 - nmsg) / 2 )); [ "$off" -ge 0 ] || off=0
  fi
  for (( r = 0; r < NPANEL; r++ )); do
    kind=${KIND[r]}
    if [ "$kind" = top ] || [ "$kind" = bottom ]; then rule_row "$r"; continue; fi
    start_row "$r"
    if [ "$SCREEN" = message ] && [ "$r" -ge "$BODY_START" ] && [ "$r" -le "$BODY_END" ]; then
      mi=$(( r - BODY_START - off ))
      if [ "$mi" -ge 0 ] && [ "$mi" -lt "$nmsg" ]; then row_msg "$mi"; fi
    else
      case "$kind" in
        m0|m1|m2|m3|m4|m5|m6|m7) row_mark "${kind#m}" ;;
        h0|h1|h2|h3) row_word "${kind#h}" ;;
        eye) row_eyebrow ;;
        title) row_title_compact ;;
        s0|s1|s2|s3|s4) row_stage "${kind#s}" ;;
        bar) row_bar ;;
        status) row_status ;;
      esac
    fi
    end_row "$r"
  done
  LINES_OUT[NPANEL+1]="${MARG}${FOOT1}${R}${ESC}[K"
  LINES_OUT[NPANEL+2]="${MARG}${FOOT2}${R}${ESC}[K"
}

draw() {
  local i buf
  compose
  buf="${ESC}[?2026h"$'\r'"${ESC}[$(( NL - 1 ))A"
  for (( i = 0; i < NL; i++ )); do
    buf+="${LINES_OUT[i]}"
    if [ "$i" -lt $(( NL - 1 )) ]; then buf+=$'\n'; fi
  done
  buf+="${ESC}[?2026l"
  printf '%s' "$buf"
}

ui_begin() {
  local i
  printf '%s[?25l' "$ESC"; CURSOR_HIDDEN=1
  for (( i = 1; i < NL; i++ )); do printf '\n'; done
}

ui_end() {
  printf '\n'
  printf '%s[?25h' "$ESC"; CURSOR_HIDDEN=0
}

ui_init() {
  layout_init
  kinds_init
  palette_init
  art_init
  tables_init
  FOOT1=""; FOOT2=""
}

foot() { # line text color
  local pad
  pad=$(( (INNER - ${#2}) / 2 )); [ "$pad" -ge 0 ] || pad=0
  printf -v SPC '%*s' "$pad" ''
  if [ "$1" = 1 ]; then FOOT1="${SPC}${3}${2}"; else FOOT2="${SPC}${3}${2}"; fi
}

# ── engine ────────────────────────────────────────────────────────────────────
JOB_RC=0; MIN_T=0; SIM_DONE=1; SIM_END=0; INTRO_FRAMES=40

tick() {
  T=$(( T + 1 ))
  if [ "$MODE" = anim ]; then
    TV=$T
    fi
}

nap() { if [ "$MODE" = anim ]; then sleep 0.04; else sleep 0.3; fi; }

job_alive() {
  if [ -n "$JOB_PID" ]; then kill -0 "$JOB_PID" 2>/dev/null; else [ "$SIM_DONE" = 0 ]; fi
}

sim_start() { SIM_DONE=0; SIM_END=$(( T + $1 )); }
sim_hook() { if [ "$T" -ge "$SIM_END" ]; then SIM_DONE=1; fi; }
noop_hook() { :; }

await() { # [hook]
  local hook=${1:-noop_hook}
  JOB_RC=0
  if [ "$MODE" = plain ]; then
    if [ -n "$JOB_PID" ]; then wait "$JOB_PID" 2>/dev/null || JOB_RC=$?; JOB_PID=""; else sleep 0.2; fi
    return 0
  fi
  while job_alive || [ "$T" -lt "$MIN_T" ]; do
    "$hook"
    tick; draw; nap
  done
  if [ -n "$JOB_PID" ]; then wait "$JOB_PID" 2>/dev/null || JOB_RC=$?; JOB_PID=""; fi
  "$hook"
  tick; draw
}

st_set() { # idx state detail
  ST[$1]=$2; STD[$1]=${3:-}
  if [ "$MODE" = plain ] && [ "$2" = active ]; then plain_step "${STAGE_NAME[$1]}"; fi
}

mb() { # bytes -> MBS like 18.4
  local t=$(( $1 * 10 / 1048576 ))
  MBS="$(( t / 10 )).$(( t % 10 ))"
}

# ── Discord ───────────────────────────────────────────────────────────────────
D_MEM=""; D_ON=""; D_NAME="Reader"

discord_fetch_job() {
  trap - EXIT INT TERM HUP
  curl -fsS -m 4 "$DISCORD_API" -o "$TMP/discord.json" 2>/dev/null
}

open_url() { # url
  [ "$DEMO" = 1 ] && return 0
  open "$1" >/dev/null 2>&1 || true
}

discord_screen() {
  local json n i shown_m shown_o steps
  [ -n "$TMP" ] || TMP=$(mktemp -d)
  if [ "$MODE" = plain ]; then
    say "Join the Reader Discord: $DISCORD_URL"
    open_url "$DISCORD_URL"
    return 0
  fi
  local keep_screen=$SCREEN keep_foot1=$FOOT1 keep_foot2=$FOOT2
  SCREEN=message
  MSG=("title|Join the Reader Discord" "dim|Questions, bug reports, early builds and good company." "|" "grad|Checking who is around..." "|" "link|$DISCORD_URL" "|" "dim| ")
  foot 1 "" "$C_DIM"; foot 2 "" "$C_DIM"
  D_MEM=""; D_ON=""
  if [ "$DEMO" = 1 ]; then
    sim_start 30; D_MEM=33; D_ON=8
  else
    discord_fetch_job & JOB_PID=$!
  fi
  MIN_T=$(( T + 24 ))
  await sim_hook
  if [ "$DEMO" != 1 ] && [ "$JOB_RC" -eq 0 ] && [ -s "$TMP/discord.json" ]; then
    json=$(cat "$TMP/discord.json")
    D_MEM=$(json_field "$json" approximate_member_count)
    D_ON=$(json_field "$json" approximate_presence_count)
    n=$(json_field "$json" guild.name); [ -z "$n" ] || D_NAME=$n
  fi
  case "$D_MEM$D_ON" in ''|*[!0-9]*) D_MEM=""; D_ON="" ;; esac
  if [ -n "$D_MEM" ]; then
    steps=20
    for (( i = 1; i <= steps; i++ )); do
      shown_m=$(( D_MEM * i / steps )); shown_o=$(( D_ON * i / steps ))
      MSG[3]="live|${shown_m} members     ${shown_o} online now"
      tick; draw; nap
    done
    MSG[3]="live|${D_MEM} members     ${D_ON} online now"
  else
    MSG[3]="grad|Come say hi."
  fi
  if [ "$DEMO" = 1 ]; then MSG[7]="dim|Demo mode: not opening your browser."; else MSG[7]="dim|Opening the invite in your browser..."; fi
  tick; draw
  open_url "$DISCORD_URL"
  MIN_T=$(( T + 30 )); SIM_DONE=1
  await
  if [ "${DISCORD_STANDALONE:-0}" = 1 ]; then
    foot 1 "See you there" "$C_BODY"; foot 2 "" "$C_DIM"; tick; draw
    return 0
  fi
  SCREEN=$keep_screen; FOOT1=$keep_foot1; FOOT2=$keep_foot2; MSG=()
}

# ── keyboard ──────────────────────────────────────────────────────────────────
KEY=""
getkey() { # 0.1 s poll; sets KEY to a letter, ENTER, UP, DOWN, LEFT, RIGHT, ESC or ""
  local c r1 r2
  KEY=""
  c=$(dd bs=1 count=1 2>/dev/null </dev/tty || true)
  [ -n "$c" ] || return 0
  case "$c" in
    $'\r') KEY=ENTER ;;
    $'\t') KEY=RIGHT ;;
    $'\033')
      r1=$(dd bs=1 count=1 2>/dev/null </dev/tty || true)
      if [ "$r1" = "[" ]; then
        r2=$(dd bs=1 count=1 2>/dev/null </dev/tty || true)
        case "$r2" in A) KEY=UP ;; B) KEY=DOWN ;; C) KEY=RIGHT ;; D) KEY=LEFT ;; *) KEY=ESC ;; esac
      else
        KEY=ESC
      fi ;;
    *) KEY=$c ;;
  esac
}

keys_on() {
  [ "$HAVE_TTY" = 1 ] || return 1
  STTY_SAVE=$(stty -g 2>/dev/null </dev/tty || true)
  [ -n "$STTY_SAVE" ] || return 1
  stty -icanon -echo -icrnl min 0 time 1 2>/dev/null </dev/tty || { STTY_SAVE=""; return 1; }
}
keys_off() {
  if [ -n "$STTY_SAVE" ]; then stty "$STTY_SAVE" 2>/dev/null </dev/tty || true; STTY_SAVE=""; fi
}

lower_of() { case "$1" in L) LK=l ;; D) LK=d ;; N) LK=n ;; Q) LK=q ;; R) LK=r ;; *) LK=$1 ;; esac; }

menu_footer() { # sel
  local i item sel=$1 line="" w=0 pad key label pre post
  for (( i = 0; i < ${#MENU[@]}; i++ )); do
    item=${MENU[i]}; key=${item%%|*}; label=${item#*|}
    lower_of "$key"
    pre=${label%%[$key$LK]*}; post=${label#"$pre"?}
    if [ "$i" -eq "$sel" ]; then
      line+="${C_SELBG}${C_INK}${ESC}[1m  ${pre}${ESC}[4m${label:${#pre}:1}${ESC}[24m${post}  ${R}"
    else
      line+="${C_BODY}  ${pre}${C_GOLD}${ESC}[4m${label:${#pre}:1}${R}${C_BODY}${post}  ${R}"
    fi
    line+=" "
    w=$(( w + ${#label} + 5 ))
  done
  pad=$(( (INNER - w) / 2 )); [ "$pad" -ge 0 ] || pad=0
  printf -v SPC '%*s' "$pad" ''
  FOOT1="${SPC}${line}"
}

# the chosen item's key ends up in CHOICE
menu_loop() {
  local sel=0 n=${#MENU[@]} i k
  CHOICE=""
  foot 2 "Arrow keys and Enter, or press a letter" "$C_DIM"
  if ! keys_on; then CHOICE=Q; return 0; fi
  while :; do
    menu_footer "$sel"
    tick; draw
    getkey
    case "$KEY" in
      ENTER) CHOICE=${MENU[sel]%%|*}; break ;;
      LEFT|UP) sel=$(( (sel + n - 1) % n )) ;;
      RIGHT|DOWN) sel=$(( (sel + 1) % n )) ;;
      ESC) CHOICE=Q; break ;;
      "") ;;
      *)
        k=$(printf '%s' "$KEY" | tr '[:lower:]' '[:upper:]')
        for (( i = 0; i < n; i++ )); do
          if [ "${MENU[i]%%|*}" = "$k" ]; then CHOICE=$k; break 2; fi
        done ;;
    esac
  done
  keys_off
}

any_key() { # waits for a key; returns it in KEY (empty on timeout of ~30 s)
  local i
  KEY=""
  if ! keys_on; then return 0; fi
  for (( i = 0; i < 300; i++ )); do
    tick; draw
    getkey
    [ -z "$KEY" ] || break
  done
  keys_off
}

# ── message screens ───────────────────────────────────────────────────────────
screen_in() { # run the short intro for message screens
  ui_init
  ui_begin
  SCREEN=message
  PCT=100
  MIN_T=$(( T + INTRO_FRAMES ))
  [ "$MODE" = anim ] || MIN_T=$T
  SIM_DONE=1
  await
}

show_unsupported() {
  if [ "$MODE" = plain ]; then plain_unsupported; return 0; fi
  if [ "$OS_KIND" = windows ]; then
    MSG=("big|Sorry, Windows is not compatible yet." "|" "text|It has been delayed, please wait slightly longer." "text|Thanks." "|" "dim|Updates and news land on the Discord:" "link|$DISCORD_URL")
  else
    MSG=("big|This installer is for macOS." "|" "text|Downloads for other platforms are on GitHub:" "link|https://github.com/$REPO/releases/latest" "|" "dim|Need a hand? Join the Discord:" "link|$DISCORD_URL")
  fi
  screen_in
  if [ "$HAVE_TTY" = 1 ]; then
    foot 1 "Press D to join the Discord, or any other key to close" "$C_BODY"
    foot 2 "" "$C_DIM"
    any_key
    case "$KEY" in d|D) discord_screen ;; esac
  else
    foot 1 "" "$C_DIM"
  fi
  ui_end
}

fatal() { # message
  local msg=$1 i
  if [ "$MODE" = plain ]; then
    printf 'Error: %s\n' "$msg" >&2
    printf 'Need a hand? Join the Discord: %s\n' "$DISCORD_URL" >&2
    exit 1
  fi
  for (( i = 0; i < 5; i++ )); do
    if [ "${ST[i]}" = active ]; then ST[i]=error; fi
  done
  STATUS=$msg; STATUS_R=""
  SCREEN=message
  MSG=("err|Installation stopped" "|" "text|$msg" "|" "dim|Nothing was left half installed." "|" "dim|Need a hand? Join the Discord:" "link|$DISCORD_URL")
  AMP_AUTO=0
  tick; draw
  if [ "$HAVE_TTY" = 1 ]; then
    foot 1 "Press D to join the Discord, or any other key to close" "$C_BODY"
    any_key
    case "$KEY" in d|D) discord_screen ;; esac
  fi
  ui_end
  exit 1
}

# ── install flow ──────────────────────────────────────────────────────────────
APP=""; LATEST=""; INSTALLED_VER=""; IS_UPDATE=0; DL_URL=""; DIGEST=""; TOTAL=0; DMG=""; SUDO=""
LAST_S=0; LAST_SZ=0; SPEED=0; DL_T0=0; DL_TICKS=105; INST_T0=0; ETA="--:--"
RELEASE_JSON=""; CHOICE=""

fmt_eta() { # seconds -> ETA
  if [ "$1" -lt 0 ] || [ "$1" -gt 5999 ]; then ETA="--:--"; return 0; fi
  printf -v ETA '%d:%02d' $(( $1 / 60 )) $(( $1 % 60 ))
}

dl_text() { # size
  local cur tot spd
  mb "$1"; cur=$MBS; mb "$TOTAL"; tot=$MBS; mb "$SPEED"; spd=$MBS
  if [ "$DW" -ge 36 ]; then STD[1]="${cur} of ${tot} MB   ${spd} MB/s   ETA ${ETA}"
  elif [ "$DW" -ge 22 ]; then STD[1]="${cur}/${tot} MB  ${spd} MB/s"
  else STD[1]="${spd} MB/s"
  fi
  STATUS_R="${PCT}%"
}

dl_hook_real() {
  local size
  [ $(( T % 5 )) -eq 0 ] || return 0
  size=$(stat -f %z "$DMG" 2>/dev/null || echo 0)
  PCT=$(( size * 100 / TOTAL )); clamp "$PCT" 0 100; PCT=$CL
  if [ "$SECONDS" -ne "$LAST_S" ]; then
    SPEED=$(( (size - LAST_SZ) / (SECONDS - LAST_S) ))
    LAST_S=$SECONDS; LAST_SZ=$size
  fi
  if [ "$SPEED" -gt 0 ]; then fmt_eta $(( (TOTAL - size) / SPEED )); else ETA="--:--"; fi
  dl_text "$size"
}

dl_hook_demo() {
  local dt=$(( T - DL_T0 )) size
  PCT=$(( dt * 100 / DL_TICKS )); clamp "$PCT" 0 100; PCT=$CL
  size=$(( TOTAL / 100 * PCT ))
  SPEED=$(( 6300000 + SINT[(T * 5) & 255] * 9000 ))
  fmt_eta $(( (TOTAL - size) / SPEED ))
  dl_text "$size"
  if [ "$PCT" -ge 100 ]; then SIM_DONE=1; fi
}

inst_hook_real() {
  local line
  [ $(( T % 5 )) -eq 0 ] || return 0
  if [ -r "$TMP/inst.stage" ]; then IFS= read -r line < "$TMP/inst.stage" || line=""; [ -z "$line" ] || STD[3]=$line; fi
}

inst_hook_demo() {
  local dt=$(( T - INST_T0 ))
  if [ "$dt" -lt 10 ]; then STD[3]="Quitting Reader"
  elif [ "$dt" -lt 20 ]; then STD[3]="Opening disk image"
  elif [ "$dt" -lt 38 ]; then STD[3]="Copying the app"
  else STD[3]="Swapping in place"
  fi
  if [ "$dt" -ge 46 ]; then SIM_DONE=1; fi
}

check_job() {
  trap - EXIT INT TERM HUP
  curl -sS -m 20 -H "Accept: application/vnd.github+json" -o "$TMP/release.json" -w '%{http_code}' \
    "https://api.github.com/repos/$REPO/releases/latest" >"$TMP/check.code" 2>"$TMP/check.err" || true
}

download_job() {
  trap - EXIT INT TERM HUP
  curl -fsSL --connect-timeout 15 --speed-limit 1024 --speed-time 30 --retry 2 -o "$DMG" "$DL_URL" 2>"$TMP/dl.err"
}

verify_job() {
  trap - EXIT INT TERM HUP
  shasum -a 256 "$DMG" 2>/dev/null | awk '{print $1}' >"$TMP/sha"
}

install_job() {
  trap - EXIT INT TERM HUP
  local stage="$TMP/inst.stage" staged="$INSTALL_DIR/.Boundless.app.new" _
  if [ "$INSTALL_DIR" = /Applications ] && pgrep -xq Boundless 2>/dev/null; then
    echo "Quitting Reader" >"$stage"
    osascript -e 'tell application "Boundless" to quit' >/dev/null 2>&1 || true
    for _ in $(seq 1 25); do pgrep -xq Boundless || break; sleep 0.2; done
    pkill -x Boundless 2>/dev/null || true
  fi
  echo "Opening disk image" >"$stage"
  mkdir -p "$TMP/dmg"
  hdiutil attach "$DMG" -mountpoint "$TMP/dmg" -nobrowse -quiet >/dev/null 2>&1 || return 11
  [ -d "$TMP/dmg/Boundless.app" ] || return 12
  echo "Copying the app" >"$stage"
  $SUDO rm -rf "$staged"
  $SUDO ditto "$TMP/dmg/Boundless.app" "$staged" || { $SUDO rm -rf "$staged"; return 13; }
  echo "Swapping in place" >"$stage"
  $SUDO rm -rf "$APP"
  $SUDO mv "$staged" "$APP" || return 14
  hdiutil detach "$TMP/dmg" -quiet >/dev/null 2>&1 || true
  return 0
}

short_dir() {
  case "$INSTALL_DIR" in
    "$HOME"*) SHORT="~${INSTALL_DIR#"$HOME"}" ;;
    *) SHORT=$INSTALL_DIR ;;
  esac
}

stage_pause() { MIN_T=$(( T + ${1:-10} )); [ "$MODE" = anim ] || MIN_T=$T; }

stage_check() {
  local code arch_suffix size
  st_set 0 active "contacting GitHub"; STATUS="Checking for the latest version"; STATUS_R=""
  PCT=100; AMP_AUTO=1
  MIN_T=$INTRO_FRAMES; [ "$MODE" = anim ] || MIN_T=0
  if [ "$DEMO" = 1 ]; then
    sim_start 40
    LATEST=3.1.0; TOTAL=25400000; INSTALLED_VER=3.0.1; DIGEST="sha256:demo"; DL_URL="demo"
  else
    check_job & JOB_PID=$!
  fi
  await sim_hook
  if [ "$DEMO" != 1 ]; then
    code=$(cat "$TMP/check.code" 2>/dev/null || echo 000)
    case "$code" in
      200) ;;
      403|429) fatal "GitHub is limiting requests from this network. Wait a few minutes and run the installer again." ;;
      *) fatal "Could not reach GitHub. Check your internet connection and try again." ;;
    esac
    RELEASE_JSON=$(cat "$TMP/release.json")
    LATEST=$(json_field "$RELEASE_JSON" tag_name); LATEST=${LATEST#release-}; LATEST=${LATEST#v}
    [[ $LATEST =~ ^[0-9A-Za-z._-]+$ ]] || fatal "GitHub sent a release this installer does not understand."
    if [ "$(uname -m)" = arm64 ]; then arch_suffix="-macos-apple-silicon.dmg"; else arch_suffix="-macos-intel.dmg"; fi
    DL_URL=$(asset_field "$RELEASE_JSON" "$arch_suffix" url)
    DIGEST=$(asset_field "$RELEASE_JSON" "$arch_suffix" digest)
    size=$(asset_field "$RELEASE_JSON" "$arch_suffix" size)
    if [ -z "$DL_URL" ]; then
      DL_URL=$(asset_field "$RELEASE_JSON" "-macos.dmg" url)
      DIGEST=$(asset_field "$RELEASE_JSON" "-macos.dmg" digest)
      size=$(asset_field "$RELEASE_JSON" "-macos.dmg" size)
    fi
    [ -n "$DL_URL" ] || fatal "This release has no Mac download yet."
    [[ $DL_URL == https://github.com/$REPO/releases/download/* || $DL_URL == https://github.com/$OLD_REPO/releases/download/* ]] \
      || fatal "The release points somewhere unexpected, so nothing was downloaded."
    case "$size" in ''|*[!0-9]*|0) size=30000000 ;; esac
    TOTAL=$size
    INSTALLED_VER=$(defaults read "$APP/Contents/Info" CFBundleShortVersionString 2>/dev/null || echo "")
  fi
  IS_UPDATE=0
  if [ -d "$APP" ] || [ "$DEMO" = 1 ]; then
    if [ -n "$INSTALLED_VER" ] && [ "$INSTALLED_VER" != "$LATEST" ]; then IS_UPDATE=1; fi
  fi
  if [ "$IS_UPDATE" = 1 ]; then st_set 0 done "$INSTALLED_VER to $LATEST"; else st_set 0 done "Reader $LATEST"; fi
}

stage_download() {
  st_set 1 active "starting"; STATUS="Downloading Reader $LATEST"; STATUS_R="0%"
  PCT=0; SPEED=0; ETA="--:--"; AMP_AUTO=1
  if [ "$DEMO" = 1 ]; then
    DL_T0=$T; sim_start 99999
    MIN_T=$T
    await dl_hook_demo
  else
    DMG="$TMP/Boundless.dmg"; LAST_S=$SECONDS; LAST_SZ=0
    download_job & JOB_PID=$!
    MIN_T=$T
    await dl_hook_real
    if [ "$JOB_RC" -ne 0 ] || [ ! -s "$DMG" ]; then fatal "The download did not finish. Check your connection and try again."; fi
  fi
  PCT=100; mb "$TOTAL"; st_set 1 done "$MBS MB"; STATUS_R="100%"
}

stage_verify() {
  local got want
  st_set 2 active "SHA-256"; STATUS="Verifying the download"; STATUS_R=""
  PCT=100; AMP_AUTO=1
  stage_pause 14
  if [ "$DEMO" = 1 ]; then
    sim_start 24
    await sim_hook
    st_set 2 done "Checksum matches"
    return 0
  fi
  verify_job & JOB_PID=$!
  await
  got=$(cat "$TMP/sha" 2>/dev/null || echo "")
  if [[ $DIGEST =~ ^sha256:[0-9a-f]{64}$ ]]; then
    want=${DIGEST#sha256:}
    [ "$got" = "$want" ] || fatal "The download does not match its published checksum, so nothing was installed."
    st_set 2 done "Checksum matches"
  else
    st_set 2 done "No checksum published"
  fi
}

stage_install() {
  st_set 3 active "starting"; STATUS="Installing Reader $LATEST"; STATUS_R=""
  PCT=100; AMP_AUTO=1
  stage_pause 12
  if [ "$DEMO" = 1 ]; then
    INST_T0=$T; sim_start 99999
    await inst_hook_demo
  else
    install_job & JOB_PID=$!
    await inst_hook_real
    case "$JOB_RC" in
      0) ;;
      11) fatal "Could not open the disk image." ;;
      12) fatal "The disk image does not contain Boundless.app." ;;
      13) fatal "Could not copy Reader to $INSTALL_DIR." ;;
      *) fatal "Could not move Reader into place in $INSTALL_DIR." ;;
    esac
  fi
  short_dir; st_set 3 done "$SHORT"
  if [ "$DEMO" = 1 ]; then st_set 3 done "Demo only"; fi
}

finale() {
  local i
  st_set 4 done "Ready to read"
  if [ "$DEMO" = 1 ]; then STATUS="Demo complete, nothing was installed"
  elif [ "$IS_UPDATE" = 1 ]; then STATUS="Updated to Reader $LATEST"
  else STATUS="Reader $LATEST is installed"
  fi
  STATUS_R=""; PCT=100; AMP_AUTO=0
  if [ "$MODE" = plain ]; then return 0; fi
  if [ "$MODE" != anim ]; then tick; draw; return 0; fi
  for (( i = 0; i < 24; i++ )); do
    if [ "$i" -ge 4 ] && [ "$i" -lt 14 ]; then PULSE=1; else PULSE=0; fi
    tick; draw; nap
  done
  PULSE=0
}

reset_stages() {
  local i
  for (( i = 0; i < 5; i++ )); do ST[i]=pending; STD[i]=""; done
}

post_menu() { # reinstall allowed?
  local can_launch=0 can_reinstall=$1
  [ "$INSTALL_DIR" = /Applications ] && [ "$DEMO" != 1 ] && can_launch=1
  while :; do
    MENU=()
    if [ "$can_launch" = 1 ]; then MENU[${#MENU[@]}]="L|Launch Reader"; fi
    if [ "$can_reinstall" = 1 ]; then MENU[${#MENU[@]}]="R|Reinstall"; fi
    MENU[${#MENU[@]}]="D|Join the Discord"
    MENU[${#MENU[@]}]="N|What's new"
    MENU[${#MENU[@]}]="Q|Quit"
    menu_loop
    case "$CHOICE" in
      L) open "$APP" >/dev/null 2>&1 || true; break ;;
      R) CHOICE=R; return 0 ;;
      D) discord_screen ;;
      N) open_url "https://github.com/$REPO/releases/tag/v$LATEST" ;;
      *) break ;;
    esac
  done
  CHOICE=""
  foot 1 "Open Reader anytime from Launchpad or Spotlight" "$C_BODY"
  foot 2 "Join the Discord: $DISCORD_URL" "$C_DIM"
  tick; draw
}

run_mac() {
  local osv
  case "$INSTALL_DIR" in ''|/) echo "Invalid install location." >&2; exit 1 ;; esac
  APP="$INSTALL_DIR/Boundless.app"
  if [ "$DEMO" != 1 ]; then
    osv=$(sw_vers -productVersion 2>/dev/null | cut -d. -f1 || echo 0)
    case "$osv" in ''|*[!0-9]*) osv=0 ;; esac
    if [ "$osv" -lt 12 ]; then echo "Reader requires macOS 12 or later." >&2; exit 1; fi
    mkdir -p "$INSTALL_DIR" 2>/dev/null || true
    if [ ! -w "$INSTALL_DIR" ]; then
      echo "Reader needs administrator access to install in $INSTALL_DIR."
      sudo -v || exit 1
      SUDO="sudo -n"
    fi
  fi
  TMP=$(mktemp -d)
  if [ "$MODE" != plain ]; then ui_init; ui_begin; fi
  stage_check
  if [ "$IS_UPDATE" = 0 ] && [ -n "$INSTALLED_VER" ] && [ "$DEMO" != 1 ]; then
    # already current: offer to launch or reinstall
    for i in 1 2 3; do st_set "$i" done "Already up to date"; done
    st_set 4 done "Ready to read"
    STATUS="Reader $LATEST is already installed"; STATUS_R=""; AMP_AUTO=0; PCT=100
    if [ "$MODE" = plain ]; then say "Reader $LATEST is already installed. Nothing to do."; return 0; fi
    tick; draw
    post_menu 1
    if [ "$CHOICE" = R ]; then reset_stages; st_set 0 done "Reader $LATEST"; AMP_AUTO=1; else ui_end; return 0; fi
  fi
  stage_download
  stage_verify
  stage_install
  finale
  if [ "$MODE" = plain ]; then
    if [ "$DEMO" = 1 ]; then say "Demo complete. Nothing was installed."; else say "Done. Reader $LATEST is installed in $INSTALL_DIR."; fi
    say "Join the Discord: $DISCORD_URL"
    return 0
  fi
  if [ "$HAVE_TTY" = 1 ]; then post_menu 0; else foot 1 "Open Reader anytime from Launchpad or Spotlight" "$C_BODY"; foot 2 "Join the Discord: $DISCORD_URL" "$C_DIM"; tick; draw; fi
  ui_end
}

# ── main ──────────────────────────────────────────────────────────────────────
if [ "$OS_KIND" != mac ]; then
  show_unsupported
  exit 1
fi

if [ "$DISCORD_ONLY" = 1 ]; then
  discord_screen_only() {
    if [ "$MODE" = plain ]; then discord_screen; return 0; fi
    screen_in
    DISCORD_STANDALONE=1
    discord_screen
    ui_end
  }
  discord_screen_only
  exit 0
fi

run_mac
exit 0
