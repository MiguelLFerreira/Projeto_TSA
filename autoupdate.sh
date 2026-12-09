#!/usr/bin/env bash

# ==========================================
# AUTOUPDATE MANAGER
# Atualizador automático do computador
# Atualiza o sistema operativo, as aplicações, o firmware e o Proton-GE
# (Steam/Heroic), em qualquer distribuição Linux comum.
# Utilização: ./autoupdate.sh --ajuda
# ==========================================

# Versão apresentada no cabeçalho do programa.
APPVERSION="1.3"
# Caminho do ficheiro onde são guardadas as operações.
LOG="${HOME:-/tmp}/autoupdate.log"
# Repositório do Proton-GE e número de versões que se mantêm ao limpar.
PROTON_REPO="GloriousEggroll/proton-ge-custom"
PROTON_KEEP=2

# Cores ANSI; ficam vazias quando a saída não é um terminal (cron, systemd, ficheiros).
if [[ -t 1 ]]; then
    GREEN='\033[0;32m'; RED='\033[0;31m'; YELLOW='\033[1;33m'; BLUE='\033[0;34m'; NC='\033[0m'
else
    GREEN=''; RED=''; YELLOW=''; BLUE=''; NC=''
fi

set -o pipefail

# Estado global.
ASSUME_YES=0          # 1 = não faz perguntas (opção --yes).
SUDO_READY=0          # 1 = sudo já autenticado nesta execução.
SUDO_PID=""           # Processo que mantém a sessão sudo ativa.
REBOOT_NEEDED=0       # 1 = é necessário reiniciar no fim.
SYSTEM="unknown"      # Família do sistema (fedora, debian, arch, ...).
DISTRO_NAME="Desconhecida"
DISTRO_ID=""
TMP_DIRS=()           # Pastas temporárias a apagar à saída.
TASK_NAMES=()         # Nomes das tarefas executadas (para o resumo).
TASK_STATUS=()        # Estado de cada tarefa (0 = sucesso).

# ------------------------------------------
# Utilitários
# ------------------------------------------

# Verifica se um comando existe.
has() { command -v "$1" >/dev/null 2>&1; }

# Escreve uma mensagem com data e hora no log e no terminal.
log() {
    printf '[%s] %s\n' "$(date '+%d/%m/%Y %H:%M:%S')" "$1" | tee -a "$LOG"
}

# Mostra uma mensagem (com cores) apenas no terminal.
info() { echo -e "$1"; }

# Pede confirmação (s/n); com --yes responde sempre afirmativamente.
confirm() {
    (( ASSUME_YES )) && return 0
    local answer
    echo -e "${YELLOW}$1 (s/n)${NC}"
    read -r answer || return 1
    [[ $answer == [sS] ]]
}

# Executa um comando, regista-o e devolve o respetivo código de saída.
run() {
    log "\$ $*"
    "$@"
    local rc=$?
    (( rc != 0 )) && log "Falhou (código $rc): $*"
    return $rc
}

# Autentica o sudo uma só vez e mantém a sessão ativa durante a execução.
ensure_sudo() {
    (( SUDO_READY )) && return 0
    sudo -v || return 1
    SUDO_READY=1
    ( while sleep 50; do
          sudo -n true 2>/dev/null || exit 0
          kill -0 "$$" 2>/dev/null || exit 0
      done ) &
    SUDO_PID=$!
}

# Executa um comando com sudo (autentica se for preciso).
srun() { ensure_sudo || return 1; run sudo "$@"; }

# Cria uma pasta temporária que é apagada automaticamente à saída.
make_tmp() {
    local d
    d="$(mktemp -d)" || return 1
    TMP_DIRS+=("$d")
    echo "$d"
}

# Limpeza à saída: pára o sudo em segundo plano e apaga temporários.
cleanup() {
    [[ -n $SUDO_PID ]] && kill "$SUDO_PID" 2>/dev/null
    local d
    for d in "${TMP_DIRS[@]}"; do rm -rf "$d"; done
}

