#!/usr/bin/env bash
# Copia rules (.md) e skills eduardolagares do ia-config para ~/.claude/ (ou CLAUDE_HOME).
# Uso: ./install/claude.sh | ./install/claude.sh --dry-run
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="${INSTALL_IA_SOURCE_ROOT:-$(cd "$SCRIPT_DIR/.." && pwd)}"
CLAUDE_HOME="${CLAUDE_HOME:-${HOME}/.claude}"
DRY_RUN=false

# shellcheck source=lib/karpathy-rules.sh
source "$SCRIPT_DIR/lib/karpathy-rules.sh"
# shellcheck source=lib/ide-sync.sh
source "$SCRIPT_DIR/lib/ide-sync.sh"

for arg in "$@"; do
  case "$arg" in
    --dry-run) DRY_RUN=true ;;
    -h | --help)
      echo "Uso: $(basename "$0") [--dry-run]"
      echo "Sync rules (.md) → \$CLAUDE_HOME/rules/eduardolagares/"
      echo "Sync skills      → \$CLAUDE_HOME/skills/<skill>/"
      echo "  Rules: convertidas de .mdc para .md (sem frontmatter Cursor) + karpathy-guidelines.md"
      echo "  Skills: copiadas por pasta de skill (não apaga outras skills em \$CLAUDE_HOME/skills/)"
      echo "  CLAUDE_HOME=...  predef.: ~/.claude"
      echo "  KARPATHY_GUIDELINES_URL=... (predef.: upstream andrej-karpathy-skills)"
      exit 0
      ;;
    *)
      echo "Argumento desconhecido: $arg (usa --help)" >&2
      exit 1
      ;;
  esac
done

echo "Repo:  $REPO_ROOT"
echo "Dest:  $CLAUDE_HOME/rules/$IA_NAMESPACE/ (.md) e $CLAUDE_HOME/skills/<skill>/"
if [[ "$DRY_RUN" == true ]]; then echo "(dry-run)"; fi
echo

mkdir -p "$CLAUDE_HOME"

BEFORE_MANIFEST=""
if [[ "$DRY_RUN" != true ]]; then
  BEFORE_MANIFEST="$(mktemp)"
  ia_config_write_claude_manifest "$REPO_ROOT" "$CLAUDE_HOME" "$BEFORE_MANIFEST"
fi

ia_config_sync_claude_home "$REPO_ROOT" "$CLAUDE_HOME" "$DRY_RUN"
echo

install_karpathy_guidelines_md "$CLAUDE_HOME/rules/$IA_NAMESPACE/karpathy-guidelines.md" "$DRY_RUN"

if [[ "$DRY_RUN" != true ]]; then
  ia_config_print_claude_summary "$CLAUDE_HOME/rules" "$CLAUDE_HOME/skills"
fi

echo
if [[ "$DRY_RUN" == true ]]; then
  echo "Feito. (dry-run)"
else
  echo "Feito."
  echo "Revisar tarefa: /revisar-tarefa <título> (skill em $CLAUDE_HOME/skills/revisar-tarefa/)"
  echo "Refatorar código: /refatorar-codigo (skill em $CLAUDE_HOME/skills/refatorar-codigo/)"
  ia_config_print_claude_changes "$REPO_ROOT" "$BEFORE_MANIFEST" "$CLAUDE_HOME"
  rm -f "$BEFORE_MANIFEST"
fi
