#!/bin/bash
# SPDX-License-Identifier: MIT
# Build the Fluyt drumlogue units as ReDRUM relgunits: freestanding, Thumb,
# no imports, delivered as bin/redrum/<unit>.redrmunit.
#
# The same sources, tables and generated panels as build.sh. The difference is
# the relgunit profile: NOLIBC=1, M33 packaging, RELGUNIT_ARCH=m7 (Cortex-M7,
# the portable ARMv7E-M target), and the ReGINE SDK mounted for its nolibc
# runtime.
#
# Usage:
#   ./build-redrum.sh                 all nine
#   ./build-redrum.sh fluyt_drum_drumlogue
#
# Needs the ReGINE SDK checkout (REGINE_SDK_DIR) and the logue SDK container
# image.

set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$SCRIPT_DIR"

LOGUE_SDK_PATH="${LOGUE_SDK_PATH:-$HOME/Projects/logue/logue-sdk}"
PLATFORM_PATH="$LOGUE_SDK_PATH/platform"
CONTAINER_IMAGE="${CONTAINER_IMAGE:-ghcr.io/gbraad-logue/logue-sdk/dev-env:latest}"
REGINE_SDK_DIR="${REGINE_SDK_DIR:-$PWD/../regine-sdk}"

UNITS="fluyt_analog_drumlogue fluyt_trio_drumlogue fluyt_phase_drumlogue \
       fluyt_lofi_drumlogue fluyt_wheel_drumlogue fluyt_noise_drumlogue \
       fluyt_formant_drumlogue fluyt_drum_drumlogue fluyt_fm6_drumlogue"

if [ $# -gt 0 ]; then
    UNITS="$@"
fi

if [ ! -d "$PLATFORM_PATH/drumlogue" ]; then
    echo "Error: drumlogue platform not found at $PLATFORM_PATH/drumlogue" >&2
    exit 1
fi
if [ ! -f "$REGINE_SDK_DIR/nolibc/nolibc_alloc.c" ]; then
    echo "Error: ReGINE SDK nolibc not found at $REGINE_SDK_DIR/nolibc" >&2
    echo "       Set REGINE_SDK_DIR to the regine-sdk checkout." >&2
    exit 1
fi
if [ ! -f "$SCRIPT_DIR/shim/gen/felucca_tables.h" ]; then
    echo "Tables are missing; run ./build.sh once first." >&2
    exit 1
fi

mkdir -p bin/redrum

for unit in $UNITS; do
    [ -d "$unit" ] || { echo "Error: no such unit: $unit" >&2; exit 1; }

    echo "========================================"
    echo "Building $unit for redrum (Cortex-M7)"
    echo "========================================"

    chmod 777 "$unit" 2>/dev/null || true

    podman run --rm \
        -v "$PLATFORM_PATH:/workspace:rw" \
        -v "$SCRIPT_DIR/$unit:/workspace/drumlogue/$unit:rw" \
        -v "$SCRIPT_DIR:/fluyt:ro" \
        -v "$REGINE_SDK_DIR:/regine-sdk:ro" \
        -h logue-sdk \
        "$CONTAINER_IMAGE" \
        /app/cmd_entry bash -c "
            source /app/drumlogue/environment && \
            cd /workspace/drumlogue/$unit && \
            make m33 SHIM_PATH=/fluyt/shim FELUCCA_PATH=/fluyt/felucca \
                 NOLIBC_PATH=/regine-sdk/nolibc RELGUNIT_ARCH=m7
        "

    f=$(ls -t "$unit"/*.relgunit 2>/dev/null | head -n1)
    if [ -z "$f" ]; then
        echo "Error: no .relgunit was produced for $unit" >&2
        exit 1
    fi
    base=$(basename "$f" .relgunit)
    base=${base%_drumlogue}
    cp "$f" "bin/redrum/$base.redrmunit"
    echo "  -> bin/redrum/$base.redrmunit"
done

echo ""
echo "Redrum units in bin/redrum/:"
ls -lh bin/redrum/*.redrmunit
