#!/usr/bin/env bash
set -Eeuo pipefail

# Executa sempre a partir da pasta deste script (onde ficam pubspec.yaml e vercel.json).
PROJECT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
cd "$PROJECT_DIR"

echo "=================================="
echo "Iniciando build do AutoFix Pro..."
echo "=================================="

# Instala/usa o Flutter SDK em um diretório persistente durante o build.
FLUTTER_DIR="${FLUTTER_HOME:-$HOME/flutter}"

if [[ ! -x "$FLUTTER_DIR/bin/flutter" ]]; then
  echo "Flutter SDK não encontrado. Instalando canal stable..."
  rm -rf "$FLUTTER_DIR"
  git clone --depth 1 --branch stable https://github.com/flutter/flutter.git "$FLUTTER_DIR"
fi

export PATH="$FLUTTER_DIR/bin:$PATH"
export CI=true
export PUB_CACHE="${PUB_CACHE:-$HOME/.pub-cache}"

echo "Flutter:"
flutter --version

echo "Verificando credenciais do Supabase..."
if [[ -z "${SUPABASE_URL:-}" ]]; then
  echo "ERRO: variável SUPABASE_URL ausente nas Environment Variables da Vercel."
  exit 1
fi
if [[ -z "${SUPABASE_ANON_KEY:-}" ]]; then
  echo "ERRO: variável SUPABASE_ANON_KEY ausente nas Environment Variables da Vercel."
  exit 1
fi

flutter config --enable-web

if [[ ! -f "web/index.html" ]]; then
  echo "Estrutura web ausente; gerando plataforma Web..."
  flutter create . --platforms=web
fi

echo "Instalando dependências..."
flutter pub get

echo "Gerando build Flutter Web..."
flutter build web --release \
  --dart-define="SUPABASE_URL=${https://aadwxblonbgyhpahwzfr.supabase.co}" \
  --dart-define="SUPABASE_ANON_KEY=${sb_publishable_TDn908OknR9siH9OL-nN6Q_zObR4LU8}"

if [[ ! -s "build/web/index.html" ]]; then
  echo "ERRO: build/web/index.html não foi gerado."
  exit 1
fi

echo "=================================="
echo "BUILD CONCLUÍDO COM SUCESSO!"
echo "Saída: build/web"
echo "=================================="