# Executa uma tarefa e guarda o resultado para o resumo final.
run_task() {
    local name="$1" fn="$2" rc
    "$fn"; rc=$?
    TASK_NAMES+=("$name")
    TASK_STATUS+=("$rc")
    return $rc
}

# Limpa o terminal e apresenta o título e a versão da aplicação.
header() {
    [[ -t 1 ]] && clear
    echo "======================================"
    echo "   AUTOUPDATE MANAGER v$APPVERSION"
    echo "   $DISTRO_NAME"
    echo "======================================"
    echo
}

# ------------------------------------------
# Deteção do sistema
# ------------------------------------------

# Identifica a distribuição pelo /etc/os-release e escolhe o gestor de pacotes.
detect_system() {
    local os_name="Desconhecida" os_id="" os_like=""

    if [[ -r /etc/os-release ]]; then
        # Lê o ficheiro num subshell para não poluir as variáveis do script.
        eval "$( . /etc/os-release 2>/dev/null
                 printf 'os_name=%q os_id=%q os_like=%q' \
                     "${PRETTY_NAME:-${NAME:-Desconhecida}}" "${ID:-}" "${ID_LIKE:-}" )"
    fi
    DISTRO_NAME="$os_name"
    DISTRO_ID="$os_id"

    if [[ -e /run/ostree-booted ]] && has rpm-ostree; then
        SYSTEM="ostree"            # Fedora Silverblue/Kinoite/Bazzite/Bluefin, etc.
    elif [[ $os_id == nixos ]]; then
        SYSTEM="nixos"
    else
        case "$os_id $os_like" in
            *fedora*|*rhel*|*centos*|*rocky*|*almalinux*|*oracle*|*amzn*)
                if has dnf5 || has dnf; then SYSTEM="fedora"
                elif has yum; then SYSTEM="yum"
                else SYSTEM="unknown"; fi ;;
            *debian*|*ubuntu*|*linuxmint*|*pop*|*kali*|*raspbian*) SYSTEM="debian" ;;
            *arch*|*manjaro*|*endeavouros*|*artix*|*cachyos*|*garuda*) SYSTEM="arch" ;;
            *opensuse*|*suse*|*sles*)                              SYSTEM="opensuse" ;;
            *alpine*)                                              SYSTEM="alpine" ;;
            *void*)                                                SYSTEM="void" ;;
            *gentoo*)                                              SYSTEM="gentoo" ;;
            *mageia*)                                              SYSTEM="mageia" ;;
            *solus*)                                               SYSTEM="solus" ;;
            *)
                # Distribuição desconhecida: tenta adivinhar pelos comandos instalados.
                if   has dnf5 || has dnf; then SYSTEM="fedora"
                elif has yum;             then SYSTEM="yum"
                elif has apt-get;         then SYSTEM="debian"
                elif has pacman;          then SYSTEM="arch"
                elif has zypper;          then SYSTEM="opensuse"
                elif has apk;             then SYSTEM="alpine"
                elif has xbps-install;    then SYSTEM="void"
                elif has emerge;          then SYSTEM="gentoo"
                elif has urpmi;           then SYSTEM="mageia"
                elif has eopkg;           then SYSTEM="solus"
                else SYSTEM="unknown"; fi ;;
        esac
    fi

    log "Sistema detetado: $DISTRO_NAME ($SYSTEM)"
}

# Devolve o comando DNF a usar (dnf5 tem prioridade).
dnf_cmd() { if has dnf5; then echo dnf5; else echo dnf; fi; }

