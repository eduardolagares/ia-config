#!/usr/bin/env bash
# Sincroniza rules/eduardolagares e skills/eduardolagares do repo ia-config para Cursor ou ~/.agents.
IA_NAMESPACE="eduardolagares"

# Skills substituídas por revisar-tarefa (layouts flat e namespace).
IA_CONFIG_OBSOLETE_SKILLS=(
  agendar-revisao-tarefa
  executar-revisao-tarefa
  gitlab-api
)

ia_config_each_rule_mdc() {
  local repo="$1"
  local rules_ns="$repo/rules/$IA_NAMESPACE"
  [[ -d "$rules_ns" ]] || return 0
  local f
  while IFS= read -r -d '' f; do
    printf '%s\0' "$f"
  done < <(find "$rules_ns" -name '*.mdc' -print0 | sort -z)
}

ia_config_remove_legacy_install_artifacts() {
  local home="$1"
  local dry="$2"
  local agents_skills="${3:-}"

  local remove_item
  remove_item() {
    local p="$1"
    [[ -e "$p" || -L "$p" ]] || return 0
    if [[ "$dry" == true ]]; then
      echo "[dry-run] rm -rf $p"
    else
      rm -rf "$p"
      echo "  (legado removido) $p"
    fi
  }

  remove_item "$home/commands"

  shopt -s nullglob
  local f p name
  if [[ -n "$agents_skills" && -d "$agents_skills" ]]; then
    for p in "$agents_skills"/command-* "$agents_skills"/ia-rule-*; do
      [[ -e "$p" ]] || continue
      remove_item "$p"
    done
  fi

  if [[ -d "$home/rules" ]]; then
    for f in "$home/rules"/baladapp-*.mdc "$home/rules"/baladapp-*.md; do
      remove_item "$f"
    done
    for f in "$home/rules/$IA_NAMESPACE"/baladapp-*.mdc; do
      remove_item "$f"
    done
    # Karpathy na raiz de rules/ (layout antigo); o activo fica em rules/eduardolagares/
    remove_item "$home/rules/karpathy-guidelines.mdc"
    remove_item "$home/rules/karpathy-guidelines.md"
  fi

  if [[ -d "$home/skills" ]]; then
    for name in "${IA_CONFIG_OBSOLETE_SKILLS[@]}"; do
      remove_item "$home/skills/$name"
      remove_item "$home/skills/$IA_NAMESPACE/$name"
    done
    # Skills em layout flat (pré-namespace eduardolagares)
    for p in "$home/skills"/revisar-tarefa \
      "$home/skills"/comitar "$home/skills"/tdd-dev "$home/skills"/tdd-doc \
      "$home/skills"/code-review "$home/skills"/README.md; do
      remove_item "$p"
    done
  fi
  shopt -u nullglob
}

# Apaga por completo rules/<ns> e skills/<ns> no destino antes de colar de novo.
# Garante que ficheiros removidos no repo desaparecem nas instalações/upgrades.
ia_config_wipe_eduardolagares_dirs() {
  local home="$1"
  local dry="$2"
  local rules_ns="$home/rules/$IA_NAMESPACE"
  local skills_ns="$home/skills/$IA_NAMESPACE"

  echo "Limpar destino $IA_NAMESPACE (substituir por completo):"
  for p in "$rules_ns" "$skills_ns"; do
    if [[ "$dry" == true ]]; then
      echo "[dry-run] rm -rf $p"
      continue
    fi
    if [[ -e "$p" || -L "$p" ]]; then
      rm -rf "$p"
      echo "  removido: $p"
    else
      echo "  (ausente) $p"
    fi
  done
}

ia_config_sync_rules_mdc_tree() {
  local repo="$1" dest_rules="$2" dry="$3"
  local src_ns="$repo/rules/$IA_NAMESPACE"
  local dest_ns="$dest_rules/$IA_NAMESPACE"
  echo "Rules (.mdc) → $dest_ns/"
  if [[ ! -d "$src_ns" ]]; then
    echo "AVISO: pasta inexistente no repo: $src_ns" >&2
    return 0
  fi
  # Destino já foi limpo por ia_config_wipe_eduardolagares_dirs no sync home.
  if [[ "$dry" == true ]]; then
    echo "[dry-run] mkdir -p $dest_ns && copiar .mdc de $src_ns"
    ia_config_each_rule_mdc "$repo" | while IFS= read -r -d '' f; do
      local rel="${f#"$src_ns/"}"
      echo "[dry-run] cp $f → $dest_ns/$rel"
    done
    return 0
  fi
  mkdir -p "$dest_rules"
  rm -rf "$dest_ns"
  local f rel dest_dir
  while IFS= read -r -d '' f; do
    rel="${f#"$src_ns/"}"
    dest_dir="$dest_ns/$(dirname "$rel")"
    mkdir -p "$dest_dir"
    cp "$f" "$dest_ns/$rel"
    echo "  rules/$IA_NAMESPACE/$rel"
  done < <(ia_config_each_rule_mdc "$repo")
}

