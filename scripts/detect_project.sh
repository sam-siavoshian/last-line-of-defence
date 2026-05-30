#!/usr/bin/env bash
# detect_project.sh: detect which last-line-of-defence playbooks apply to a project.
#
# Usage: detect_project.sh [path]   (defaults to current directory)
#
# Prints DETECTED: lines (one per matched playbook), SIGNAL: lines (the evidence
# that triggered each match), and a final SUMMARY: line. Parse the DETECTED: lines
# to decide which playbook reference files to read. A repo can match several.
#
# Portable to macOS system bash 3.2: no associative arrays, no mapfile.
set -u

ROOT="${1:-.}"
cd "$ROOT" 2>/dev/null || { echo "ERROR: cannot cd into '$ROOT'"; exit 2; }

# --- helpers ---------------------------------------------------------------
have_file() { [ -f "$1" ]; }
# grep a file quietly; returns 0 on match, never errors if file missing
gq() { [ -f "$1" ] && grep -qiE "$2" "$1" 2>/dev/null; }
# search shallow tree (depth<=3) for a filename glob; prints first hit or nothing
find_glob() { find . -maxdepth 3 -type f -name "$1" 2>/dev/null | head -n 1; }
# search shallow tree for a file extension
find_ext() { find . -maxdepth 3 -type f -name "*.$1" 2>/dev/null | head -n 1; }

