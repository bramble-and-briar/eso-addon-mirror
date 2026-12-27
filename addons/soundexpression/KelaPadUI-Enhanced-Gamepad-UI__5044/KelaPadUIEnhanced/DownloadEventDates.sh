#!/usr/bin/env bash
# Downloads the newest seasonal event dates for KelaPadUI Enhanced (Mac and Linux).
# Run it from a terminal:  bash DownloadEventDates.sh
# Nothing is uploaded, and only kpui_data/kpui_event_schedule.lua is replaced.

set -u

url="https://raw.githubusercontent.com/delli007/KelaPadUIEnhanced/master/kpui_data/kpui_event_schedule.lua"
folder="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
target="${folder}/kpui_data/kpui_event_schedule.lua"
download="${target}.tmp"

fail() {
    rm -f "${download}"
    echo "ERROR: $1" >&2
    echo "Your event dates were not changed." >&2
    exit 1
}

[ -f "${target}" ] || fail "${target} was not found. Keep this script in the KelaPadUIEnhanced add-on folder."
command -v curl >/dev/null || fail "curl is not installed."

echo "Downloading the newest event dates..."
curl --fail --silent --show-error --location --proto "=https" --max-time 60 --output "${download}" "${url}" \
    || fail "The download failed. Check your internet connection and try again."

# An interrupted download or an error page must not replace the working file.
[ "$(head -n 1 "${download}")" = "-- KelaPadUI event schedule" ] \
    && [ "$(tail -n 1 "${download}")" = "-- End of event schedule" ] \
    || fail "The downloaded file is not a complete event schedule."

if cmp -s "${download}" "${target}"; then
    rm -f "${download}"
    echo "You already have the newest event dates."
    exit 0
fi

mv -f "${download}" "${target}" || fail "${target} could not be replaced."
echo "Done. If the game is running, type /reloadui in chat."
