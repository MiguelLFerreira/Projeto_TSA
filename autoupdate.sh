#!/usr/bin/env bash

# ==========================================
# AUTOUPDATE MANAGER
# Atualizador automático do computador
# Apresenta um menu para atualizar e diagnosticar o sistema.
# ==========================================

# Versão apresentada no cabeçalho do programa.
VERSION="1.1" # Valor mostrado pelo cabeçalho.
# Caminho do ficheiro onde são guardadas as operações.
LOG="$HOME/autoupdate.log" # Guarda o registo na pasta pessoal do utilizador.

# Códigos ANSI usados para colorir as mensagens no terminal.
GREEN='\033[0;32m' # Define a cor verde.
RED='\033[0;31m' # Define a cor vermelha.
YELLOW='\033[1;33m' # Define a cor amarela.
BLUE='\033[0;34m' # Define a cor azul.
NC='\033[0m' # Repõe a cor normal do terminal.

# Impede a execução como root; os comandos administrativos usam sudo.
if [[ $EUID -eq 0 ]]; then # Verifica se o utilizador efetivo é root.
    echo "Não executes esta aplicação como root." # Explica por que a execução será interrompida.
    exit 1 # Termina com estado de erro.
fi

# Acrescenta uma mensagem com data e hora ao log e também a mostra no terminal.
log() { # Define a função comum de registo de mensagens.
    echo "[$(date '+%d/%m/%Y %H:%M:%S')] $1" \
    | tee -a "$LOG"
}

# Limpa o terminal e apresenta o título e a versão da aplicação.
header() { # Define a função que redesenha o cabeçalho.
    clear # Limpa o terminal.
    echo "======================================" # Desenha a margem superior.
    echo "       AUTOUPDATE MANAGER v$VERSION" # Mostra o nome e a versão.
    echo "======================================" # Desenha a margem inferior.
    echo # Acrescenta uma linha em branco.
}