ia_config_sync_eduardolagares_skills() {
  local repo="$1" dest_skills="$2" dry="$3"
  local src="$repo/skills/$IA_NAMESPACE"
  local dest="$dest_skills/$IA_NAMESPACE"
  echo "Skills → $dest/"
  if [[ ! -d "$src" ]]; then
    echo "AVISO: pasta inexistente no repo: $src" >&2
    return 0
  fi
  # Destino já foi limpo por ia_config_wipe_eduardolagares_dirs no sync home.
  if [[ "$dry" == true ]]; then
    echo "[dry-run] rm -rf $dest && cp -R $src → $dest_skills/"
    return 0
  fi
  mkdir -p "$dest_skills"
  rm -rf "$dest"
  cp -R "$src" "$dest_skills/"
  echo "  skills/$IA_NAMESPACE/ (cópia limpa de $src)"
}

ia_config_print_sync_summary() {
  local dest_rules="$1" dest_skills="$2"
  local rules_ns="$dest_rules/$IA_NAMESPACE"
  local skills_ns="$dest_skills/$IA_NAMESPACE"

  echo
  echo "Resumo do sync ($IA_NAMESPACE):"
  if [[ -d "$rules_ns" ]]; then
    local n always karpathy
    n="$(find "$rules_ns" -name '*.mdc' | wc -l | tr -d ' ')"
    always="$(grep -l 'alwaysApply: true' "$rules_ns"/*.mdc 2>/dev/null | xargs -I{} basename {} | paste -sd ', ' - || true)"
    echo "  Rules: ${n} ficheiros .mdc"
    [[ -n "$always" ]] && echo "    alwaysApply: ${always}"
    [[ -f "$rules_ns/karpathy-guidelines.mdc" ]] || echo "    AVISO: karpathy-guidelines.mdc ausente (correr install de novo)"
  fi
  if [[ -d "$skills_ns/revisar-tarefa" ]]; then
    echo "  Skill revisar-tarefa: instalada (substitui agendar-revisao-tarefa + executar-revisao-tarefa)"
  fi
  if [[ -d "$skills_ns/escrever-tarefa" ]]; then
    echo "  Skill escrever-tarefa: instalada (docs/tarefas/; grill-me em ~/.agents, ~/.cursor ou ~/.claude)"
  fi
  if [[ -d "$skills_ns/refatorar-codigo" ]]; then
    echo "  Skill refatorar-codigo: instalada (/refatorar-codigo — refatora diff vs master ou alterações locais)"
  fi
}

# Digest de um ficheiro (shasum no macOS; sha256sum/md5 como fallback).
ia_config_file_digest() {
  local f="$1"
  if command -v shasum >/dev/null 2>&1; then
    shasum -a 256 "$f" | awk '{print $1}'
  elif command -v sha256sum >/dev/null 2>&1; then
    sha256sum "$f" | awk '{print $1}'
  elif command -v md5 >/dev/null 2>&1; then
    md5 -q "$f"
  else
    md5sum "$f" | awk '{print $1}'
  fi
}

# Manifesto digest<TAB>path dos artefactos geridos sob $home (rules/skills + hooks Cursor).
ia_config_write_home_manifest() {
  local home="$1"
  local out="$2"
  local root f
  : >"$out"

  for f in \
    "$home/hooks/revisar-tarefa-prefetch-diff.sh" \
    "$home/hooks.json"; do
    [[ -f "$f" ]] || continue
    printf '%s\t%s\n' "$(ia_config_file_digest "$f")" "$f" >>"$out"
  done

  for root in "$home/rules/$IA_NAMESPACE" "$home/skills/$IA_NAMESPACE"; do
    [[ -d "$root" ]] || continue
    while IFS= read -r -d '' f; do
      printf '%s\t%s\n' "$(ia_config_file_digest "$f")" "$f"
    done < <(find "$root" -type f -print0 | sort -z) >>"$out"
  done
}

