
#!/bin/bash
set -euo pipefail

echo "Iniciando build do AutoFix Pro..."

# 1. Instala o Flutter SDK
FLUTTER_DIR="$HOME/flutter"

if [ ! -x "$FLUTTER_DIR/bin/flutter" ]; then
  git clone https://github.com/flutter/flutter.git \
    --depth 1 -b stable "$FLUTTER_DIR"
fi

export PATH="$FLUTTER_DIR/bin:$PATH"
export CI=true

# 2. Habilita Web
flutter config --enable-web

# 3. Cria suporte Web caso ainda não exista
if [ ! -d "web" ]; then
  flutter create . --platforms web
fi

# 4. Instala dependências
flutter pub get

# 5. Credenciais do Supabase (defina em Vercel > Settings > Environment Variables)
: "${SUPABASE_URL:?Defina a variável de ambiente SUPABASE_URL}"
: "${SUPABASE_ANON_KEY:?Defina a variável de ambiente SUPABASE_ANON_KEY}"

# 6. Gera build de produção
flutter build web --release \
  --dart-define=SUPABASE_URL="https://aadwxblonbgyhpahwzfr.supabase.co" \
  --dart-define=SUPABASE_ANON_KEY="sb_publishable_TDn908OknR9siH9OL-nN6Q_zObR4LU8"

# 7. Verifica resultado
test -f build/web/index.html

echo "Build Flutter Web concluído!"
