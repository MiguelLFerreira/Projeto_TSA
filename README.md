# **Projeto_TSA**

**Unidade Curricular:** Tecnologias de Scripting e Automação

**Autor:** Miguel Ferreira

## **1. Ideia do projeto**

O projeto **AutoUpdate Manager** consiste no desenvolvimento de uma ferramenta em Bash para sistemas Linux, com o objetivo de simplificar e automatizar as principais tarefas de manutenção do computador.

A aplicação funciona através de um menu interativo no terminal, permitindo ao utilizador escolher as operações que pretende realizar, sem precisar de executar manualmente vários comandos.

O principal foco é criar uma solução simples, organizada e compatível com diferentes distribuições Linux.

## **2. Funcionalidades principais**

O programa disponibiliza várias funcionalidades:

- **Atualização do sistema:** Instala as atualizações disponíveis para o sistema operativo.
- **Atualização Flatpak:** Atualiza as aplicações instaladas através do Flatpak.
- **Atualização de firmware:** Verifica e instala atualizações de firmware compatíveis.
- **Limpeza do sistema:** Remove ficheiros de cache e pacotes desnecessários.
- **Diagnóstico:** Apresenta informações sobre o sistema, kernel, arquitetura, espaço disponível e gestores de pacotes.
- **Atualização completa:** Executa automaticamente as tarefas de atualização e limpeza, após confirmação do utilizador.

Adicionalmente, possui um sistema de registo (*log*), que guarda as operações realizadas, incluindo a respetiva data e hora.

## **3. Evolução do projeto**

### **Versão 1.0 – Implementação inicial**

A primeira versão teve como objetivo desenvolver a estrutura principal da aplicação e implementar as funcionalidades básicas de atualização e manutenção.

Incluiu um menu interativo, atualização do sistema, suporte para Flatpak e firmware, limpeza, diagnóstico e registo das operações.

### **Versão 1.1 – Expansão da compatibilidade**

Nesta versão, o principal objetivo foi aumentar o número de distribuições Linux suportadas, permitindo utilizar a aplicação em diferentes sistemas operativos.

Foi iniciada a adaptação do processo de atualização aos diferentes gestores de pacotes.

### **Versão 1.2 – Deteção automática de distribuições**

A versão 1.2 melhorou o reconhecimento automático dos sistemas Linux, através da identificação da distribuição e da respetiva versão.

O programa passou a selecionar os comandos adequados ao gestor de pacotes de cada distribuição, aumentando a compatibilidade com sistemas como Fedora, Debian, Ubuntu, Arch, Manjaro, openSUSE, Alpine, Void, Gentoo, Mageia e Solus.

Foram também acrescentadas verificações relacionadas com as permissões de execução e a disponibilidade do comando `sudo`.

## **4. Tecnologias utilizadas**

O desenvolvimento do projeto utiliza principalmente:

- **Bash:** Linguagem utilizada para desenvolver o script e automatizar tarefas.
- **Terminal Linux:** Ambiente de execução e interação com o utilizador.
- **Gestores de pacotes:** Ferramentas como APT, DNF, Pacman, Zypper e outras, responsáveis pela atualização dos sistemas.
- **Flatpak:** Sistema de gestão e atualização de aplicações.
- **fwupd:** Ferramenta utilizada para gerir atualizações de firmware.
- **sudo:** Permite executar operações administrativas com as permissões necessárias.

## **5. Objetivos de aprendizagem**

Com este projeto pretende-se aplicar conhecimentos adquiridos na unidade curricular de Tecnologias de Scripting e Automação, nomeadamente:

- Desenvolvimento de scripts em Bash.
- Utilização de variáveis, funções e estruturas condicionais.
- Automatização de tarefas administrativas.
- Deteção e identificação de sistemas operativos.
- Execução de comandos externos.
- Gestão de permissões e utilização do `sudo`.
- Criação de menus interativos.
- Registo de operações e tratamento de situações de erro.

## **6. Objetivo final**

O objetivo final é desenvolver uma ferramenta de manutenção Linux que permita centralizar várias operações num único programa, reduzindo a necessidade de intervenção manual e facilitando a gestão do computador.

A evolução das diferentes versões procura tornar o AutoUpdate Manager cada vez mais versátil, aumentando a compatibilidade com diferentes distribuições Linux e mantendo uma utilização simples e intuitiva.