# Compara manifesto before com o estado actual de $home; lista + (novo) e ~ (alterado).
ia_config_print_home_changes() {
  local before_manifest="$1"
  local home="$2"
  local after_manifest home_prefix
  after_manifest="$(mktemp)"
  ia_config_write_home_manifest "$home" "$after_manifest"
  home_prefix="${home%/}/"

  echo
  echo "Ficheiros alterados ou adicionados:"
  # FILENAME (não FNR==NR): 1.º ficheiro vazio (1.ª instalação) não pode “engolir” o after.
  awk -F'\t' -v before_file="$before_manifest" -v home_prefix="$home_prefix" '
    FILENAME == before_file { before[$2] = $1; next }
    {
      path = $2
      display = path
      if (index(path, home_prefix) == 1) {
        display = substr(path, length(home_prefix) + 1)
      }
      if (!(path in before)) {
        print "  + " display
        added++
      } else if (before[path] != $1) {
        print "  ~ " display
        changed++
      } else {
        same++
      }
      delete before[path]
    }
    END {
      for (path in before) {
        display = path
        if (index(path, home_prefix) == 1) {
          display = substr(path, length(home_prefix) + 1)
        }
        print "  - " display
        removed++
      }
      if (!added && !changed && !removed) {
        print "  (nenhum — tudo igual ao que já estava)"
      }
      printf "  (%d adicionados, %d alterados, %d removidos, %d inalterados)\n", added + 0, changed + 0, removed + 0, same + 0
    }
  ' "$before_manifest" "$after_manifest"

  rm -f "$after_manifest"
}

ia_config_sync_cursor_home() {
  local repo="$1" cursor_home="$2" dry="$3"
  echo "Cursor: sync $IA_NAMESPACE em $cursor_home/"
  ia_config_remove_legacy_install_artifacts "$cursor_home" "$dry"
  ia_config_wipe_eduardolagares_dirs "$cursor_home" "$dry"
  ia_config_sync_rules_mdc_tree "$repo" "$cursor_home/rules" "$dry"
  ia_config_sync_eduardolagares_skills "$repo" "$cursor_home/skills" "$dry"
}

ia_config_sync_agents_home() {
  local repo="$1" agents_home="$2" dry="$3"
  echo "Agents: sync $IA_NAMESPACE em $agents_home/"
  ia_config_remove_legacy_install_artifacts "$agents_home" "$dry" "$agents_home/skills"
  ia_config_wipe_eduardolagares_dirs "$agents_home" "$dry"
  ia_config_sync_rules_mdc_tree "$repo" "$agents_home/rules" "$dry"
  ia_config_sync_eduardolagares_skills "$repo" "$agents_home/skills" "$dry"
}

ia_config_sync_rules_md_tree() {
  local repo="$1" dest_rules="$2" dry="$3"
  local src_ns="$repo/rules/$IA_NAMESPACE"
  local dest_ns="$dest_rules/$IA_NAMESPACE"
  local converter="$repo/install/lib/convert_ia_config.py"
  echo "Rules (.md) → $dest_ns/"
  if [[ ! -d "$src_ns" ]]; then
    echo "AVISO: pasta inexistente no repo: $src_ns" >&2
    return 0
  fi
  if [[ "$dry" == true ]]; then
    echo "[dry-run] rm -rf $dest_ns && mkdir -p $dest_ns && converter .mdc → .md"
    ia_config_each_rule_mdc "$repo" | while IFS= read -r -d '' f; do
      local rel="${f#"$src_ns/"}"
      local rel_md="${rel%.mdc}.md"
      echo "[dry-run] convert $f → $dest_ns/$rel_md"
    done
    return 0
  fi
  mkdir -p "$dest_rules"
  rm -rf "$dest_ns"
  local f rel rel_md dest_dir
  while IFS= read -r -d '' f; do
    rel="${f#"$src_ns/"}"
    rel_md="${rel%.mdc}.md"
    dest_dir="$dest_ns/$(dirname "$rel_md")"
    mkdir -p "$dest_dir"
    python3 "$converter" rule-mdc-to-md "$f" "$dest_ns/$rel_md"
    echo "  rules/$IA_NAMESPACE/$rel_md"
  done < <(ia_config_each_rule_mdc "$repo")
}

