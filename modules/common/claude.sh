# Claude Code — drop a session marker this shell inherited by accident.
#
# A Claude Code session marks its own child processes with CLAUDE_CODE_CHILD_SESSION,
# so a Claude it starts itself writes no transcript. herdr-core outlives the session
# that started it, so a core first started from inside a session launders that
# session's markers into every terminal it spawns from then on. Found on 20 Nov 2026:
# CLAUDE_CODE_CHILD_SESSION=1 in every Herdr pane (from a casey-os session two days
# earlier), so every session reported "Transcript saving is off — inherited
# CLAUDE_CODE_CHILD_SESSION marker" and --resume found nothing.
#
# An interactive shell is never a child session — a person typed in it. Claude's own
# Bash tool runs a non-interactive shell, which never reads .zshrc, so a genuinely
# nested session keeps its marker and still stays out of the transcript store.
# Forcing CLAUDE_CODE_FORCE_SESSION_PERSISTENCE=1 instead would also make those
# nested sessions save, which is not what we want.
unset CLAUDE_CODE_CHILD_SESSION CLAUDE_CODE_CHILD_NOTES_DIR \
  CLAUDE_CODE_BRIDGE_SESSION_ID CLAUDE_CODE_MESSAGING_SOCKET CLAUDE_CODE_MESSAGING_TOKEN

# Claude Code — inject the Stolperfalle hook credentials from 1Password at launch.
# The stolperfalle plugin's error-recall hooks read these two vars and exit silently without
# them (found unset on cc1, 2026-09-28). Same pattern as hassio.sh. If op is locked or missing,
# claude still starts; recall just stays off. An op with no account asks "add an account manually
# now? [Y/n]" on the tty and waits forever, whatever stdin is; on the Yorizon hub that held every
# Asana-started session before claude ran (COS-294, 25 Nov 2026). So read only when op has an
# account or a service account token; `op account list` never prompts.
claude() {
  local key="" url="http://100.89.96.56:8716"
  # The Yorizon profile gets Stolperfalle as MCP tools through its portal, new-mcp.cdit-dev.de
  # (COS-770, 17 Dec 2026). The tailnet URL below is out of reach from the work Mac, so its
  # hooks got no answer there since 26 Oct: yz sessions run without the two vars, and the
  # hooks exit silently.
  [[ "${CLAUDE_CONFIG_DIR:-}" == "$HOME/.claude-yorizon" ]] && url=""
  if [[ -n "$url" ]] && [[ -n "${OP_SERVICE_ACCOUNT_TOKEN:-}" || -n "$(op account list 2>/dev/null </dev/null)" ]]; then
    key="$(op read 'op://terminal access/2sbzzz2lp7v5hlrig6xqnr3tlq/API key' 2>/dev/null </dev/null)"
  fi
  # Links Claude opens (artifacts, logins) go to the browser that holds that login (COS-389):
  # Chrome for the personal one, Edge for yz. Claude Code runs $BROWSER, else `open`.
  # macOS only; elsewhere Claude keeps its own default.
  local browser="${BROWSER:-}"
  [[ "$OSTYPE" == darwin* && -x "${ZSH_SETUP_FOLDER:-$HOME/dev/zsh-setup}/bin/claude-browser" ]] &&
    browser="${ZSH_SETUP_FOLDER:-$HOME/dev/zsh-setup}/bin/claude-browser"
  # Tailnet, not the public origin: mcp-*.cdit-dev.de sits behind Cloudflare Access (CDI-1717).
  BROWSER="$browser" MCP_STOLPERFALLE_PUBLIC_URL="$url" MCP_STOLPERFALLE_API_KEY="$key" \
    command claude "$@"
}

# Claude Code on the Yorizon corporate login (COS-376, 30 Nov 2026): a second profile
# next to the personal one, so both run side by side. CLAUDE_CONFIG_DIR gives it its own
# login and global state (.claude.json); everything Casey set up is shared through
# symlinks to ~/.claude, so skills, hooks, settings, rules, memory and session history are
# the same in both. The fleet status line opens with a red YORIZON badge in this profile,
# and the Herdr Spaces sidebar puts a red YORIZON chip on its agent row.
# First run: /login with the Yorizon account. The user MCP servers are seeded once from
# ~/.claude.json; the claude.ai connectors belong to the account, not to this folder.
yz() {
  local p="$HOME/.claude-yorizon" item
  mkdir -p "$p"
  for item in CLAUDE.md agents agent-memory chrome commands companion-core companion-memory \
      dev-mods hooks plugins projects rules settings.json settings.local.json setup-roles \
      skills statusline-command.sh; do
    [ -e "$HOME/.claude/$item" ] && [ ! -e "$p/$item" ] && ln -s "$HOME/.claude/$item" "$p/$item"
  done
  if [ ! -e "$p/.claude.json" ] && [ -f "$HOME/.claude.json" ]; then
    (umask 077; jq '{mcpServers, theme, claudeInChromeDefaultEnabled} | with_entries(select(.value != null))' \
      "$HOME/.claude.json" > "$p/.claude.json")
  fi
  CLAUDE_CONFIG_DIR="$p" claude "$@"
}
