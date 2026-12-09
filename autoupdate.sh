#!/usr/bin/env bash

# ==========================================
# AUTOUPDATE MANAGER
# Atualizador automático do computador
# Apresenta um menu para atualizar e diagnosticar o sistema.
# ==========================================

# Versão apresentada no cabeçalho do programa.
VERSION="1.0"
# Caminho do ficheiro onde são guardadas as operações.
LOG="$HOME/autoupdate.log"

# Códigos ANSI usados para colorir as mensagens no terminal.
GREEN='\033[0;32m'
RED='\033[0;31m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

# Impede a execução como root; os comandos administrativos usam sudo.
if [[ $EUID -eq 0 ]]; then
    echo "Não executes esta aplicação como root."
    exit 1
fi

# Acrescenta uma mensagem com data e hora ao log e também a mostra no terminal.
log() {
    echo "[$(date '+%d/%m/%Y %H:%M:%S')] $1" \
    | tee -a "$LOG"
}

# Limpa o terminal e apresenta o título e a versão da aplicação.
header() {
    clear
    echo "======================================"
    echo "       AUTOUPDATE MANAGER v$VERSION"
    echo "======================================"
    echo
}

# Identifica o gestor de sistema disponível para escolher os comandos adequados.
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

# Atualiza os pacotes do sistema conforme a distribuição detetada.
update_system() {
    echo -e "${BLUE}[1] Atualizar sistema${NC}"

    case "$SYSTEM" in
        ostree)
            # Em sistemas imutáveis, inicia uma atualização através do rpm-ostree.
            rpm-ostree upgrade
            ;;
        fedora)
            # Prefere dnf5 quando disponível; caso contrário, utiliza dnf.
            if command -v dnf5 >/dev/null 2>&1; then
                sudo dnf5 upgrade --refresh -y
            else
                sudo dnf upgrade --refresh -y
            fi
            ;;
        debian)
            # Atualiza os índices de pacotes e instala as atualizações disponíveis.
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

# Atualiza aplicações Flatpak quando o respetivo comando está instalado.
update_flatpak() {
    echo -e "${BLUE}[2] Atualizar Flatpak${NC}"

    if command -v flatpak >/dev/null 2>&1; then
        # A opção -y confirma automaticamente as operações de atualização.
        flatpak update -y
        log "Flatpak atualizado."
    else
        echo "Flatpak não instalado."
    fi
}

# Atualiza o catálogo de firmware e instala atualizações compatíveis, se disponíveis.
update_firmware() {
    echo -e "${BLUE}[3] Verificar firmware${NC}"

    if command -v fwupdmgr >/dev/null 2>&1; then
        # Atualiza os metadados e, em seguida, executa a atualização do firmware.
        sudo fwupdmgr refresh --force
        sudo fwupdmgr update
        log "Verificação de firmware concluída."
    else
        echo "fwupd não está instalado."
    fi
}

# Remove dados de pacotes desnecessários usando as ferramentas da distribuição.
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
            # Remove dependências já não necessárias e limpa a cache local.
            sudo apt autoremove -y
            sudo apt autoclean
            ;;
        ostree)
            echo "Limpeza de pacotes gerida pelo sistema imutável."
            ;;
    esac

    log "Limpeza concluída."
}

# Mostra informações básicas do sistema, do armazenamento e dos gestores instalados.
diagnostic() {
    echo -e "${BLUE}[5] Diagnóstico${NC}"

    echo "Sistema: $SYSTEM"
    echo "Kernel: $(uname -r)"
    echo "Arquitetura: $(uname -m)"
    echo "Utilizador: $USER"
    echo "Espaço disponível:"

    # Apresenta o espaço utilizado e disponível na partição raiz.
    df -h /

    echo
    echo "Gestores de pacotes:"

    # Lista apenas os comandos de gestão de pacotes que estão disponíveis.
    for cmd in rpm-ostree dnf5 dnf apt flatpak fwupdmgr; do
        if command -v "$cmd" >/dev/null 2>&1; then
            echo "[OK] $cmd"
        fi
    done
}

# Pede confirmação e executa, por ordem, as tarefas de atualização e limpeza.
full_update() {
    echo -e "${YELLOW}Iniciar atualização completa? (s/n)${NC}"
    read -r answer

    if [[ "$answer" != "s" && "$answer" != "S" ]]; then
        return
    fi

    log "Início da atualização completa."

    # Cada função trata a respetiva tarefa e regista o resultado no log.
    update_system
    update_flatpak
    update_firmware
    clean_system

    log "Atualização completa terminada."

    echo
    echo -e "${GREEN}Processo terminado!${NC}"
    echo "Relatório: $LOG"
}

# Deteta o sistema uma vez antes de apresentar o menu interativo.
detect_system

# Mantém o menu disponível até o utilizador escolher a opção de saída.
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

    # Encaminha a opção escolhida para a tarefa correspondente.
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

