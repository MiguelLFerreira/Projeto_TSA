# **Projeto_TSA**

**Unidade Curricular:** Tecnologias de Scripting e Automação

**Autor:** Miguel Ferreira

## **1. Ideia do projeto**

O projeto **AutoUpdate Manager** consiste no desenvolvimento de uma ferramenta em Bash para Linux, destinada a automatizar e simplificar as principais tarefas de atualização e manutenção do computador.

A aplicação funciona através de um menu interativo no terminal, permitindo ao utilizador escolher as operações que pretende realizar. O objetivo é reunir várias ferramentas de manutenção num único script, compatível com diferentes distribuições Linux.

## **2. Funcionalidades principais**

O programa disponibiliza as seguintes funcionalidades:

- **Atualização do sistema:** Instala atualizações do sistema operativo, adaptando os comandos à distribuição utilizada.
- **Atualização de aplicações:** Atualiza aplicações através de Flatpak, Snap, Homebrew e pipx.
- **Atualização do Proton-GE:** Procura, transfere e instala a versão mais recente do Proton-GE para Steam e Heroic.
- **Atualização de firmware:** Verifica e instala atualizações de firmware através do fwupd.
- **Limpeza do sistema:** Remove caches, dependências desnecessárias e ficheiros temporários.
- **Diagnóstico:** Apresenta informações sobre o sistema, kernel, arquitetura, espaço disponível e versões instaladas.
- **Atualização completa:** Executa todas as tarefas de atualização e limpeza automaticamente.

## **3. Evolução do projeto**

- **Versão 1.0 – Implementação inicial:** Desenvolvimento do menu interativo e das funcionalidades básicas de atualização, limpeza e diagnóstico.
- **Versão 1.1 – Expansão da compatibilidade:** Alargamento do suporte a outras distribuições Linux e respetivos gestores de pacotes.
- **Versão 1.2 – Deteção automática:** Melhoria da identificação das distribuições e seleção automática dos comandos adequados.
- **Versão 1.3 – Novas funcionalidades e automação:** Introdução da atualização do Proton-GE para Steam e Heroic, suporte para mais gestores de aplicações e execução através de comandos no terminal, sem necessidade de abrir o menu.

## **4. Tecnologias utilizadas**

O desenvolvimento do projeto utiliza várias ferramentas e tecnologias:

- **Bash:** Linguagem principal utilizada na programação do script.
- **Linux:** Sistema operativo onde a aplicação é executada.
- **Gestores de pacotes:** APT, DNF, Pacman, Zypper e outros.
- **Flatpak, Snap, Homebrew e pipx:** Ferramentas de gestão e atualização de aplicações.
- **fwupd:** Gestão de atualizações de firmware.
- **Proton-GE:** Compatibilidade e execução de jogos Windows em Linux através do Steam e Heroic.
- **Git e GitHub:** Controlo de versões e armazenamento do projeto.

## **5. Melhorias de segurança e automatização**

Ao longo do desenvolvimento foram introduzidas várias melhorias para tornar a aplicação mais segura e fiável:

- Verificação das permissões do utilizador e utilização do `sudo`.
- Registo das operações num ficheiro de log, com data e hora.
- Verificação da integridade dos ficheiros transferidos do Proton-GE através de SHA-512.
- Impedimento da execução simultânea de várias instâncias do programa.
- Identificação de situações em que é necessário reiniciar o computador.
- Apresentação de um resumo final com o resultado de cada tarefa.

A versão 1.3 também permite executar operações através de parâmetros, como `--tudo`, `--sistema`, `--apps` e `--diagnostico`, possibilitando a integração com ferramentas de agendamento, como cron e systemd.

## **6. Objetivos de aprendizagem**

Com este projeto pretende-se aplicar os conhecimentos adquiridos na unidade curricular de Tecnologias de Scripting e Automação, nomeadamente:

- Programação e desenvolvimento de scripts em Bash.
- Utilização de variáveis, funções, ciclos e estruturas condicionais.
- Automatização de tarefas administrativas.
- Identificação de sistemas operativos e arquiteturas.
- Execução e gestão de comandos externos.
- Gestão de permissões e processos.
- Transferência e verificação de ficheiros.
- Tratamento de erros e registo de operações.
- Utilização de argumentos para controlar a execução de scripts.

## **7. Objetivo final**

O objetivo final é desenvolver uma ferramenta de manutenção Linux completa, capaz de centralizar as principais operações de atualização, limpeza e diagnóstico num único programa.

Com a evolução das versões, o AutoUpdate Manager passou de um simples atualizador de sistema para uma ferramenta mais abrangente, com maior compatibilidade, novas funcionalidades e diferentes formas de execução.

Pretende-se que seja uma aplicação prática, intuitiva e flexível, que facilite a manutenção de diferentes distribuições Linux e reduza a necessidade de executar comandos manualmente.