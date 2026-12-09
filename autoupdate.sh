#!/usr/bin/env bash

# ==========================================
# AUTOUPDATE MANAGER
# Atualizador automático do computador
# ==========================================

VERSION="1.0"
LOG="$HOME/autoupdate.log"

# Cores
GREEN='\033[0;32m'
RED='\033[0;31m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

# Verificar permissões
if [[ $EUID -eq 0 ]]; then
    echo "Não executes esta aplicação como root."
    exit 1
fi

# Registar operações
log() {
    echo "[$(date '+%d/%m/%Y %H:%M:%S')] $1" \
    | tee -a "$LOG"
}

# Título
header() {
    clear
    echo "======================================"
    echo "       AUTOUPDATE MANAGER v$VERSION"
    echo "======================================"
    echo
}

# Detetar distribuição
detect_system() {
    if command -v rpm-ostree >/dev/null 2>&1; then
        SYSTEM="ostree"
    elif command -v dnf5 >/dev/null 2>&1; then
        SYSTEM="fedora"
    elif command -v dnf >/dev/null 2>&1; then
        SYSTEM="fedora"
    elif command -v apt >/dev/null 2>&1; then
        SYSTEM="debian"
    else
        SYSTEM="unknown"
    fi

    log "Sistema detetado: $SYSTEM"
}

# Atualizar sistema
update_system() {
    echo -e "${BLUE}[1] Atualizar sistema${NC}"

    case "$SYSTEM" in
        ostree)
            rpm-ostree upgrade
            ;;
        fedora)
            if command -v dnf5 >/dev/null 2>&1; then
                sudo dnf5 upgrade --refresh -y
            else
                sudo dnf upgrade --refresh -y
            fi
            ;;
        debian)
            sudo apt update
            sudo apt upgrade -y
            ;;
        *)
            echo -e "${RED}Sistema não suportado.${NC}"
            return 1
            ;;
    esac

    log "Atualização do sistema concluída."
}

# Atualizar Flatpak
update_flatpak() {
    echo -e "${BLUE}[2] Atualizar Flatpak${NC}"

    if command -v flatpak >/dev/null 2>&1; then
        flatpak update -y
        log "Flatpak atualizado."
    else
        echo "Flatpak não instalado."
    fi
}

# Atualizar firmware
update_firmware() {
    echo -e "${BLUE}[3] Verificar firmware${NC}"

    if command -v fwupdmgr >/dev/null 2>&1; then
        sudo fwupdmgr refresh --force
        sudo fwupdmgr update
        log "Verificação de firmware concluída."
    else
        echo "fwupd não está instalado."
    fi
}

# Limpeza
clean_system() {
    echo -e "${BLUE}[4] Limpeza do sistema${NC}"

    case "$SYSTEM" in
        fedora)
            if command -v dnf5 >/dev/null 2>&1; then
                sudo dnf5 clean all
            else
                sudo dnf clean all
            fi
            ;;
        debian)
            sudo apt autoremove -y
            sudo apt autoclean
            ;;
        ostree)
            echo "Limpeza de pacotes gerida pelo sistema imutável."
            ;;
    esac

    log "Limpeza concluída."
}

# Diagnóstico
diagnostic() {
    echo -e "${BLUE}[5] Diagnóstico${NC}"

    echo "Sistema: $SYSTEM"
    echo "Kernel: $(uname -r)"
    echo "Arquitetura: $(uname -m)"
    echo "Utilizador: $USER"
    echo "Espaço disponível:"

    df -h /

    echo
    echo "Gestores de pacotes:"

    for cmd in rpm-ostree dnf5 dnf apt flatpak fwupdmgr; do
        if command -v "$cmd" >/dev/null 2>&1; then
            echo "[OK] $cmd"
        fi
    done
}

# Atualização completa
full_update() {
    echo -e "${YELLOW}Iniciar atualização completa? (s/n)${NC}"
    read -r answer

    if [[ "$answer" != "s" && "$answer" != "S" ]]; then
        return
    fi

    log "Início da atualização completa."

    update_system
    update_flatpak
    update_firmware
    clean_system

    log "Atualização completa terminada."

    echo
    echo -e "${GREEN}Processo terminado!${NC}"
    echo "Relatório: $LOG"
}

# Menu principal
detect_system

while true; do
    header

    echo "1 - Atualizar sistema"
    echo "2 - Atualizar Flatpak"
    echo "3 - Atualizar firmware"
    echo "4 - Limpar sistema"
    echo "5 - Diagnóstico"
    echo "6 - Atualização completa"
    echo "0 - Sair"
    echo
    read -rp "Escolhe uma opção: " option

    case "$option" in
        1) update_system ;;
        2) update_flatpak ;;
        3) update_firmware ;;
        4) clean_system ;;
        5) diagnostic ;;
        6) full_update ;;
        0) exit 0 ;;
        *) echo "Opção inválida." ;;
    esac

    echo
    read -rp "Pressiona ENTER para continuar..."
done

