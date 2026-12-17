# ============================================================================
# Companion entrypoints (Claude Code Remote Control sessions)
# ============================================================================
# One shell function per companion in ~/dev/casey-os/setup/companion. Each opens a Remote
# Control session with a deterministic name, <companion>-<host>, so a session
# on another machine can find this one by name (ListAgents / SendMessage)
# instead of by a hand-shared session link. Separator is "-", not "@":
# SendMessage parses "@" as a teammate address and refuses the name. The contract is declared in
# ~/dev/casey-os/setup/companion/companions/<slug>/config.md → Hosts; this file only implements
# it. Nothing here starts a companion on its own; the one declared exception is ccy's weekday
# autostart on the work Mac (casey-os setup/companion/companions/yorizon/orchestration/autostart.sh,
# launchd de.cdit.yorizon-autostart, Casey 25 Nov 2026), which calls ccy like a person would.
#
#   ccc    companion-casey      casey-<host>
#   ccy    companion-yorizon    yorizon-<host>
#   ccyz   companion-yorizon    yorizon-yz-<host>, on the Yorizon corporate login (`yz`, claude.sh);
#          no Remote Control, which Yorizon's policy blocks (Casey, 17 Dec 2026)
#   ccsk   companion-storykeep  storykeep-<host>
#   ccben  companion-ben        ben-<host>
#
# Functions, not zsh-abbr abbreviations: they need no ZLE, so they work in Warp
# too without a mirror list in warp.sh. Extra arguments are passed to claude
# before the prompt, e.g. `ccc --effort max`. CC_COMPANION_MODE=<mode> starts it in that mode
# (`CC_COMPANION_MODE=brief ccy --model opus` runs /companion-yorizon brief).
#
# Model: pass `--model <name>` (or `-m`) to pick it up front, e.g.
# `ccc --model opus`. Left out, the function asks, offering a per-companion
# default matched to that companion's job:
#
#   casey      fable   cross-engagement judgment, prioritising, saying no
#   yorizon    opus    PO work — OKRs, planning prose, stakeholder writing
#   storykeep  sonnet  retrieval and continuity over Linear/SiYuan/mail
#   ben        haiku   short daily readiness call, log a session
#
# These are aliases, never pinned ids, so they keep resolving to the latest
# model in each family — there is no `claude models` to poll for a live list.
#
# The host label mirrors /host-inventory: LocalHostName on macOS (cc1,
# caseys-air, NB-Romkes-1-A), `hostname -s` elsewhere.

_cc_companion() {
    local slug="$1" host choice default name run=claude
    shift
    host=$(scutil --get LocalHostName 2>/dev/null || hostname -s)
    # CC_COMPANION_LOGIN=yz (ccyz) runs the companion on the Yorizon login, under its own name so
    # the ccy autostart, which looks for `--remote-control yorizon-<host>`, never mistakes it for ccy.
    name="${slug}-${host}"
    local rc=(--remote-control "$name")
    if [[ "${CC_COMPANION_LOGIN:-}" == yz ]]; then
        run=yz name="${slug}-yz-${host}" rc=()
    fi
    case "$slug" in
        casey)     default=fable ;;
        storykeep) default=sonnet ;;
        ben)       default=haiku ;;
        *)         default=opus ;;
    esac
    if [[ " $* " != *" --model "* && " $* " != *" -m "* ]]; then
        printf 'Model for %s — [Enter] %s · [o]pus [s]onnet [h]aiku [f]able · [c]onfig default: ' \
            "$slug" "$default"
        read -r choice
        case "$choice" in
            '') set -- --model "$default" "$@" ;;
            o|opus)   set -- --model opus "$@" ;;
            s|sonnet) set -- --model sonnet "$@" ;;
            h|haiku)  set -- --model haiku "$@" ;;
            f|fable)  set -- --model fable "$@" ;;
            c|config) ;;
            *)        set -- --model "$choice" "$@" ;;
        esac
    fi
    # Subshell: the session runs in ~/dev (where the companion skills resolve
    # and `claude remote-control -c` reattaches) without moving the caller's cwd.
    # Each companion gets its own auto-memory folder: ~/dev is one memory bucket,
    # so without this every companion loaded every other engagement's notes
    # (companion-core invariants §5, COS-130, 2026-11-12). Only once the folder
    # exists: a host whose ~/dev memory has not been split yet keeps it loaded.
    local mem=()
    [[ -d "$HOME/.claude/companion-memory/${slug}" ]] &&
        mem=(--settings "{\"autoMemoryDirectory\":\"~/.claude/companion-memory/${slug}\"}")
    (
        cd "$HOME/dev" || return 1
        "$run" "${rc[@]}" -n "$name" \
            "${mem[@]}" --permission-mode auto "$@" "/companion-${slug}${CC_COMPANION_MODE:+ $CC_COMPANION_MODE}"
    )
}

if command -v claude >/dev/null 2>&1; then
    ccc()   { _cc_companion casey "$@"; }
    ccy()   { _cc_companion yorizon "$@"; }
    ccyz()  { CC_COMPANION_LOGIN=yz _cc_companion yorizon "$@"; }
    ccsk()  { _cc_companion storykeep "$@"; }
    ccben() { _cc_companion ben "$@"; }
fi