# Indica se é preciso reiniciar (kernel novo, bibliotecas, deployment pendente).
check_reboot() {
    local k
    k="$(uname -r)"
    [[ -f /var/run/reboot-required || -f /run/reboot-needed ]] && REBOOT_NEEDED=1
    # Se os módulos do kernel em execução já não existem, o kernel foi substituído.
    [[ -d /usr/lib/modules/$k || -d /lib/modules/$k ]] || REBOOT_NEEDED=1
    case "$SYSTEM" in
        ostree)
            rpm-ostree status --pending-exit-77 >/dev/null 2>&1
            [[ $? -eq 77 ]] && REBOOT_NEEDED=1 ;;
        fedora|yum)
            has needs-restarting && { needs-restarting -r >/dev/null 2>&1 || REBOOT_NEEDED=1; } ;;
    esac
}

# ------------------------------------------
# Tarefas
# ------------------------------------------

# [1] Atualiza os pacotes do sistema conforme a distribuição detetada.
update_system() {
    info "${BLUE}[1] Atualizar sistema operativo${NC}"
    local rc=0 dnf aur

    case "$SYSTEM" in
        ostree)
            srun rpm-ostree upgrade || rc=1 ;;
        fedora)
            dnf="$(dnf_cmd)"
            srun "$dnf" upgrade --refresh -y || rc=1 ;;
        yum)
            srun yum update -y || rc=1 ;;
        debian)
            srun apt-get update \
                && srun env DEBIAN_FRONTEND=noninteractive apt-get full-upgrade -y \
                       -o Dpkg::Options::=--force-confold -o Dpkg::Options::=--force-confdef \
                || rc=1 ;;
        arch)
            srun pacman -Syu --noconfirm || rc=1
            # Pacotes AUR: só em modo interativo, para poderes rever os PKGBUILD.
            for aur in paru yay; do
                if has "$aur"; then
                    (( ASSUME_YES )) || { confirm "Atualizar também os pacotes do AUR com $aur?" \
                        && { run "$aur" -Sua || rc=1; }; }
                    break
                fi
            done ;;
        opensuse)
            srun zypper --non-interactive refresh || rc=1
            case "$DISTRO_ID" in
                *tumbleweed*|*slowroll*) srun zypper --non-interactive dist-upgrade || rc=1 ;;
                *)                       srun zypper --non-interactive update || rc=1 ;;
            esac ;;
        alpine)
            srun apk update && srun apk upgrade || rc=1 ;;
        void)
            srun xbps-install -Syu || rc=1 ;;
        gentoo)
            srun emerge --sync \
                && srun emerge --update --deep --newuse --ask=n @world || rc=1 ;;
        mageia)
            srun urpmi --auto-update --auto || rc=1 ;;
        solus)
            srun eopkg upgrade -y || rc=1 ;;
        nixos)
            srun nixos-rebuild switch --upgrade || rc=1 ;;
        *)
            info "${RED}Sistema não suportado.${NC}"
            return 1 ;;
    esac

    if (( rc == 0 )); then log "Atualização do sistema concluída."
    else log "Atualização do sistema terminou com erros."; fi
    return $rc
}

# [2] Atualiza aplicações: Flatpak, Snap, Homebrew e pipx (os que existirem).
update_apps() {
    info "${BLUE}[2] Atualizar aplicações${NC}"
    local rc=0 found=0

    if has flatpak; then
        found=1; echo "-- Flatpak"
        run flatpak update -y --noninteractive || rc=1
        run flatpak uninstall --unused -y --noninteractive || rc=1
    fi
    if has snap; then
        found=1; echo "-- Snap"
        srun snap refresh || rc=1
    fi
    if has brew; then
        found=1; echo "-- Homebrew"
        run brew update && run brew upgrade && run brew cleanup || rc=1
    fi
    if has pipx; then
        found=1; echo "-- pipx"
        run pipx upgrade-all || rc=1
    fi

    (( found )) || echo "Nenhum gestor de aplicações (Flatpak, Snap, Homebrew, pipx) instalado."
    (( rc == 0 )) && log "Aplicações atualizadas." || log "Atualização de aplicações terminou com erros."
    return $rc
}