# Identifica a distribuição pelo /etc/os-release e o gestor de pacotes utilizado.
detect_system() { # Define a função que identifica a distribuição e o gestor de pacotes.
    # Variáveis temporárias usadas para guardar os dados da distribuição.
    local os_name="" os_id="" os_like="" # Cria variáveis locais para os dados do sistema.

    # Consulta o ficheiro padrão de identificação do sistema operativo.
    if [[ -r /etc/os-release ]]; then # Verifica se os dados da distribuição podem ser lidos.
        # shellcheck disable=SC1091
        . /etc/os-release # Carrega as variáveis definidas pelo sistema operativo.
        os_name="${PRETTY_NAME:-${NAME:-Desconhecida}}" # Obtém o nome legível ou usa um valor alternativo.
        os_id="${ID:-}" # Obtém o identificador curto da distribuição.
        os_like="${ID_LIKE:-}" # Obtém identificadores de distribuições compatíveis.
    else
        os_name="Desconhecida" # Define um nome alternativo se não houver ficheiro de identificação.
    fi

    # Guarda o nome legível da distribuição para utilização posterior.
    DISTRO_NAME="$os_name" # Guarda o nome para o registo e outras mensagens.

    # Verifica primeiro sistemas baseados em rpm-ostree.
    if command -v rpm-ostree >/dev/null 2>&1; then # Verifica se existe o gestor rpm-ostree.
        SYSTEM="ostree" # Seleciona o modo de atualização para sistemas imutáveis.

    # Identifica o tipo de sistema pelas informações de ID e distribuições relacionadas.
    case "$os_id|$os_like" in # Compara os identificadores com as famílias suportadas.
        *fedora*|*rhel*|*centos*|*rocky*|*almalinux*|*oracle*)
            # Preferência por DNF5 ou DNF, conforme a disponibilidade.
            if command -v dnf5 >/dev/null 2>&1 || command -v dnf >/dev/null 2>&1; then # Procura DNF moderno.
                SYSTEM="fedora" # Define o tipo Fedora quando DNF está disponível.
            elif command -v yum >/dev/null 2>&1; then # Caso contrário, procura YUM.
                SYSTEM="yum" # Define o tipo YUM.
            fi
            ;;
        *debian*|*ubuntu*|*linuxmint*|*pop*|*kali*)
            SYSTEM="debian" # Seleciona os comandos da família Debian.
            ;;
        *arch*|*manjaro*|*endeavouros*|*artix*)
            SYSTEM="arch" # Seleciona os comandos da família Arch.
            ;;
        *opensuse*|*suse*|*sles*)
            SYSTEM="opensuse" # Seleciona os comandos da família SUSE.
            ;;
        *alpine*)
            SYSTEM="alpine" # Seleciona os comandos de Alpine.
            ;;
        *void*)
            SYSTEM="void" # Seleciona os comandos de Void.
            ;;
        *gentoo*)
            SYSTEM="gentoo" # Seleciona os comandos de Gentoo.
            ;;
        *mageia*)
            SYSTEM="mageia" # Seleciona os comandos de Mageia.
            ;;
        *solus*)
            SYSTEM="solus" # Seleciona os comandos de Solus.
            ;;
        *)
            if command -v dnf5 >/dev/null 2>&1 || command -v dnf >/dev/null 2>&1; then # Procura DNF como alternativa ao ID.
                SYSTEM="fedora" # Assume o fluxo Fedora.
            elif command -v yum >/dev/null 2>&1; then # Procura YUM.
                SYSTEM="yum" # Assume o fluxo YUM.
            elif command -v apt >/dev/null 2>&1; then # Procura APT.
                SYSTEM="debian" # Assume o fluxo Debian.
            elif command -v pacman >/dev/null 2>&1; then # Procura pacman.
                SYSTEM="arch" # Assume o fluxo Arch.
            elif command -v zypper >/dev/null 2>&1; then # Procura zypper.
                SYSTEM="opensuse" # Assume o fluxo openSUSE.
            elif command -v apk >/dev/null 2>&1; then # Procura apk.
                SYSTEM="alpine" # Assume o fluxo Alpine.
            elif command -v xbps-install >/dev/null 2>&1; then # Procura o instalador XBPS.
                SYSTEM="void" # Assume o fluxo Void.
            elif command -v emerge >/dev/null 2>&1; then # Procura emerge.
                SYSTEM="gentoo" # Assume o fluxo Gentoo.
            elif command -v urpmi >/dev/null 2>&1; then # Procura urpmi.
                SYSTEM="mageia" # Assume o fluxo Mageia.
            elif command -v eopkg >/dev/null 2>&1; then # Procura eopkg.
                SYSTEM="solus" # Assume o fluxo Solus.
            else
                SYSTEM="unknown" # Marca o sistema como não identificado.
            fi
            ;;
    esac
    fi

    log "Sistema detetado: $DISTRO_NAME ($SYSTEM)" # Regista a distribuição identificada.
}

# Atualiza os pacotes do sistema conforme a distribuição detetada.
update_system() { # Define a função de atualização do sistema operativo.
    echo -e "${BLUE}[1] Atualizar sistema${NC}" # Mostra a tarefa atual com cor azul.

    case "$SYSTEM" in # Escolhe os comandos conforme o tipo de sistema.
        ostree)
            # Em sistemas imutáveis, inicia uma atualização através do rpm-ostree.
            rpm-ostree upgrade # Prepara as atualizações do sistema rpm-ostree.
            ;;
        fedora)
            # Prefere dnf5 quando disponível; caso contrário, utiliza dnf.
            if command -v dnf5 >/dev/null 2>&1; then
                sudo dnf5 upgrade --refresh -y # Atualiza metadados e pacotes com DNF5.
            else
                sudo dnf upgrade --refresh -y # Atualiza metadados e pacotes com DNF.
            fi
            ;;
        yum)
            sudo yum update -y # Atualiza pacotes com YUM sem pedir confirmação.
            ;;
        debian)
            # Atualiza os índices de pacotes e instala as atualizações disponíveis.
            sudo apt update # Atualiza a lista local de pacotes disponíveis.
            sudo apt upgrade -y # Instala as atualizações disponíveis.
            ;;
        arch)
            sudo pacman -Syu --noconfirm # Sincroniza repositórios e atualiza o Arch.
            ;;
        opensuse)
            sudo zypper refresh # Atualiza os metadados dos repositórios.
            sudo zypper update -y # Instala as atualizações disponíveis.
            ;;
        alpine)
            sudo apk update # Atualiza o índice dos pacotes Alpine.
            sudo apk upgrade # Atualiza os pacotes instalados.
            ;;
        void)
            sudo xbps-install -Syu # Sincroniza repositórios e atualiza o Void.
            ;;
        gentoo)
            sudo emerge --sync # Sincroniza a árvore de pacotes Gentoo.
            sudo emerge --update --deep --newuse --ask=n @world # Atualiza o conjunto world e dependências.
            ;;
        mageia)
            sudo urpmi --auto-update # Atualiza os pacotes Mageia automaticamente.
            ;;
        solus)
            sudo eopkg upgrade -y # Atualiza os pacotes Solus sem confirmação.
            ;;
        *)
            echo -e "${RED}Sistema não suportado.${NC}" # Avisa que não há comandos de atualização definidos.
            return 1 # Devolve estado de erro à função.
            ;;
    esac

    log "Atualização do sistema concluída." # Regista a conclusão da tarefa.
}

