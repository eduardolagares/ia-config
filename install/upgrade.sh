#!/usr/bin/env bash
# Atualização: clona ia-config (main) em /tmp e re-sincroniza rules/skills eduardolagares.
#
# Uso:
#   curl -fsSL …/install/upgrade.sh | bash
#   curl -fsSL …/install/upgrade.sh | bash -s -- --dry-run
set -euo pipefail

REPO_URL="https://github.com/eduardolagares/ia-config.git"
REPO_BRANCH="main"

EXTRA_ARGS=()
for arg in "$@"; do
  case "$arg" in
    --dry-run) EXTRA_ARGS+=(--dry-run) ;;
    -h | --help)
      echo "Uso: curl -fsSL …/install/upgrade.sh | bash"
      echo "Re-sync rules/skills eduardolagares (Cursor ou .agents; mesmas opções que install.sh)."
      echo "Sempre apaga {rules,skills}/eduardolagares no destino e cola de novo."
      echo "Remove skills legadas agendar/executar-revisao-tarefa, gitlab-api; instala revisar-tarefa."
      exit 0
      ;;
    *)
      echo "Argumento desconhecido: $arg (usa --help)" >&2
      exit 1
      ;;
  esac
done

read_tty() {
  if ( : </dev/tty ) 2>/dev/null; then
    read -r "$@" </dev/tty
  else
    read -r "$@"
  fi
}

prompt_yn() {
  local msg="$1"
  local def="${2:-n}"
  local hint="[s/N]"
  [[ "$def" == "y" ]] && hint="[S/n]"
  local r=""
  read_tty -r -p "$msg $hint " r || true
  r=$(echo "${r:-}" | tr '[:upper:]' '[:lower:]')
  if [[ -z "$r" ]]; then
    [[ "$def" == "y" ]] && return 0 || return 1
  fi
  case "$r" in s | sim | y | yes) return 0 ;; *) return 1 ;; esac
}

if ! command -v git >/dev/null 2>&1; then
  echo "Erro: git é necessário." >&2
  exit 1
fi
if ! command -v curl >/dev/null 2>&1; then
  echo "Erro: curl é necessário." >&2
  exit 1
fi
if ! command -v python3 >/dev/null 2>&1; then
  echo "Erro: python3 é necessário (conversão Karpathy → .mdc)." >&2
  exit 1
fi

echo "=== ia-config — upgrade ==="
echo "Fonte: ${REPO_URL} (${REPO_BRANCH})"
echo

echo "Escopo do upgrade:"
echo "  1) Global (~)"
echo "  2) Projeto (<raiz-do-projeto>)"
echo
SCOPE="global"
read_tty -r -p "Escolha 1–2 [1]: " in_scope || true
in_scope="${in_scope:-1}"
case "$in_scope" in
  1) SCOPE="global" ;;
  2) SCOPE="project" ;;
  *)
    echo "Opção inválida." >&2
    exit 1
    ;;
esac

BASE_DIR="$HOME"
if [[ "$SCOPE" == "project" ]]; then
  while true; do
    read_tty -r -p "Caminho absoluto da raiz do projeto: " PROJ_RAW || true
    PROJ_RAW="${PROJ_RAW/#\~/$HOME}"
    if [[ -z "${PROJ_RAW:-}" ]]; then
      echo "Caminho obrigatório no modo projeto."
      continue
    fi
    if [[ ! -d "$PROJ_RAW" ]]; then
      echo "Pasta inexistente: $PROJ_RAW"
      continue
    fi
    BASE_DIR="$(cd "$PROJ_RAW" && pwd)"
    break
  done
fi

echo
echo "Quais destinos actualizar? (pode escolher mais de um)"
UP_CURSOR=false
UP_CLAUDE=false
UP_AGENTS=false

prompt_yn "  Actualizar Cursor (${BASE_DIR}/.cursor)?" "y" && UP_CURSOR=true
prompt_yn "  Actualizar Claude Code (${BASE_DIR}/.claude)?" "y" && UP_CLAUDE=true
prompt_yn "  Actualizar .agents (${BASE_DIR}/.agents)?" "n" && UP_AGENTS=true

if [[ "$UP_CURSOR" != true && "$UP_CLAUDE" != true && "$UP_AGENTS" != true ]]; then
  echo "Nenhum destino seleccionado. A sair." >&2
  exit 1
fi

TMP=""
cleanup() {
  if [[ -n "$TMP" && -d "$TMP" ]]; then
    rm -rf "$TMP"
  fi
}

trap cleanup EXIT
TMP="$(mktemp -d)"
CLONE_DIR="$TMP/ia-config"
echo
echo "A clonar (shallow) para pasta temporária..."
git clone --depth 1 --branch "$REPO_BRANCH" "$REPO_URL" "$CLONE_DIR"

export INSTALL_IA_SOURCE_ROOT="$CLONE_DIR"
[[ "$UP_CURSOR" == true ]] && export CURSOR_HOME="${BASE_DIR}/.cursor"
[[ "$UP_CLAUDE" == true ]] && export CLAUDE_HOME="${BASE_DIR}/.claude"
[[ "$UP_AGENTS" == true ]] && export AGENTS_HOME="${BASE_DIR}/.agents"

run_block() {
  local title="$1"
  shift
  echo
  echo "---------- $title ----------"
  "$@"
}

if [[ "$UP_CURSOR" == true ]]; then
  if ((${#EXTRA_ARGS[@]})); then
    run_block "Cursor" bash "$CLONE_DIR/install/cursor.sh" "${EXTRA_ARGS[@]}"
  else
    run_block "Cursor" bash "$CLONE_DIR/install/cursor.sh"
  fi
fi

if [[ "$UP_CLAUDE" == true ]]; then
  if ((${#EXTRA_ARGS[@]})); then
    run_block "Claude Code" bash "$CLONE_DIR/install/claude.sh" "${EXTRA_ARGS[@]}"
  else
    run_block "Claude Code" bash "$CLONE_DIR/install/claude.sh"
  fi
fi

if [[ "$UP_AGENTS" == true ]]; then
  if ((${#EXTRA_ARGS[@]})); then
    run_block "Agents (.agents)" bash "$CLONE_DIR/install/agents.sh" "${EXTRA_ARGS[@]}"
  else
    run_block "Agents (.agents)" bash "$CLONE_DIR/install/agents.sh"
  fi
fi

echo
echo "Upgrade concluído."
echo "(Pasta temporária do clone removida automaticamente.)"