# Lista as pastas onde o Proton-GE pode ser instalado (Steam e Heroic), sem duplicados.
find_proton_dirs() {
    local root real d seen=""
    local steam_roots=(
        "$HOME/.local/share/Steam"                                   # Steam nativo.
        "$HOME/.steam/root"                                          # Atalho do Steam nativo.
        "$HOME/.var/app/com.valvesoftware.Steam/.local/share/Steam"  # Steam em Flatpak.
        "$HOME/.var/app/com.valvesoftware.Steam/data/Steam"          # Variante em Flatpak.
        "$HOME/snap/steam/common/.local/share/Steam"                 # Steam em Snap.
    )
    local heroic_roots=(
        "$HOME/.config/heroic"                                       # Heroic nativo/AppImage.
        "$HOME/.var/app/com.heroicgameslauncher.hgl/config/heroic"   # Heroic em Flatpak.
    )

    for root in "${steam_roots[@]}"; do
        [[ -d $root ]] || continue
        real="$(readlink -f "$root")"; d="$real/compatibilitytools.d"
        case "$seen" in *"|$d|"*) continue ;; esac
        seen+="|$d|"; echo "$d"
    done
    for root in "${heroic_roots[@]}"; do
        [[ -d $root ]] || continue
        real="$(readlink -f "$root")"; d="$real/tools/proton"
        case "$seen" in *"|$d|"*) continue ;; esac
        seen+="|$d|"; echo "$d"
    done
}

# Obtém o nome da última versão do Proton-GE (ex.: GE-Proton10-25).
latest_proton_tag() {
    local tag
    # O redirecionamento de /releases/latest não tem limite de pedidos.
    tag="$(curl -fsSL --retry 3 -o /dev/null -w '%{url_effective}' \
           "https://github.com/$PROTON_REPO/releases/latest" | sed -n 's#.*/tag/\([^/]*\)$#\1#p')"
    if [[ -z $tag ]]; then
        tag="$(curl -fsSL --retry 3 "https://api.github.com/repos/$PROTON_REPO/releases/latest" \
               | sed -n 's/.*"tag_name": *"\([^"]*\)".*/\1/p' | head -n1)"
    fi
    echo "$tag"
}