# Atualiza aplicações Flatpak quando o respetivo comando está instalado.
update_flatpak() { # Define a função de atualização do Flatpak.
    echo -e "${BLUE}[2] Atualizar Flatpak${NC}" # Mostra a tarefa atual com cor azul.

    if command -v flatpak >/dev/null 2>&1; then # Verifica se Flatpak está instalado.
        # A opção -y confirma automaticamente as operações de atualização.
        flatpak update -y # Atualiza aplicações e runtimes Flatpak.
        log "Flatpak atualizado." # Regista a conclusão da atualização.
    else
        echo "Flatpak não instalado." # Informa que não há Flatpak disponível.
    fi
}

# Atualiza o catálogo de firmware e instala atualizações compatíveis, se disponíveis.
update_firmware() { # Define a função de verificação e atualização de firmware.
    echo -e "${BLUE}[3] Verificar firmware${NC}" # Mostra a tarefa atual com cor azul.

    if command -v fwupdmgr >/dev/null 2>&1; then # Confirma que fwupdmgr está instalado.
        # Atualiza os metadados e, em seguida, executa a atualização do firmware.
        sudo fwupdmgr refresh --force # Atualiza à força os metadados de firmware.
        sudo fwupdmgr update # Procura e instala atualizações compatíveis.
        log "Verificação de firmware concluída." # Regista a conclusão da tarefa.
    else
        echo "fwupd não está instalado." # Informa que o utilitário não está disponível.
    fi
}

# Remove dados de pacotes desnecessários usando as ferramentas da distribuição.
clean_system() { # Define a função de limpeza de dados de pacotes.
    echo -e "${BLUE}[4] Limpeza do sistema${NC}" # Mostra a tarefa atual com cor azul.

    case "$SYSTEM" in # Seleciona a limpeza adequada ao sistema.
        fedora)
            if command -v dnf5 >/dev/null 2>&1; then # Verifica se a versão DNF5 está disponível.
                sudo dnf5 clean all # Remove a cache gerida por DNF5.
            else
                sudo dnf clean all # Remove a cache gerida por DNF.
            fi
            ;;
        debian)
            # Remove dependências já não necessárias e limpa a cache local.
            sudo apt autoremove -y # Remove dependências que já não são necessárias.
            sudo apt autoclean # Limpa ficheiros de pacotes obsoletos da cache.
            ;;
        ostree)
            echo "Limpeza de pacotes gerida pelo sistema imutável." # Explica que a limpeza é controlada pelo sistema.
            ;;
    esac

    log "Limpeza concluída." # Regista o fim da limpeza.
}

