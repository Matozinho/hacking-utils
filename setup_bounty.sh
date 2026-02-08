#!/bin/bash

# Cores para o output
RED='\033[0;31m'
GREEN='\033[0;32m'
BLUE='\033[0;34m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

echo -e "${BLUE}[*] Iniciando Configuração Completa de Bug Bounty + Dotfiles (v3)...${NC}"

# Função para verificar se um comando existe
exists() {
  command -v "$1" >/dev/null 2>&1
}

# 1. Atualização do Sistema
echo -e "${GREEN}[+] Atualizando repositórios...${NC}"
sudo apt update

# 2. Instalação de Dependências Base, Stow e Tmux
echo -e "${GREEN}[+] Instalando dependências essenciais (Stow, Tmux, Git, etc)...${NC}"
sudo apt install -y git curl wget unzip build-essential libpcap-dev jq python3-pip golang stow tmux

# 3. Configuração dos Dotfiles e Tmux
echo -e "${GREEN}[+] Configurando Dotfiles e Tmux...${NC}"

# A. Clone do repositório de dotfiles
if [ -d "$HOME/.dotfiles" ]; then
    echo -e "${YELLOW}[!] Diretório ~/.dotfiles já existe. Atualizando...${NC}"
    cd "$HOME/.dotfiles" && git pull
else
    echo -e "${GREEN}[+] Clonando dotfiles de Matozinho...${NC}"
    git clone https://github.com/Matozinho/.dotfiles "$HOME/.dotfiles"
fi

# B. Backup de configs antigas do Tmux (para o stow não falhar)
if [ -f "$HOME/.tmux.conf" ] && [ ! -L "$HOME/.tmux.conf" ]; then
    echo -e "${YELLOW}[!] Backup criado: .tmux.conf -> .tmux.conf.bak${NC}"
    mv "$HOME/.tmux.conf" "$HOME/.tmux.conf.bak"
fi

# C. Aplicação do Stow
echo -e "${GREEN}[+] Aplicando configurações do Tmux via Stow...${NC}"
cd "$HOME/.dotfiles"
# Força o stow apenas no pacote tmux
stow -v -t "$HOME" tmux

# D. Instalação do TPM (Tmux Plugin Manager)
if [ -d "$HOME/.tmux/plugins/tpm" ]; then
    echo -e "${YELLOW}[!] TPM já instalado.${NC}"
else
    echo -e "${GREEN}[+] Instalando Tmux Plugin Manager (TPM)...${NC}"
    git clone https://github.com/tmux-plugins/tpm "$HOME/.tmux/plugins/tpm"
fi

# E. Definir Tmux como shell padrão (Auto-start no ZSH)
# Adiciona um hook no .zshrc para iniciar o tmux se ele não estiver rodando
if ! grep -q "Auto-start TMUX" "$HOME/.zshrc"; then
    echo -e "${GREEN}[+] Configurando Tmux para iniciar automaticamente no terminal...${NC}"
    cat <<EOT >> "$HOME/.zshrc"

# Auto-start TMUX
if command -v tmux &> /dev/null && [ -n "\$PS1" ] && [[ ! "\$TERM" =~ screen ]] && [[ ! "\$TERM" =~ tmux ]] && [ -z "\$TMUX" ]; then
    exec tmux
fi
EOT
else
    echo -e "${YELLOW}[!] Auto-start do Tmux já configurado no .zshrc.${NC}"
fi

# 4. Instalação do VS Code
if exists code; then
    echo -e "${YELLOW}[!] VS Code já está instalado.${NC}"
else
    echo -e "${GREEN}[+] Instalando VS Code...${NC}"
    sudo apt-get install -y wget gpg
    wget -qO- https://packages.microsoft.com/keys/microsoft.asc | gpg --dearmor > packages.microsoft.gpg
    sudo install -D -o root -g root -m 644 packages.microsoft.gpg /etc/apt/keyrings/packages.microsoft.gpg
    echo "deb [arch=amd64,arm64,armhf signed-by=/etc/apt/keyrings/packages.microsoft.gpg] https://packages.microsoft.com/repos/code stable main" | sudo tee /etc/apt/sources.list.d/vscode.list > /dev/null
    rm -f packages.microsoft.gpg
    sudo apt update
    sudo apt install -y code
