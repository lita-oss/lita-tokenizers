#!/usr/bin/env bash
set -euo pipefail

: "${TARGET:?}" "${PYTHON_VERSION:?}" "${PYTHON_TAG:?}"
export PYO3_PYTHON="${PYO3_PYTHON:-$(command -v python)}"
export PYTHONNOUSERSITE=1
unset PYTHONHOME PYTHONPATH

# Compilation and linking require CPython, but no installed Python packages.
"$PYO3_PYTHON" - "$PYTHON_VERSION" "$PYTHON_TAG" <<'PY'
import sys
import sysconfig

version, tag = sys.argv[1:]
assert sys.implementation.name == "cpython"
assert f"{sys.version_info.major}.{sys.version_info.minor}" == version
assert f"cp{sys.version_info.major}{sys.version_info.minor}" == tag
assert not sysconfig.get_config_var("Py_GIL_DISABLED"), "Use GIL-enabled CPython"
assert sysconfig.get_config_var("Py_ENABLE_SHARED") or sysconfig.get_config_var("PYTHONFRAMEWORK"), "Shared CPython is required"
PY

cargo build --locked --target "$TARGET" -p lita-tokenizers-cli --profile release-minified
kytea_dir=$(cargo metadata --locked --format-version 1 --filter-platform "$TARGET" | "$PYO3_PYTHON" -c '
import json
import sys
from pathlib import Path

packages = json.load(sys.stdin)["packages"]
kytea, = (package for package in packages if package["name"] == "kytea-rs")
print(Path(kytea["manifest_path"]).parent)
')

package="lita-tokenizers-cli-$TARGET-$PYTHON_TAG"
target_dir="${CARGO_TARGET_DIR:-target}"
mkdir -p "$package/license/"{kytea,lita-tokenizers-cli,mecab}
cp "$target_dir/$TARGET/release-minified/lita-tokenizers-cli" "$package/"
cp LICENSE-APACHE LICENSE-MIT "$package/license/lita-tokenizers-cli/"
cp "$kytea_dir"/{LICENSE-APACHE,LICENSE-BSD} "$package/license/kytea/"
cp crates/mecab-sys/mecab-src/{COPYING,BSD} "$package/license/mecab/"
tar -czf "$package.tar.gz" "$package"
