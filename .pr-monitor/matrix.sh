# matrix.dataagile-agenteos-dev-kit.sh — config do gate p/ dataagile/agenteos-dev-kit
#
# CONTRATO: este arquivo só DECLARA (NOT_CODE + a função da matriz). Nada de
# trabalho no corpo, e NADA em stderr ao ser carregado — o gate trata stderr
# durante o source como config aplicado pela metade e aborta com rc=2. Avisos e
# comandos vão DENTRO de MATRIX_FN, onde stderr é livre.
#
# Sourced por pr-gate.sh. Define NOT_CODE + MATRIX_FN. Helpers disponíveis:
#   has <regex>  ran_ok <rc> <lista>  run <label> <cmd...>
#   RED[] GREEN[] NOTES[] FLAKY[]  setup_err <label> <detalhe>
#
# Por que este repo precisa de config própria:
#   1. TODO o código vive em .claude/skills/ — que o NOT_CODE padrão exclui.
#      Sem sobrescrever, um PR que mexe em validate_spec.py cai no atalho
#      "spec/doc-only" e sai GREEN sem rodar teste nenhum.
#   2. Não existe apps/, packages/, infra/migrations/ nem distrib/: a matriz
#      Agente_OS inteira dá zero match aqui.

# Aqui .md É doc de verdade (referências da skill), mas .py/.yaml são código.
# `.pr-monitor.conf`, `.gitignore` e afins são CONFIG, não código: a matriz abaixo
# só sabe rodar .py e .yaml, então um PR que mexe só neles não casava branch
# nenhuma e o gate saía rc=2 ("não sei decidir") — medido no dataagile/agenteos-dev-kit#21,
# onde o autor teve que TIRAR o arquivo do PR pra destravar. Config entra no NOT_CODE.
NOT_CODE='\.md$|^drafts/|^\.pr-monitor\.conf$|^\.gitignore$|\.conf$'

_devkit_matrix() {
  # ── 1. teste stdlib: roda sempre que o script ou o teste mudam ─────────────
  # Sem deps, sem rede, sem MCP: `python3 <arquivo>`, exit 0 = verde.
  local T=.claude/skills/agentos-builder/tests/test_mcp_client_error_parse.py
  if has 'agentos-builder/(scripts/mcp_client|tests/test_mcp_client_error_parse)\.py$'; then
    if [ -f "$T" ]; then
      run "test_mcp_client_error_parse (stdlib)" python3 "$T"
    else
      setup_err "test_mcp_client_error_parse ausente" "esperado em $T"
    fi
  fi

  # ── 2. sintaxe de todo .py tocado (barato, pega import/paren quebrado) ─────
  local py
  py=$(printf '%s\n' "$CODE" | grep -E '\.py$' || true)
  if [ -n "$py" ]; then
    # sem python3 TODO arquivo "não compila" ⇒ RED em massa (falso vermelho).
    if ! command -v python3 >/dev/null; then
      setup_err "python3 ausente" "não dá pra rodar py_compile; instale e re-rode"
      return
    fi
    local bad="" n=0
    while IFS= read -r f; do
      # arquivo deletado pelo PR não existe na worktree: não dá pra compilar.
      # Conta só o que foi REALMENTE verificado — senão o rótulo mente.
      [ -f "$f" ] || continue
      n=$((n+1))
      python3 -m py_compile "$f" 2>/dev/null || bad="$bad $f"
    done <<< "$py"
    if [ -n "$bad" ]; then
      RED+=("py_compile")
      NOTES+=("── py_compile ──"$'\n'"não compilam:$bad")
    elif [ "$n" -gt 0 ]; then
      GREEN+=("py_compile ($n arquivo(s))")
    fi
  fi

  # ── 3. YAML de spec: precisa parsear ──────────────────────────────────────
  local yml
  yml=$(printf '%s\n' "$CODE" | grep -E '\.ya?ml$' || true)
  if [ -n "$yml" ]; then
    local ybad="" yn=0
    if ! command -v uv >/dev/null; then
      setup_err "uv ausente" "sem uv não dá pra validar YAML; instale e re-rode"
      return
    fi
    while IFS= read -r f; do
      [ -f "$f" ] || continue
      yn=$((yn+1))
      uv run --quiet --with pyyaml python -c 'import sys,yaml; yaml.safe_load(open(sys.argv[1]))' "$f" 2>/dev/null \
        || ybad="$ybad $f"
    done <<< "$yml"
    if [ -n "$ybad" ]; then
      RED+=("yaml-parse")
      NOTES+=("── yaml-parse ──"$'\n'"YAML inválido:$ybad")
    elif [ "$yn" -gt 0 ]; then
      GREEN+=("yaml-parse ($yn arquivo(s))")
    fi
  fi

  # ── 4. validate_spec.py: NÃO roda a suíte pytest ──────────────────────────
  # test_validate_spec.py aponta pra packages/agent-specs/published/ (path do
  # MONOREPO Agente_OS), que não existe aqui: 26/29 falham em checkout limpo da
  # main. Rodar isso seria RED em todo PR — falso vermelho ensina a ignorar o
  # gate. Fica como nota até a suíte ser portada ou os specs entrarem no repo.
  if has 'agentos-builder/(scripts|tests)/.*validate_spec'; then
    NOTES+=("── validate_spec ──"$'\n'"suíte pytest NÃO rodada: espera packages/agent-specs/published/ (path do monorepo), ausente neste repo — 26/29 falham na main limpa. A matriz aguarda a migração da suíte ou a inclusão das especificações necessárias.")
  fi
}
MATRIX_FN=_devkit_matrix