fi

# 5. Instalação do Zoxide
if exists zoxide; then
    echo -e "${YELLOW}[!] Zoxide já está instalado.${NC}"
else
    echo -e "${GREEN}[+] Instalando Zoxide...${NC}"
    sudo apt install fzf
    curl -sS https://raw.githubusercontent.com/ajeetdsouza/zoxide/main/install.sh | bash
    if ! grep -q "zoxide init zsh" ~/.zshrc; then
        echo 'eval "$(zoxide init zsh)"' >> ~/.zshrc
        echo 'alias cd="z"' >> ~/.zshrc
    fi
fi

# 6. Configuração do Go Path (necessário para as tools abaixo)
if ! grep -q "export GOPATH" ~/.zshrc; then
    echo 'export GOPATH=$HOME/go' >> ~/.zshrc
    echo 'export PATH=$PATH:/usr/local/go/bin:$GOPATH/bin:$HOME/.local/bin' >> ~/.zshrc
fi
export GOPATH=$HOME/go
export PATH=$PATH:/usr/local/go/bin:$GOPATH/bin:$HOME/.local/bin

# 7. Ferramentas ProjectDiscovery (Go)
install_go_tool() {
    package=$1
    cmd_name=$2
    if exists $cmd_name; then
        echo -e "${YELLOW}[!] $cmd_name já instalado.${NC}"
    else
        echo -e "${GREEN}[+] Instalando $cmd_name...${NC}"
        go install -v $package@latest
    fi
}

echo -e "${GREEN}[+] Verificando ferramentas de Bounty (Go)...${NC}"
install_go_tool "github.com/projectdiscovery/subfinder/v2/cmd/subfinder" "subfinder"
install_go_tool "github.com/projectdiscovery/httpx/cmd/httpx" "httpx"
install_go_tool "github.com/projectdiscovery/nuclei/v3/cmd/nuclei" "nuclei"
install_go_tool "github.com/projectdiscovery/naabu/v2/cmd/naabu" "naabu"
install_go_tool "github.com/projectdiscovery/katana/cmd/katana" "katana"
install_go_tool "github.com/tomnomnom/waybackurls" "waybackurls"
install_go_tool "github.com/tomnomnom/assetfinder" "assetfinder"
install_go_tool "github.com/tomnomnom/gf" "gf"
install_go_tool "github.com/tomnomnom/anew" "anew"
install_go_tool "github.com/ffuf/ffuf/v2" "ffuf"

# 8. Wfuzz & ParamSpider
if ! exists wfuzz; then sudo apt install -y wfuzz; fi

if [ ! -d "/opt/ParamSpider" ]; then
    echo -e "${GREEN}[+] Instalando ParamSpider...${NC}"
    sudo git clone https://github.com/devanshbatham/ParamSpider /opt/ParamSpider
    sudo chown -R $USER:$USER /opt/ParamSpider
    cd /opt/ParamSpider && pip3 install -r requirements.txt --break-system-packages
    cd ~
fi

# 9. Wordlists & Pastas
if [ ! -d "/usr/share/seclists" ]; then
    echo -e "${GREEN}[+] Baixando SecLists...${NC}"
    sudo apt install -y seclists
fi

mkdir -p ~/BugBounty/{targets,tools,wordlists,scripts}
if [ ! -L ~/BugBounty/wordlists/seclists ]; then
    ln -s /usr/share/seclists ~/BugBounty/wordlists/seclists
fi

echo -e "${BLUE}[*] Instalação Concluída!${NC}"
echo -e "${BLUE}[*] IMPORTANTE: Abra o Tmux e pressione 'prefix + I' (maiúsculo) para o TPM instalar os plugins.${NC}"
echo -e "${BLUE}[*] Digite 'source ~/.zshrc' para aplicar as mudanças agora.${NC}"