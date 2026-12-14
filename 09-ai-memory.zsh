# Atalhos para o ai-memory: abre agentes de IA
# (Claude, Codex, Antigravity...) com memória compartilhada entre eles.
# Só é ativado quando o comando `ai-memory` existe. Ajuda: ia -h

(( $+commands[ai-memory] )) || return 0

# Agente usado por `ia` sem nome de agente. Vazio: o ai-memory escolhe o
# último agente usado na pasta. Ex.: IA_PADRAO=claude no local.zsh.
: ${IA_PADRAO:=}
# Idioma das mensagens do ai-memory (en ou pt-BR).
: ${IA_IDIOMA:=pt-BR}

typeset -gA _ia_agentes=(
    cl claude       claude claude
    cx codex        codex codex
    ag antigravity  agy antigravity  antigravity antigravity
    gm gemini       gemini gemini
    oc opencode     opencode opencode
    cp copilot      copilot copilot
)
# Comando que cada agente precisa ter instalado.
typeset -gA _ia_binarios=(
    claude claude  codex codex  antigravity agy
    gemini gemini  opencode opencode  copilot copilot
)

_ia_ajuda() {
    cat <<'EOF'
ia: abre um agente de IA com a memória do ai-memory

  ia [AGENTE] [OPÇÕES] [-- ARGUMENTOS DO AGENTE]

Agentes (opcional; sem agente, continua com o último usado nesta pasta):
  cl  Claude        cx  Codex        ag  Antigravity
  gm  Gemini        oc  OpenCode     cp  Copilot

Opções (podem ser juntadas: -ny, -cy, -jy):
  -c          continua o último trabalho, de qualquer pasta e agente
  -n [NOME]   sessão nova; com NOME, cria uma frente de trabalho nova
  -w NOME     abre a frente de trabalho NOME (cria se não existir)
  -y          modo YOLO: o agente não pede permissão
  -j          roda isolado no ai-jail
  -p          escolhe o projeto numa lista (sem precisar de cd)
  -r          escolhe a sessão desta pasta numa lista
  -h          mostra esta ajuda

Exemplos:
  ia              continua nesta pasta com o último agente
  ia cx -n        sessão nova no Codex
  ia ag -ny       sessão nova no Antigravity, em YOLO
  ia cl -n login  frente de trabalho "login" no Claude
  ia cx -w login  continua a frente "login", agora no Codex
  ia -cy          volta ao último trabalho, em YOLO
  ia cl -jy       Claude em YOLO, isolado no ai-jail

Consultas à memória:
  ias         status do servidor          iab TERMO   busca na memória
  iar         páginas mais recentes       iad         confere a captura

Configuração (~/.config/big-zsh/local.zsh):
  IA_PADRAO=claude   agente padrão de `ia` sem agente
  IA_IDIOMA=pt-BR    idioma das mensagens (en ou pt-BR)
EOF
}

ia() {
    local agente= modo=run nome= yolo= jail= fresh= opt letra i
    local -a nativos

    if (( $# )) && [[ $1 != -* ]]; then
        agente=${_ia_agentes[$1]}
        if [[ -z $agente ]]; then
            print -u2 "ia: agente desconhecido: $1 (veja: ia -h)"
            return 2
        fi
        shift
    fi

    while (( $# )); do
        opt=$1; shift
        if [[ $opt == -- ]]; then
            nativos=("$@"); break
        fi
        if [[ $opt != -?* || $opt == --* ]]; then
            print -u2 "ia: opção inválida: $opt (veja: ia -h)"
            return 2
        fi
        for (( i = 2; i <= $#opt; i++ )); do
            letra=${opt[i]}
            case $letra in
                h) _ia_ajuda; return 0 ;;
                c) modo=continue ;;
                p) modo=show ;;
                r) modo=resume ;;
                y) yolo=1 ;;
                j) jail=1 ;;
                n)
                    fresh=1
                    if (( i == $#opt )) && (( $# )) && [[ $1 != -* ]]; then
                        nome=$1; fresh=; shift
                    fi
                    ;;
                w)
                    if (( i != $#opt )) || ! (( $# )) || [[ $1 == -* ]]; then
                        print -u2 "ia: -w precisa do nome da frente de trabalho"
                        return 2
                    fi
                    modo=workstream; nome=$1; shift
                    ;;
                *) print -u2 "ia: opção inválida: -$letra (veja: ia -h)"; return 2 ;;
            esac
        done
    done

    [[ -z $agente && -n $IA_PADRAO ]] && agente=${_ia_agentes[$IA_PADRAO]:-$IA_PADRAO}
    if [[ -n $agente ]] && ! (( $+commands[${_ia_binarios[$agente]:-$agente}] )); then
        print -u2 "ia: o agente $agente não está instalado (comando ${_ia_binarios[$agente]:-$agente})"
        return 127
    fi

    local -a cmd=(ai-memory)
    case $modo in
        continue|show|resume)
            if [[ $modo != show && -n $agente ]]; then
                print -u2 "ia: -${modo[1]} usa o agente da sessão escolhida; ignorando $agente"
            fi
            [[ -n $jail ]] && print -u2 "ia: -j só vale para abrir um agente; ignorando"
            [[ -n $nome ]] && print -u2 "ia: o nome só vale com -n ou -w; ignorando"
            cmd+=($modo --language $IA_IDIOMA)
            [[ -n $fresh ]] && cmd+=(--fresh)
            [[ -n $yolo ]] && cmd+=(--yolo)
            (( $#nativos )) && [[ $modo == show ]] && cmd+=($nativos)
            ;;
        *)
            cmd+=(run --language $IA_IDIOMA)
            [[ -n $yolo ]] && cmd+=(--yolo)
            [[ -n $jail ]] && cmd+=(--jail)
            if [[ $modo == workstream ]]; then
                cmd+=(--workstream $nome --or-new)
            elif [[ -n $nome ]]; then
                cmd+=(--new $nome)
            elif [[ -n $fresh ]]; then
                cmd+=(--fresh)
            fi
            if (( $#nativos )) && [[ -z $agente ]]; then
                print -u2 "ia: para passar argumentos ao agente, diga qual é (ex.: ia cl -- --model opus)"
                return 2
            fi
            [[ -n $agente ]] && cmd+=($agente)
            (( $#nativos )) && cmd+=($nativos)
            ;;
    esac

    [[ -n $IA_MOSTRAR ]] && { print -r -- "${(q-)cmd}"; return 0; }
    "${cmd[@]}"
}

alias ias='ai-memory status'
alias iar='ai-memory recent'
alias iad='ai-memory doctor'
iab() {
    if (( ! $# )); then
        print -u2 'uso: iab TERMO'
        return 2
    fi
    ai-memory search "$*"
}

_ia() {
    _arguments -s \
        '1:agente:((cl\:Claude cx\:Codex ag\:Antigravity gm\:Gemini oc\:OpenCode cp\:Copilot))' \
        '-c[continua o último trabalho]' \
        '-n[sessão ou frente de trabalho nova]' \
        '-w[abre a frente de trabalho]:nome:' \
        '-y[modo YOLO]' \
        '-j[isolado no ai-jail]' \
        '-p[escolhe o projeto]' \
        '-r[escolhe a sessão]' \
        '-h[ajuda]'
}
(( $+functions[compdef] )) && compdef _ia ia