WEB=0; JOBS=0; CLILIB=0; MOBILE=0; HARDWARE=0
SIGNALS=""
add_signal() { SIGNALS="${SIGNALS}SIGNAL: $1
"; }

PKG="package.json"
PYPROJECT="pyproject.toml"
REQ="requirements.txt"

# --- WEB + API -------------------------------------------------------------
if gq "$PKG" '"(next|react|react-dom|vue|svelte|@sveltejs|nuxt|astro|remix|@remix-run)"'; then
  WEB=1; add_signal "package.json declares a web framework (next/react/vue/svelte/nuxt/astro/remix)"
fi
if gq "$PKG" '"(express|hono|fastify|koa|@nestjs|@hapi|restify)"'; then
  WEB=1; add_signal "package.json declares an HTTP server framework (express/hono/fastify/koa/nest)"
fi
if gq "$PYPROJECT" '(fastapi|flask|django|starlette|sanic|aiohttp)' || gq "$REQ" '(fastapi|flask|django|starlette|sanic|aiohttp)'; then
  WEB=1; add_signal "python web framework present (fastapi/flask/django/starlette/sanic)"
fi
if have_file "next.config.js" || have_file "next.config.mjs" || have_file "next.config.ts" || have_file "svelte.config.js" || have_file "nuxt.config.ts" || have_file "astro.config.mjs"; then
  WEB=1; add_signal "web framework config file present"
fi
if [ -d "pages" ] || [ -d "app" ] || [ -d "src/routes" ] || [ -d "src/pages" ]; then
  if [ "$WEB" = "1" ]; then add_signal "route directory present (pages/ app/ src/routes)"; fi
fi

# --- BACKGROUND JOBS + DATA / ML ------------------------------------------
if gq "$PKG" '"(bullmq|bull|agenda|node-cron|bree|@temporalio|kafkajs|amqplib|pg-boss)"'; then
  JOBS=1; add_signal "job/queue/scheduler library in package.json (bullmq/agenda/cron/temporal/kafka)"
fi
if gq "$PYPROJECT" '(celery|apscheduler|airflow|dagster|prefect|luigi|rq|dramatiq)' || gq "$REQ" '(celery|apscheduler|airflow|dagster|prefect|luigi|rq|dramatiq)'; then
  JOBS=1; add_signal "python job/pipeline framework (celery/airflow/dagster/prefect/rq)"
fi
if gq "$PYPROJECT" '(torch|tensorflow|jax|scikit-learn|sklearn|transformers|sentence-transformers|lightning|xgboost)' || gq "$REQ" '(torch|tensorflow|jax|scikit-learn|sklearn|transformers|sentence-transformers|lightning|xgboost)'; then
  JOBS=1; add_signal "ML/data stack present (torch/tensorflow/jax/sklearn/transformers)"
fi
if [ -n "$(find_ext ipynb)" ]; then
  JOBS=1; add_signal "Jupyter notebook(s) present (.ipynb)"
fi
if have_file "Dockerfile" && gq "Dockerfile" '(cron|crontab|worker|scheduler)'; then
  JOBS=1; add_signal "Dockerfile references cron/worker/scheduler"
fi
if [ -n "$(find_glob 'crontab*')" ] || [ -n "$(find_glob '*.cron')" ] || gq "vercel.json" '"crons"'; then
  JOBS=1; add_signal "cron schedule definition present"
fi

# --- CLI / TUI / LIB / MCP -------------------------------------------------
if gq "$PKG" '"bin"[[:space:]]*:'; then
  CLILIB=1; add_signal "package.json has a bin entry (CLI)"
fi
if gq "$PKG" '"(commander|yargs|oclif|ink|clack|@clack|inquirer|cac|citty)"'; then
  CLILIB=1; add_signal "CLI/TUI library in package.json (commander/yargs/oclif/ink/clack)"
fi
if gq "$PYPROJECT" '\[project\.scripts\]|(click|typer|argparse|rich|textual)' ; then
  CLILIB=1; add_signal "python CLI/TUI signals (project.scripts/click/typer/textual)"
fi
# Published library: has exports/main/module/types but no app entry markers
if gq "$PKG" '"(exports|module|types|typings)"[[:space:]]*:' && ! gq "$PKG" '"(next|react-dom|electron|expo)"'; then
  CLILIB=1; add_signal "package.json exposes a library surface (exports/module/types)"
fi
if gq "$PKG" '"(@modelcontextprotocol/sdk|mcp-use|fastmcp|@anthropic-ai/mcp)"' || gq "$PYPROJECT" '(mcp|fastmcp|modelcontextprotocol)' ; then
  CLILIB=1; add_signal "MCP server SDK present (modelcontextprotocol/mcp-use/fastmcp)"
fi
if have_file "Cargo.toml" && gq "Cargo.toml" '\[\[bin\]\]'; then
  CLILIB=1; add_signal "Rust binary crate (Cargo [[bin]])"
fi
if have_file "go.mod" && [ -n "$(find_glob 'main.go')" ]; then
  CLILIB=1; add_signal "Go module with main.go"
fi

# --- MOBILE + DESKTOP ------------------------------------------------------
if gq "$PKG" '"(expo|react-native|@react-native)"' || { have_file "app.json" && gq "app.json" '"expo"'; }; then
  MOBILE=1; add_signal "mobile stack present (expo/react-native)"
fi
if gq "$PKG" '"electron"' || have_file "electron.vite.config.ts" || gq "$PKG" '"(electron-builder|@electron-forge)"'; then
  MOBILE=1; add_signal "desktop stack present (electron)"
fi
if [ -n "$(find_glob 'pubspec.yaml')" ]; then
  MOBILE=1; add_signal "Flutter project (pubspec.yaml)"
fi
if [ -n "$(find_glob 'tauri.conf.json')" ] || gq "$PKG" '"@tauri-apps'; then
  MOBILE=1; add_signal "Tauri desktop app"
fi

# --- HARDWARE / EMBEDDED / IoT --------------------------------------------
if have_file "platformio.ini"; then
  HARDWARE=1; add_signal "PlatformIO project (platformio.ini)"
fi
if [ -n "$(find_ext ino)" ]; then
  HARDWARE=1; add_signal "Arduino sketch present (.ino)"
fi
if gq "$REQ" '(RPi\.GPIO|gpiozero|rpi-?gpio|adafruit|smbus|spidev|pyserial|bleak|pybluez|board|busio)' || gq "$PYPROJECT" '(RPi\.GPIO|gpiozero|adafruit|smbus|spidev|pyserial|bleak)'; then
  HARDWARE=1; add_signal "hardware/sensor python libs (RPi.GPIO/gpiozero/adafruit/spidev/pyserial/bleak)"
fi
if gq "$PKG" '"(johnny-five|noble|@abandonware/noble|serialport|onoff|rpio|i2c-bus)"'; then
  HARDWARE=1; add_signal "node hardware libs (johnny-five/noble/serialport/onoff/i2c-bus)"
fi
if [ -n "$(find_ext hex)" ] || [ -n "$(find_ext uf2)" ] || [ -n "$(find_glob '*.dts')" ] || [ -n "$(find_glob 'zephyr*')" ]; then
  HARDWARE=1; add_signal "firmware/devicetree artifacts present (.hex/.uf2/.dts/zephyr)"
fi
if have_file "Cargo.toml" && gq "Cargo.toml" '(no_std|embedded-hal|cortex-m|esp32|rp2040|embassy)'; then
  HARDWARE=1; add_signal "Rust embedded crate (no_std/embedded-hal/cortex-m/esp32/rp2040)"
fi

# --- OUTPUT ----------------------------------------------------------------
DETECTED=""
emit() { echo "DETECTED: $1"; DETECTED="${DETECTED}$1 "; }
[ "$WEB" = "1" ]      && emit "web-api"
[ "$JOBS" = "1" ]     && emit "jobs-data-ml"
[ "$CLILIB" = "1" ]   && emit "cli-lib-mcp"
[ "$MOBILE" = "1" ]   && emit "mobile-desktop"
[ "$HARDWARE" = "1" ] && emit "hardware"

printf "%s" "$SIGNALS"

if [ -z "$DETECTED" ]; then
  echo "DETECTED: unknown"
  echo "SUMMARY: no known project markers found. Inspect the tree manually, ask the user what this is, and do NOT skip testing. Treat as high-uncertainty."
  exit 0
fi

echo "SUMMARY: matched playbooks -> ${DETECTED}. Read only the matching playbook reference files. A web app does not get library-contract tests; a library does not get browser QA."
exit 0
