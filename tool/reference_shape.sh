#!/bin/sh

if [ "$#" -lt 2 ]; then
  printf 'Usage: %s <font file> <text> [hb-shape options]\n' "$0" >&2
  exit 2
fi

if ! command -v hb-shape >/dev/null 2>&1; then
  printf 'hb-shape is required to read shaping references.\n' >&2
  exit 127
fi

font=$1
input=$2
shift 2
exec hb-shape --output-format=json --no-glyph-names "$@" -- "$font" "$input"
