#!/bin/bash
# Definitieve bouw met de oorspronkelijke scripts; het logboek dient om te herstellen.
set -o pipefail; cd "$(dirname "$0")/.."
{ python3 tools/taak.py vastzetten && bash tools/bouw.sh "apps/$APP_ID" .taak/app.ipa; } 2>&1 | tee .taak/bouw.log
