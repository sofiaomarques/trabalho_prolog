#!/bin/zsh
# Instala o SWI-Prolog (se faltar) e roda o cronograma de exemplo
cd "$(dirname "$0")"
export PATH="/opt/homebrew/bin:/usr/local/bin:$PATH"
if ! command -v swipl >/dev/null; then
  if command -v brew >/dev/null; then
    echo ">> Instalando SWI-Prolog com Homebrew (pode levar alguns minutos)..."
    brew install swi-prolog
  else
    echo ">> Homebrew não encontrado. Instale o SWI-Prolog em https://www.swi-prolog.org/download/stable e rode este arquivo de novo."
    read -k1 "?Pressione qualquer tecla para fechar..."; exit 1
  fi
fi
echo ">> $(swipl --version)"
swipl main.pl exemplo_medicina 10
echo
echo ">> Pronto. Para o modo interativo:"
echo "   swipl dados/exemplo_medicina.pl modelo.pl relatorio.pl verificar.pl"