ia_config_sync_claude_skills() {
  local repo="$1" dest_skills="$2" dry="$3"
  local src="$repo/skills/$IA_NAMESPACE"
  echo "Skills (Claude) → $dest_skills/<skill>/"
  if [[ ! -d "$src" ]]; then
    echo "AVISO: pasta inexistente no repo: $src" >&2
    return 0
  fi

  local name
  for name in "${IA_CONFIG_OBSOLETE_SKILLS[@]}"; do
    if [[ -e "$dest_skills/$name" || -L "$dest_skills/$name" ]]; then
      if [[ "$dry" == true ]]; then
        echo "[dry-run] rm -rf $dest_skills/$name"
      else
        rm -rf "$dest_skills/$name"
        echo "  (legado removido) $dest_skills/$name"
      fi
    fi
  done

  if [[ "$dry" != true ]]; then
    mkdir -p "$dest_skills"
  fi

  shopt -s nullglob
  local skill_dir skill_name
  for skill_dir in "$src"/*/; do
    skill_name="$(basename "$skill_dir")"
    if [[ "$dry" == true ]]; then
      echo "[dry-run] rm -rf $dest_skills/$skill_name && cp -R $skill_dir → $dest_skills/$skill_name"
    else
      rm -rf "$dest_skills/$skill_name"
      cp -R "${skill_dir%/}" "$dest_skills/$skill_name"
      echo "  skills/$skill_name/"
    fi
  done
  shopt -u nullglob
}

ia_config_write_claude_manifest() {
  local repo="$1" claude_home="$2" out="$3"
  local f skill_dir skill_name
  : >"$out"

  if [[ -d "$claude_home/rules/$IA_NAMESPACE" ]]; then
    while IFS= read -r -d '' f; do
      printf '%s\t%s\n' "$(ia_config_file_digest "$f")" "$f"
    done < <(find "$claude_home/rules/$IA_NAMESPACE" -type f -print0 | sort -z) >>"$out"
  fi

  shopt -s nullglob
  for skill_dir in "$repo/skills/$IA_NAMESPACE"/*/; do
    skill_name="$(basename "$skill_dir")"
    [[ -d "$claude_home/skills/$skill_name" ]] || continue
    while IFS= read -r -d '' f; do
      printf '%s\t%s\n' "$(ia_config_file_digest "$f")" "$f"
    done < <(find "$claude_home/skills/$skill_name" -type f -print0 | sort -z) >>"$out"
  done
  shopt -u nullglob
}

ia_config_print_claude_changes() {
  local repo="$1" before_manifest="$2" claude_home="$3"
  local after_manifest home_prefix
  after_manifest="$(mktemp)"
  ia_config_write_claude_manifest "$repo" "$claude_home" "$after_manifest"
  home_prefix="${claude_home%/}/"

  echo
  echo "Ficheiros alterados ou adicionados:"
  awk -F'\t' -v before_file="$before_manifest" -v home_prefix="$home_prefix" '
    FILENAME == before_file { before[$2] = $1; next }
    {
      path = $2
      display = path
      if (index(path, home_prefix) == 1) {
        display = substr(path, length(home_prefix) + 1)
      }
      if (!(path in before)) {
        print "  + " display
        added++
      } else if (before[path] != $1) {
        print "  ~ " display
        changed++
      } else {
        same++
      }
      delete before[path]
    }
    END {
      for (path in before) {
        display = path
        if (index(path, home_prefix) == 1) {
          display = substr(path, length(home_prefix) + 1)
        }
        print "  - " display
        removed++
      }
      if (!added && !changed && !removed) {
        print "  (nenhum — tudo igual ao que já estava)"
      }
      printf "  (%d adicionados, %d alterados, %d removidos, %d inalterados)\n", added + 0, changed + 0, removed + 0, same + 0
    }
  ' "$before_manifest" "$after_manifest"

  rm -f "$after_manifest"
}

ia_config_print_claude_summary() {
  local dest_rules="$1" dest_skills="$2"
  local rules_ns="$dest_rules/$IA_NAMESPACE"

  echo
  echo "Resumo do sync Claude ($IA_NAMESPACE):"
  if [[ -d "$rules_ns" ]]; then
    local n
    n="$(find "$rules_ns" -name '*.md' | wc -l | tr -d ' ')"
    echo "  Rules: ${n} ficheiros .md em rules/$IA_NAMESPACE/"
    [[ -f "$rules_ns/karpathy-guidelines.md" ]] || echo "    AVISO: karpathy-guidelines.md ausente (correr install de novo)"
  fi
  if [[ -d "$dest_skills/revisar-tarefa" ]]; then
    echo "  Skill revisar-tarefa: instalada (/revisar-tarefa)"
  fi
  if [[ -d "$dest_skills/refatorar-codigo" ]]; then
    echo "  Skill refatorar-codigo: instalada (/refatorar-codigo)"
  fi
}

ia_config_sync_claude_home() {
  local repo="$1" claude_home="$2" dry="$3"
  echo "Claude: sync $IA_NAMESPACE em $claude_home/"
  ia_config_sync_rules_md_tree "$repo" "$claude_home/rules" "$dry"
  ia_config_sync_claude_skills "$repo" "$claude_home/skills" "$dry"
}