# [3] Instala ou atualiza o Proton-GE no Steam e no Heroic.
update_proton() {
    info "${BLUE}[3] Atualizar Proton-GE (Steam/Heroic)${NC}"
    local dep tag tmp dir stage extracted v rc=0 downloaded=0
    local -a dirs=() versions=() old=() prog=(-sS)
    [[ -t 1 ]] && prog=(--progress-bar)

    for dep in curl tar sha512sum; do
        if ! has "$dep"; then
            info "${RED}Falta o comando '$dep'; não é possível atualizar o Proton.${NC}"
            return 1
        fi
    done

    mapfile -t dirs < <(find_proton_dirs)
    if (( ${#dirs[@]} == 0 )); then
        echo "Steam/Heroic não encontrados (nativo, Flatpak ou Snap)."
        return 0
    fi

    tag="$(latest_proton_tag)"
    if [[ -z $tag ]]; then
        info "${RED}Não foi possível obter a última versão do Proton-GE.${NC}"
        log "Falha ao consultar a última versão do Proton-GE."
        return 1
    fi
    echo "Última versão do Proton-GE: $tag"
    pgrep -x steam >/dev/null 2>&1 \
        && info "${YELLOW}O Steam está aberto; reinicia-o para ver a nova versão.${NC}"

    tmp="$(make_tmp)" || return 1
    local base="https://github.com/$PROTON_REPO/releases/download/$tag"

    for dir in "${dirs[@]}"; do
        if [[ -d "$dir/$tag" ]]; then
            echo "$tag já instalado em: $dir"
        else
            # Transfere e verifica uma única vez, mesmo com várias instalações.
            if (( ! downloaded )); then
                echo "A transferir $tag..."
                if ! curl -fL "${prog[@]}" --retry 3 -o "$tmp/$tag.tar.gz" "$base/$tag.tar.gz" \
                   || ! curl -fsSL --retry 3 -o "$tmp/$tag.sha512sum" "$base/$tag.sha512sum"; then
                    info "${RED}Falha na transferência do Proton-GE.${NC}"
                    log "Falha na transferência do $tag."
                    return 1
                fi
                echo "A verificar integridade..."
                if ! ( cd "$tmp" && sha512sum -c "$tag.sha512sum" >/dev/null 2>&1 ); then
                    info "${RED}Soma de verificação inválida; instalação cancelada.${NC}"
                    log "Soma de verificação inválida para $tag."
                    return 1
                fi
                downloaded=1
            fi

            # Extrai para uma pasta temporária e só depois move (instalação atómica).
            mkdir -p "$dir" || { rc=1; continue; }
            stage="$dir/.$tag.partial"
            rm -rf "$stage"; mkdir -p "$stage"
            echo "A instalar em: $dir"
            if tar -xzf "$tmp/$tag.tar.gz" -C "$stage"; then
                extracted=("$stage"/*/)
                if [[ -d ${extracted[0]} ]] && mv "${extracted[0]%/}" "$dir/$tag"; then
                    log "Proton-GE $tag instalado em $dir."
                else
                    rc=1; log "Pacote do Proton-GE com estrutura inesperada em $dir."
                fi
            else
                rc=1; info "${RED}Falha ao extrair o Proton-GE em $dir.${NC}"
            fi
            rm -rf "$stage"
        fi

        # Oferece remover versões antigas, mantendo as $PROTON_KEEP mais recentes.
        # Em modo --yes nunca remove, porque há jogos que podem depender de versões antigas.
        versions=()
        for v in "$dir"/GE-Proton*/; do [[ -d $v ]] && versions+=("$(basename "$v")"); done
        if (( ${#versions[@]} > PROTON_KEEP )) && (( ! ASSUME_YES )); then
            mapfile -t versions < <(printf '%s\n' "${versions[@]}" | sort -V)
            old=("${versions[@]:0:${#versions[@]}-PROTON_KEEP}")
            echo "Versões antigas em $dir: ${old[*]}"
            if confirm "Remover estas versões antigas?"; then
                for v in "${old[@]}"; do rm -rf "${dir:?}/$v"; done
                log "Versões antigas do Proton-GE removidas: ${old[*]}"
            fi
        fi
    done

    (( rc == 0 )) && log "Proton-GE em dia ($tag)." || log "Atualização do Proton-GE terminou com erros."
    return $rc
}

# [4] Atualiza o firmware através do fwupd, se estiver instalado.
update_firmware() {
    info "${BLUE}[4] Atualizar firmware${NC}"
    local rc=0 r yes=()

    if ! has fwupdmgr; then
        echo "fwupd não está instalado."
        return 0
    fi
    (( ASSUME_YES )) && yes=(-y --no-reboot-check)

    # O fwupdmgr devolve 2 quando não há nada a atualizar; não é um erro.
    srun fwupdmgr refresh --force; r=$?
    (( r == 0 || r == 2 )) || rc=1
    srun fwupdmgr update "${yes[@]}"; r=$?
    (( r == 0 || r == 2 )) || rc=1

    (( rc == 0 )) && log "Verificação de firmware concluída." || log "Verificação de firmware terminou com erros."
    return $rc
}

# [5] Remove dependências órfãs e caches de pacotes.
clean_system() {
    info "${BLUE}[5] Limpeza do sistema${NC}"
    local rc=0 dnf

    case "$SYSTEM" in
        ostree)   srun rpm-ostree cleanup -m || rc=1 ;;
        fedora)   dnf="$(dnf_cmd)"
                  srun "$dnf" autoremove -y && srun "$dnf" clean all || rc=1 ;;
        yum)      srun yum autoremove -y && srun yum clean all || rc=1 ;;
        debian)   srun apt-get autoremove -y && srun apt-get autoclean || rc=1 ;;
        arch)     if has paccache; then srun paccache -rk2 || rc=1
                  else echo "paccache não encontrado (pacote pacman-contrib); cache mantida."; fi ;;
        opensuse) srun zypper --non-interactive clean --all || rc=1 ;;
        alpine)   srun apk cache clean || true ;;   # Falha se a cache não estiver ativa; é inofensivo.
        void)     srun xbps-remove -Oo -y || rc=1 ;;
        gentoo)   echo "Gentoo: executa 'emerge --depclean' manualmente após rever a lista." ;;
        mageia)   srun urpme --auto --auto-orphans || rc=1 ;;
        solus)    srun eopkg delete-cache || rc=1 ;;
        nixos)    srun nix-collect-garbage --delete-older-than 30d || rc=1 ;;
        *)        echo "Limpeza não suportada neste sistema." ;;
    esac

    # Reduz os registos do systemd a 30 dias.
    has journalctl && { srun journalctl --vacuum-time=30d >/dev/null || rc=1; }

    (( rc == 0 )) && log "Limpeza concluída." || log "Limpeza terminou com erros."
    return $rc
}

