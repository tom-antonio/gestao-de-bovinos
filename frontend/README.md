# Frontend

O frontend Flutter depende da API FastAPI. O `flutter run` não inicia o
backend automaticamente: mantenha o Uvicorn rodando em outro terminal.

## Executar localmente

No primeiro uso, prepare o backend:

```bash
cd ../backend
poetry install
poetry run alembic upgrade head
```

No terminal 1, inicie a API e deixe esse terminal aberto:

```bash
cd ../backend
poetry run uvicorn app.main:app --reload --host 127.0.0.1 --port 8000
```

Confirme que ela está disponível em <http://127.0.0.1:8000/docs>.

No terminal 2, compile e execute o frontend:

```bash
cd frontend
flutter pub get
flutter run -d web-server --web-port 8080 \
  --dart-define=API_BASE_URL=http://127.0.0.1:8000
```

Abra o endereço informado pelo Flutter, normalmente
<http://localhost:8080>. Se o terminal do Uvicorn for encerrado, o login e o
cadastro deixarão de funcionar.

O endereço padrão da API também é `http://127.0.0.1:8000`; o
`--dart-define` permite apontar o frontend para outro endereço sem alterar o
código.

O cadastro chama `POST /usuarios/` pelas mesmas camadas do login e já entra com a conta nova. Quando a API recusa (e-mail repetido, campo inválido), a frase aparece na tela.

O token fica no aparelho (`shared_preferences`, que no navegador é o `localStorage`), num repositório próprio, o `TokenRepository`. O `main` o restaura antes de abrir o app: se a API ainda o aceita, o F5 não derruba a sessão. O Sair apaga o token.

A tela de bovinos chama `GET /bovinos/` pelas camadas do app (tela, `BovinoService`, `BovinoRepository`), com o token no cabeçalho, e mostra só os bovinos de quem está logado. Ela tem quatro estados: carregando, erro (com Tentar de novo), lista vazia e a lista.

Tocar num bovino abre o detalhe pela rota `/bovino`, com o id nos `arguments`: o detalhe busca o bovino na API (`GET /bovinos/{id}`), para mostrar o dado de agora.

O app cria, edita e exclui bovinos pelas camadas (tela, `BovinoService`, `BovinoRepository`), com o token no cabeçalho: `POST /bovinos/`, `PATCH /bovinos/{id}` e `DELETE /bovinos/{id}`. Um formulário só (`FormularioScreen`) serve para criar e para editar.

A validação acontece nas duas pontas: o `validator` de cada campo antes de enviar, e a API, que recusa com 422 ou 409; a frase da API aparece na tela. Excluir pede confirmação num diálogo. Depois de cada operação, a tela fecha com `true`, e a lista pede os bovinos de novo.

## Checklist das seis funcionalidades mínimas

- [x] Autenticação: login e cadastro; sem sessão, a tela de entrada
- [x] CRUD: o + cria, o detalhe edita e exclui
- [x] Relacionamento com o usuário: cada um vê só os seus registros (o dono vem do token)
- [x] Validação nas duas pontas: o validator no app, e o 422/409 da API com a frase
- [x] Busca/filtro: o campo de busca da lista, pelo ?titulo= da API
- [x] Feedback visual: a faixa verde ou vermelha de toda ação


## Testes

Não precisa da API no ar nem do navegador.

Na pasta backend/:

    poetry run pytest

Na pasta frontend/:

    flutter test
