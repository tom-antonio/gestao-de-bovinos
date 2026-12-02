# Gestão de Bovinos — sistema de cadastro de bovinos
O projeto com login e migrações, mais o que o checkpoint pede: o bovino
ganha **dono** (um usuário tem muitos bovinos), cada pessoa enxerga e mexe só
no próprio quantitativo de bovinos cadastrados, a listagem tem **busca e filtro**, e o `422` explica o
que está errado em português. A coluna nova entrou por uma **migração** —
o `create_all` não existe mais.

## Como rodar a API

Instale as dependências e aplique as migrações:

```bash
cd backend
poetry install
poetry run alembic upgrade head
```

Inicie a API e mantenha este terminal aberto:

```bash
poetry run uvicorn app.main:app --reload --host 127.0.0.1 --port 8000
```

Ela deve responder em <http://127.0.0.1:8000/> e a documentação fica em
<http://127.0.0.1:8000/docs>.

## Como rodar o frontend

Em outro terminal, suba o Flutter:

```bash
cd frontend
flutter pub get
flutter run -d web-server --web-port 8080 \
  --dart-define=API_BASE_URL=http://127.0.0.1:8000
```

O `alembic upgrade head` aplica as **duas** migrações: a que cria `bovinos` e
`usuarios`, e a que acrescenta `bovinos.dono_id`. Depois abra
<http://127.0.0.1:8000/docs>.

As telas têm nome (`lib/routes.dart`) e o `main.dart` liga cada nome à tela. As telas de dentro do app passam pelo `RotaProtegida`: sem sessão, mostram o login.

A sessão (`SessaoService`) fica no topo do app, num `ChangeNotifierProvider`, e as telas a leem com `context.read` e `context.watch`: nenhuma recebe a sessão pelo construtor. O token vive só na memória: recarregar a página (F5) sai do app.

## Deploy em VPS com Docker Compose

Na raiz do repositório, copie `.env.example` para `.env` e defina uma senha
hexadecimal aleatória para `POSTGRES_PASSWORD` (gere uma com
`openssl rand -hex 32`). Não versione o `.env`.

```bash
docker compose config
docker compose up -d --build
docker compose logs -f
```

O Compose sobe três serviços: frontend Flutter Web servido por Nginx, API
FastAPI e PostgreSQL. Os dados do banco ficam em um volume, e a API aplica as
migrações antes de iniciar. O navegador usa `API_URL`; na VPS, altere-o para
a URL pública da API e defina `CORS_ALLOWED_ORIGINS` com a origem pública do
frontend. Por exemplo, `https://api.seudominio.com` e
`https://app.seudominio.com`, respectivamente.

As portas do frontend (`8080`) e da API (`8000`) ficam, por padrão, disponíveis
somente em `127.0.0.1`. Configure o Nginx ou outro proxy reverso do VPS para
servi-las com HTTPS. O banco não publica uma porta no host.

Para encerrar sem apagar os dados, use `docker compose down` (não acrescente
`-v`).
