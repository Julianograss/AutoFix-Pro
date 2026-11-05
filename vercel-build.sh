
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

# 5. Gera build de produção
flutter build web --release

# 6. Verifica resultado
test -f build/web/index.html

echo "Build Flutter Web concluído!"
