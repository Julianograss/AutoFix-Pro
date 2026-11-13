# AutoFix Pro - Flutter

Aplicativo de demonstração para gestão de uma oficina automotiva, criado a partir do documento de especificação enviado.

## O que está implementado

- Dashboard com ordens abertas, clientes, alerta de estoque e total recebido.
- Cadastro de clientes.
- Cadastro de veículos vinculados a clientes; placa duplicada é bloqueada.
- Cadastro de peças com SKU, custo, preço de venda, estoque e estoque mínimo.
- Ajuste manual de estoque.
- Abertura e consulta de ordens de serviço.
- Inclusão de peças na OS com baixa imediata de estoque e bloqueio de quantidade insuficiente.
- Cálculo do total como subtotal de peças + subtotal de mão de obra.
- Aprovação do orçamento com gravação do total aprovado antes de iniciar a execução.
- Registro de laudo técnico, pagamentos parciais e saldo pendente.
- Bloqueio de conclusão/entrega se houver orçamento não aprovado ou valor pendente.

## Importante sobre os dados

Esta primeira versão usa uma classe `AppStore` com dados de demonstração em memória. Ela é adequada para iniciar o desenvolvimento e testar o fluxo, mas os dados são reiniciados ao encerrar o aplicativo. **Ainda não há conexão ativa com banco de dados.**

## Conexão com o Supabase

O app usa o Supabase (Auth + Postgres + Realtime). Sem as credenciais ele abre em **modo demonstração** (dados em memória).

1. No **SQL Editor** do Supabase, execute em ordem:
   1. `database/01_AutoFix_Pro_Supabase.sql` (tabelas, regras, RLS)
   2. `database/02_integracao_app.sql` (portal do cliente, chat, andamento e funções usadas pelo app)
2. Crie seu usuário em **Authentication > Users** e torne-o administrador (comando no final do `02_integracao_app.sql`).
3. Em **Authentication > Providers > Email**, mantenha a **confirmação de e-mail ativada** (o vínculo cliente ↔ conta depende disso).
4. Copie `env.example.json` para `env.json` e preencha `SUPABASE_URL` e `SUPABASE_ANON_KEY` (Project Settings > API; use somente a chave **anon**).
5. Rode: `flutter pub get` e `flutter run --dart-define-from-file=env.json`.

Clientes: a oficina cadastra o cliente (com e-mail) e o cliente cria a conta pela tela de login com o mesmo e-mail; o vínculo é feito automaticamente no primeiro acesso.

Deploy na Vercel: defina `SUPABASE_URL` e `SUPABASE_ANON_KEY` em *Environment Variables* (o `vercel-build.sh` falha sem elas).

> `database/autofix_schema.sql` é a versão antiga do esquema e não deve ser usada junto com os arquivos acima.


## Como abrir no computador

1. Instale o Flutter SDK e configure o `flutter` no PATH.
2. Extraia o ZIP.
3. Abra a pasta `autofix_pro_flutter` no VS Code ou Android Studio.
4. Como o ZIP contém o código-fonte e não os diretórios gerados de cada plataforma, gere-os na pasta do projeto:

   ```bash
   flutter create . --platforms=web,windows,android
   flutter pub get
   ```

5. Execute no navegador com `flutter run -d chrome`, no Windows com `flutter run -d windows` ou em um emulador/dispositivo Android com `flutter run`.
6. Para executar os testes da lógica, use `flutter test`.

Se começar com uma pasta Flutter existente, copie a pasta `lib` e o `pubspec.yaml` deste pacote para o projeto.

## Estrutura

```text
lib/
  main.dart
  data/app_store.dart
  models/
    client.dart
    vehicle.dart
    part.dart
    service_order.dart
  pages/
    dashboard_page.dart
    parts_page.dart
    customers_page.dart
    orders_page.dart
database/
  autofix_schema.sql        (antigo)
  01_AutoFix_Pro_Supabase.sql
  02_integracao_app.sql
test/
  app_store_test.dart
```

## Regras obrigatórias cobertas

1. **Estoque:** ao incluir uma peça em uma OS, o estoque é debitado imediatamente. Se não houver saldo suficiente, a operação falha.
2. **Orçamento/status:** o valor total é calculado como peças + mão de obra. O início da execução grava o total aprovado.
3. **Conclusão/entrega:** a OS só é concluída quando o orçamento está aprovado, não há itens sem aprovação e o saldo foi totalmente pago.

## Limitações atuais

- Não há login real; o perfil “Administrador” é apenas visual.
- Não há persistência, integração com WhatsApp/e-mail nem upload de documentos.
- A gestão de pagamentos é demonstrativa, sem integração com provedor financeiro.
- A amostra de dados pode ser apagada/reescrita ao reiniciar o aplicativo.
