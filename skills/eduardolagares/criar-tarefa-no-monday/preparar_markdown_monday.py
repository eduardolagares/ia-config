#!/usr/bin/env python3
"""Prepara o markdown local de tarefa para create_doc + imagens via GraphQL.

Regras (espelham SKILL.md § Diagramas Mermaid e § Espaçamento):
- cada fence ```mermaid vira o marcador `__DIAGRAMA_N__` **no lugar**
  (sem inventar linha em branco); a imagem entra depois via
  `create_doc_block` com `alignment: center`;
- grava também `DESTINO.diagramas.json` com `{n, marker, url}` na ordem;
- cada linha em branco que já existia no .md vira um parágrafo `&nbsp;`;
- não grava `&nbsp;` nem URL mermaid.ink de volta no arquivo local.

Uso:
    python3 preparar_markdown_monday.py docs/tarefas/….md /tmp/monday.md
    python3 preparar_markdown_monday.py --self-check
"""

from __future__ import annotations

import base64
import json
import pathlib
import re
import sys

FENCE_RE = re.compile(r"```mermaid\n(.*?)```", re.S)
MARKER = "__DIAGRAMA_{n}__"


def mermaid_url(source: str) -> str:
    payload = base64.urlsafe_b64encode(source.encode("utf-8")).decode("ascii")
    return f"https://mermaid.ink/img/{payload}"


def trocar_diagramas(md: str) -> tuple[str, list[dict]]:
    """Troca fences por marcador; devolve (md, diagramas[{n, marker, url}])."""
    diagramas: list[dict] = []

    def repl(match: re.Match[str]) -> str:
        n = len(diagramas) + 1
        body = match.group(1).strip("\n")
        marker = MARKER.format(n=n)
        diagramas.append({"n": n, "marker": marker, "url": mermaid_url(body)})
        return marker

    return FENCE_RE.sub(repl, md), diagramas


def inserir_nbsp(md: str) -> str:
    """Linhas em branco entre blocos → parágrafo `&nbsp;` (um por sequência)."""
    lines = md.split("\n")
    out: list[str] = []
    i = 0
    while i < len(lines):
        if lines[i] == "" and out and i + 1 < len(lines) and lines[i + 1] != "":
            while i < len(lines) and lines[i] == "":
                i += 1
            out.append("")
            out.append("&nbsp;")
            out.append("")
            continue
        out.append(lines[i])
        i += 1
    while out and out[0] in ("", "&nbsp;"):
        out.pop(0)
    while out and out[-1] in ("", "&nbsp;"):
        out.pop()
    return "\n".join(out)


def preparar(md: str) -> tuple[str, list[dict]]:
    com_marcadores, diagramas = trocar_diagramas(md)
    return inserir_nbsp(com_marcadores), diagramas


def self_check() -> None:
    src = (
        "**UC 1 — Exemplo**\n"
        "- passo um\n"
        "- passo dois\n"
        "```mermaid\n"
        "flowchart LR\n"
        "  A --> B\n"
        "```\n"
        "\n"
        "**UC 2 — Outro**\n"
        "- passo\n"
        "```mermaid\n"
        "flowchart LR\n"
        "  C --> D\n"
        "```\n"
    )
    out, diagramas = preparar(src)
    assert "- passo dois\n__DIAGRAMA_1__" in out, out
    assert "__DIAGRAMA_1__\n\n&nbsp;\n\n**UC 2" in out, out
    assert "- passo\n__DIAGRAMA_2__" in out, out
    assert "```mermaid" not in out
    assert "\n\n__DIAGRAMA" not in out, out
    assert "![Diagrama" not in out
    assert len(diagramas) == 2
    assert diagramas[0]["marker"] == "__DIAGRAMA_1__"
    assert diagramas[0]["url"].startswith("https://mermaid.ink/img/")
    print("ok")


def main(argv: list[str]) -> int:
    if argv[1:2] == ["--self-check"]:
        self_check()
        return 0
    if len(argv) != 3:
        print(
            "uso: preparar_markdown_monday.py ORIGEM.md DESTINO.md\n"
            "     preparar_markdown_monday.py --self-check",
            file=sys.stderr,
        )
        return 2
    origem = pathlib.Path(argv[1])
    destino = pathlib.Path(argv[2])
    markdown, diagramas = preparar(origem.read_text(encoding="utf-8"))
    destino.write_text(markdown, encoding="utf-8")
    sidecar = destino.with_suffix(destino.suffix + ".diagramas.json")
    if destino.suffix == ".md":
        sidecar = destino.with_name(destino.name + ".diagramas.json")
    sidecar.write_text(
        json.dumps(diagramas, ensure_ascii=False, indent=2) + "\n",
        encoding="utf-8",
    )
    print(destino)
    print(sidecar)
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
