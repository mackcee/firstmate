# shellcheck shell=bash
# Shared surfacing for the away-mode escalation-delivery stall record.
# Usage: . bin/fm-afk-wedge-lib.sh; fm_afk_wedge_print "<state-dir>"
#
# ONE OWNER for reading state/.subsuper-inject-wedged on a firstmate turn.
# bin/fm-supervise-daemon.sh writes that record when a batched away-mode
# escalation cannot be delivered, and appends its AUTO-EXIT block when sustained
# non-delivery ends away mode; this file only presents what that owner wrote and
# never mutates state. bin/fm-afk-return.sh owns retiring the record.
#
# Why the read moved here. The record used to be read only by the away-mode
# RETURN path, which does not run while away mode stays active, so the one
# signal designed to break the silence shared the exact failure mode it reports:
# an undeliverable escalation left no reachable trace. This fleet confirmed it
# twice, on 2026-08-08 and 2026-08-09, with 8.3 and 12+ hours of undelivered
# escalations. Turn-start paths call this instead - bin/fm-wake-drain.sh, which
# runs at the top of every wake-handling and recovery turn and which the
# session-start digest runs in turn - so the record surfaces without needing an
# injectable pane and without away mode having ended first.
#
# The section is bounded on both axes because the record holds a whole buffered
# digest of agent-written lines and this prints at the top of every turn: line
# count here, per-line width through the shared cap owner. Both keep the record's
# own path in view so the omitted remainder stays recoverable.
# FM_AFK_WEDGE_MAX_LINES overrides the line bound; production leaves it alone.

FM_AFK_WEDGE_LIB_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=bin/fm-line-cap-lib.sh
. "$FM_AFK_WEDGE_LIB_DIR/fm-line-cap-lib.sh"

FM_AFK_WEDGE_MARKER_NAME='.subsuper-inject-wedged'
FM_AFK_WEDGE_MAX_LINES=${FM_AFK_WEDGE_MAX_LINES:-24}

# fm_afk_wedge_print <state-dir>: print the bounded AWAY-MODE DELIVERY section,
# or nothing when the home has no stall record. Always returns 0: this is a
# surfacing courtesy on a turn-start path, so a problem reading the record must
# never change the caller's exit status or block the wake presentation it
# accompanies.
fm_afk_wedge_print() {  # <state-dir>
  local state=$1 marker line shown=0 omitted=0
  marker="$state/$FM_AFK_WEDGE_MARKER_NAME"
  [ -s "$marker" ] || return 0
  printf 'AWAY-MODE DELIVERY STALLED: away-mode escalations could not be delivered, so this durable record is the only surviving signal of them.\n'
  while IFS= read -r line || [ -n "$line" ]; do
    [ -n "$line" ] || continue
    if [ "$shown" -ge "$FM_AFK_WEDGE_MAX_LINES" ]; then
      omitted=$((omitted + 1))
      continue
    fi
    fm_cap_line_var "$line"
    printf 'AWAY-MODE DELIVERY: %s\n' "$FM_LINE_CAP_LINE"
    shown=$((shown + 1))
  done < "$marker"
  if [ "$omitted" -gt 0 ]; then
    printf 'AWAY-MODE DELIVERY: %d more line(s) omitted; read %s in full.\n' "$omitted" "$marker"
  fi
  if [ -e "$state/.afk" ]; then
    printf 'AWAY-MODE DELIVERY: away mode is still active - handle these events on this turn; nothing else delivered them.\n'
  else
    printf 'AWAY-MODE DELIVERY: away mode has ended - run bin/fm-afk-return.sh to present the buffered escalations and clear the catch-up.\n'
  fi
  return 0
}