# Mostra informações básicas do sistema, do armazenamento e dos gestores instalados.
diagnostic() { # Define a função que apresenta informações de diagnóstico.
    echo -e "${BLUE}[5] Diagnóstico${NC}" # Mostra a tarefa atual com cor azul.

    echo "Sistema: $SYSTEM" # Mostra o tipo de sistema detetado.
    echo "Kernel: $(uname -r)" # Mostra a versão do kernel em execução.
    echo "Arquitetura: $(uname -m)" # Mostra a arquitetura da máquina.
    echo "Utilizador: $USER" # Mostra o nome do utilizador atual.
    echo "Espaço disponível:" # Identifica a informação de armazenamento seguinte.

    # Apresenta o espaço utilizado e disponível na partição raiz.
    df -h / # Mostra uso e espaço livre do sistema de ficheiros raiz.

    echo # Imprime uma linha vazia para separar secções.
    echo "Gestores de pacotes:" # Identifica a lista de gestores disponíveis.

    # Lista apenas os comandos de gestão de pacotes que estão disponíveis.
    for cmd in rpm-ostree dnf5 dnf apt flatpak fwupdmgr; do # Percorre os gestores que serão verificados.
        if command -v "$cmd" >/dev/null 2>&1; then # Testa se o comando atual está no PATH.
            echo "[OK] $cmd" # Assinala o gestor encontrado.
        fi
    done
}

# Pede confirmação e executa, por ordem, as tarefas de atualização e limpeza.
full_update() { # Define a função que executa todas as tarefas em sequência.
    echo -e "${YELLOW}Iniciar atualização completa? (s/n)${NC}" # Solicita confirmação antes das operações.
    read -r answer # Lê a resposta sem interpretar barras invertidas.

    if [[ "$answer" != "s" && "$answer" != "S" ]]; then # Verifica se a resposta não foi afirmativa.
        return # Cancela a função sem iniciar as atualizações.
    fi

    log "Início da atualização completa." # Regista o início da sequência.

    # Cada função trata a respetiva tarefa e regista o resultado no log.
    update_system # Atualiza os pacotes do sistema operativo.
    update_flatpak # Atualiza as aplicações Flatpak, se disponível.
    update_firmware # Verifica atualizações de firmware, se disponível.
    clean_system # Limpa dados de pacotes suportados.

    log "Atualização completa terminada." # Regista o fim da sequência.

    echo # Deixa uma linha vazia antes da mensagem final.
    echo -e "${GREEN}Processo terminado!${NC}" # Informa que a sequência terminou.
    echo "Relatório: $LOG" # Mostra o caminho do ficheiro de registo.
}

# Deteta o sistema uma vez antes de apresentar o menu interativo.
detect_system # Deteta a distribuição antes de abrir o menu.

# Mantém o menu disponível até o utilizador escolher a opção de saída.
while true; do # Repete o menu até o utilizador escolher sair.
    header # Limpa o terminal e apresenta o cabeçalho.

    echo "1 - Atualizar sistema" # Apresenta a opção de atualização do sistema.
    echo "2 - Atualizar Flatpak" # Apresenta a opção de atualização Flatpak.
    echo "3 - Atualizar firmware" # Apresenta a opção de atualização de firmware.
    echo "4 - Limpar sistema" # Apresenta a opção de limpeza.
    echo "5 - Diagnóstico" # Apresenta a opção de diagnóstico.
    echo "6 - Atualização completa" # Apresenta a opção de execução completa.
    echo "0 - Sair" # Apresenta a opção para terminar o programa.
    echo # Separa visualmente o menu do pedido de entrada.
    read -rp "Escolhe uma opção: " option # Lê a opção escolhida pelo utilizador.

    # Encaminha a opção escolhida para a tarefa correspondente.
    case "$option" in # Encaminha a entrada para a tarefa correspondente.
        1) update_system ;;
        2) update_flatpak ;;
        3) update_firmware ;;
        4) clean_system ;;
        5) diagnostic ;;
        6) full_update ;;
        0) exit 0 ;; # Termina normalmente se a opção for sair.
        *) echo "Opção inválida." ;; # Informa quando a opção não é reconhecida.
    esac

    echo # Separa a saída da tarefa do pedido seguinte.
    read -rp "Pressiona ENTER para continuar..." # Aguarda antes de redesenhar o menu.
done