# [6] Mostra informações do sistema, armazenamento, gestores e Proton instalado.
diagnostic() {
    info "${BLUE}[6] Diagnóstico${NC}"
    local cmd d v found=0

    echo "Sistema: $DISTRO_NAME ($SYSTEM)"
    echo "Kernel: $(uname -r)"
    echo "Arquitetura: $(uname -m)"
    echo "Utilizador: ${USER:-$(id -un)}"
    echo "Espaço disponível:"
    df -h /
    echo
    echo "Gestores instalados:"
    for cmd in rpm-ostree dnf5 dnf yum apt-get pacman paru yay zypper apk xbps-install \
               emerge urpmi eopkg nixos-rebuild flatpak snap brew pipx fwupdmgr; do
        has "$cmd" && echo "[OK] $cmd"
    done

    echo
    echo "Proton-GE instalado:"
    while IFS= read -r d; do
        for v in "$d"/GE-Proton*/; do
            [[ -d $v ]] || continue
            echo "  $(basename "$v")  ($d)"
            found=1
        done
    done < <(find_proton_dirs)
    (( found )) || echo "  Nenhum"

    check_reboot
    echo
    (( REBOOT_NEEDED )) && echo "Reinício pendente: sim" || echo "Reinício pendente: não"
}

# Mostra o resultado de cada tarefa executada e avisa se é preciso reiniciar.
print_summary() {
    (( ${#TASK_NAMES[@]} )) || return 0
    local i
    echo
    info "${BLUE}Resumo${NC}"
    for i in "${!TASK_NAMES[@]}"; do
        if (( TASK_STATUS[i] == 0 )); then
            info "  ${GREEN}[OK]${NC}   ${TASK_NAMES[i]}"
        else
            info "  ${RED}[ERRO]${NC} ${TASK_NAMES[i]}"
        fi
    done
    check_reboot
    (( REBOOT_NEEDED )) && info "\n${YELLOW}É necessário reiniciar para concluir as atualizações.${NC}"
    echo "Relatório: $LOG"
}

# [7] Executa todas as tarefas por ordem e mostra o resumo.
full_update() {
    confirm "Iniciar atualização completa?" || return 0

    log "Início da atualização completa."
    run_task "Sistema operativo" update_system
    run_task "Aplicações"        update_apps
    run_task "Proton-GE"         update_proton
    run_task "Firmware"          update_firmware
    run_task "Limpeza"           clean_system
    log "Atualização completa terminada."

    print_summary
}

# ------------------------------------------
# Interface
# ------------------------------------------

usage() {
    cat <<EOF
AUTOUPDATE MANAGER v$APPVERSION

Sem argumentos abre o menu interativo.

Opções (podem combinar-se; executam pela ordem indicada):
  -a, --tudo          Atualização completa (sistema, aplicações, Proton, firmware, limpeza)
      --sistema       Atualizar o sistema operativo
      --apps          Atualizar Flatpak, Snap, Homebrew e pipx
      --proton        Atualizar o Proton-GE (Steam/Heroic)
      --firmware      Atualizar firmware (fwupd)
      --limpar        Limpar caches e pacotes órfãos
      --diagnostico   Mostrar diagnóstico
  -y, --yes           Não fazer perguntas (ideal para tarefas agendadas)
  -h, --ajuda         Mostrar esta ajuda

Exemplo: $0 --tudo --yes
EOF
}

# Interpreta os argumentos; os pedidos ficam em REQUESTS.
REQUESTS=()
while (( $# )); do
    case "$1" in
        -a|--tudo|--all) REQUESTS+=(full_update) ;;
        --sistema)       REQUESTS+=(update_system) ;;
        --apps)          REQUESTS+=(update_apps) ;;
        --proton)        REQUESTS+=(update_proton) ;;
        --firmware)      REQUESTS+=(update_firmware) ;;
        --limpar)        REQUESTS+=(clean_system) ;;
        --diagnostico)   REQUESTS+=(diagnostic) ;;
        -y|--yes)        ASSUME_YES=1 ;;
        -h|--ajuda|--help) usage; exit 0 ;;
        *) echo "Opção desconhecida: $1"; usage; exit 1 ;;
    esac
    shift
done

# Impede a execução como root; os comandos administrativos usam sudo.
if [[ $EUID -eq 0 ]]; then
    echo "Não executes esta aplicação como root."
    exit 1
fi
if ! has sudo; then
    echo "O comando sudo não está disponível neste sistema."
    exit 1
fi

# Impede duas instâncias em simultâneo (dois gestores de pacotes ao mesmo tempo).
if has flock; then
    exec 9>"${XDG_RUNTIME_DIR:-/tmp}/autoupdate.lock"
    flock -n 9 || { echo "Já existe outra instância do AutoUpdate em execução."; exit 1; }
fi

trap cleanup EXIT
trap 'echo; log "Interrompido pelo utilizador."; exit 130' INT TERM

detect_system

# Modo não interativo: executa o que foi pedido e termina.
if (( ${#REQUESTS[@]} )); then
    for fn in "${REQUESTS[@]}"; do
        case "$fn" in
            full_update) full_update ;;
            update_system) run_task "Sistema operativo" update_system ;;
            update_apps)   run_task "Aplicações" update_apps ;;
            update_proton) run_task "Proton-GE" update_proton ;;
            update_firmware) run_task "Firmware" update_firmware ;;
            clean_system)  run_task "Limpeza" clean_system ;;
            diagnostic)    diagnostic ;;
        esac
    done
    # Para pedidos soltos (sem --tudo) mostra também o resumo.
    [[ " ${REQUESTS[*]} " == *" full_update "* ]] || print_summary
    # Termina com erro se alguma tarefa falhou (útil para cron/systemd).
    for s in "${TASK_STATUS[@]}"; do (( s != 0 )) && exit 1; done
    exit 0
fi

# Modo interativo: menu até o utilizador escolher sair.
while true; do
    header
    echo "1 - Atualizar sistema operativo"
    echo "2 - Atualizar aplicações (Flatpak, Snap, Homebrew, pipx)"
    echo "3 - Atualizar Proton-GE (Steam/Heroic)"
    echo "4 - Atualizar firmware"
    echo "5 - Limpar sistema"
    echo "6 - Diagnóstico"
    echo "7 - Atualização completa"
    echo "0 - Sair"
    echo
    read -rp "Escolhe uma opção: " option || exit 0

    case "$option" in
        1) run_task "Sistema operativo" update_system ;;
        2) run_task "Aplicações" update_apps ;;
        3) run_task "Proton-GE" update_proton ;;
        4) run_task "Firmware" update_firmware ;;
        5) run_task "Limpeza" clean_system ;;
        6) diagnostic ;;
        7) full_update ;;
        0) exit 0 ;;
        *) echo "Opção inválida." ;;
    esac

    echo
    read -rp "Pressiona ENTER para continuar..." || exit 0
done