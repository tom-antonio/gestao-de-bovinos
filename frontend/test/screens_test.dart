import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:frontend/main.dart';
import 'package:frontend/models/bovino.dart';
import 'package:frontend/repositories/bovino_repository.dart';
import 'package:frontend/repositories/usuario_repository.dart';
import 'package:frontend/routes.dart';
import 'package:frontend/screens/cadastro_screen.dart';
import 'package:frontend/screens/inicio_screen.dart';
import 'package:frontend/screens/bovino_screen.dart';
import 'package:frontend/screens/bovinos_screen.dart';
import 'package:frontend/screens/formulario_screen.dart';
import 'package:frontend/screens/login_screen.dart';
import 'package:frontend/screens/perfil_screen.dart';
import 'package:frontend/services/bovino_service.dart';
import 'package:frontend/services/sessao_service.dart';

// Uma API de mentira, com um banco de mentira (o Map contas): responde como a
// de verdade, sem precisar do uvicorn. A Ana já tem conta, com a senha
// 'segredo123'. O token de cada conta é 'token-de-' e o e-mail dela.
// Ela conta quantos pedidos recebeu, para o teste do service conferir.
int pedidos = 0;

// O parâmetro guardado é o aparelho de mentira: o que o app tinha guardado da
// última vez que rodou. Por padrão, nada.
SessaoService sessaoDeMentira({Map<String, Object> guardado = const {}}) {
  SharedPreferences.setMockInitialValues(guardado);
  final contas = {
    'ana@bovino.com': {'nome': 'Ana', 'senha': 'segredo123'},
  };
  final cliente = MockClient((pedido) async {
    pedidos++;
    if (pedido.url.path == '/usuarios/' && pedido.method == 'POST') {
      final dados = jsonDecode(pedido.body);
      if (contas.containsKey(dados['email'])) {
        return http.Response(
          '{"detail": "Ja existe uma conta com o e-mail ${dados['email']}"}',
          409,
        );
      }
      if (dados['senha'].length < 6) {
        return http.Response(
          jsonEncode({
            'detail': [
              {
                'loc': ['body', 'senha'],
                'msg': 'String should have at least 6 characters',
              },
            ],
          }),
          422,
        );
      }
      contas[dados['email']] = {'nome': dados['nome'], 'senha': dados['senha']};
      return http.Response(
        jsonEncode({'id': 2, 'nome': dados['nome'], 'email': dados['email']}),
        201,
      );
    }
    if (pedido.url.path == '/usuarios/login') {
      final email = pedido.bodyFields['username'];
      if (contas[email]?['senha'] == pedido.bodyFields['password']) {
        return http.Response(
          jsonEncode({
            'access_token': 'token-de-$email',
            'token_type': 'bearer',
          }),
          200,
        );
      }
      return http.Response('{"detail": "E-mail ou senha incorretos"}', 401);
    }
    if (pedido.url.path == '/usuarios/eu') {
      final email = (pedido.headers['Authorization'] ?? '').replaceFirst(
        'Bearer token-de-',
        '',
      );
      if (contas.containsKey(email)) {
        return http.Response(
          jsonEncode({'id': 1, 'nome': contas[email]!['nome'], 'email': email}),
          200,
        );
      }
    }
    return http.Response('{"detail": "Token invalido ou vencido"}', 401);
  });
  return SessaoService(UsuarioRepository(cliente: cliente));
}

// Dois bovinos da Ana, na forma do Bovino que a API devolve.
const doisBovinos = [
  {
    'id': 1,
    'nome': 'Coruja',
    'raca': 'Holandesa',
    'nome_mae': 'Roxinha',
    'status': true,
    'dono_id': 1,
  },
  {
    'id': 2,
    'nome': 'Brisa',
    'raca': 'Jersey',
    'nome_mae': 'Branca de Neve',
    'status': false,
    'dono_id': 1,
  },
];

// O último endereço que o acervo de mentira recebeu: o teste da busca confere
// o ?nome= que o app mandou.
Uri? ultimoEndereco;

// A API de bovinos de mentira: o GET /bovinos/ responde com este status e este
// corpo. Como a de verdade, sem o token no cabeçalho ela responde 401. O
// GET /bovinos/{id} procura o bovino nos dois da Ana; outro id, 404.
http.Client apiDeBovinos(int status, Object corpo) {
  return MockClient((pedido) async {
    pedidos++;
    if (pedido.headers['Authorization'] == null) {
      return http.Response('{"detail": "Not authenticated"}', 401);
    }
    final id =
        pedido.url.pathSegments.last; // '' em /bovinos/, '2' em /bovinos/2
    if (id.isNotEmpty) {
      for (final bovino in doisBovinos) {
        if ('${bovino['id']}' == id) {
          return http.Response(jsonEncode(bovino), 200);
        }
      }
      return http.Response(
        '{"detail": "Bovino $id nao esta no seu acervo"}',
        404,
      );
    }
    return http.Response(jsonEncode(corpo), status);
  });
}

// O acervo de mentira, para criar, editar e excluir: ele guarda o que recebe,
// e responde como a API de verdade, com as recusas dela (o título repetido e
// o bovino emprestado, 409). Começa com os dois bovinos da Ana.
http.Client acervoDeMentira() {
  final List<Map<String, dynamic>> acervo = [
    {
      'id': 1,
      'nome': 'Coruja',
      'raca': 'Holandesa',
      'nome_mae': 'Roxinha',
      'status': true,
      'dono_id': 1,
    },
    {
      'id': 2,
      'nome': 'Brisa',
      'raca': 'Jersey',
      'nome_mae': 'Branca de Neve',
      'status': false,
      'dono_id': 1,
    },
  ];
  return MockClient((pedido) async {
    pedidos++;
    ultimoEndereco = pedido.url;
    final id = int.tryParse(pedido.url.pathSegments.last); // null em /bovinos/
    if (pedido.method == 'POST' || pedido.method == 'PATCH') {
      final dados = jsonDecode(pedido.body);
      for (final bovino in acervo) {
        if (bovino['nome'] == dados['nome'] && bovino['id'] != id) {
          return http.Response(
            '{"detail": "Ja existe um bovino chamado ${dados['nome']}"}',
            409,
          );
        }
      }
      if (pedido.method == 'POST') {
        final novo = {
          'id': 3,
          'nome': dados['nome'],
          'raca': dados['raca'],
          'nome_mae': dados['nome_mae'],
          'status': dados['status'],
          'dono_id': 1,
        };
        acervo.add(novo);
        return http.Response(jsonEncode(novo), 201);
      }
    }
    if (id == null) {
      final nome = pedido.url.queryParameters['nome']?.toLowerCase();
      final disponivel = pedido.url.queryParameters['disponivel'];
      final resultado = nome == null || nome.isEmpty
          ? acervo
          : acervo.where(
              (bovino) =>
                  (bovino['nome'] as String).toLowerCase().contains(nome),
            );
      final filtrado = resultado.where((bovino) {
        if (disponivel == 'true' && bovino['status'] != true) {
          return false;
        }
        if (disponivel == 'false' && bovino['status'] != false) {
          return false;
        }
        return true;
      });
      return http.Response(jsonEncode(filtrado.toList()), 200);
    }
    for (final bovino in acervo) {
      if (bovino['id'] == id) {
        if (pedido.method == 'DELETE') {
          if (bovino['status'] == false) {
            return http.Response('{"detail": "Bovino $id esta inativo"}', 409);
          }
          acervo.remove(bovino);
          return http.Response('', 204);
        }
        if (pedido.method == 'PATCH') {
          bovino.addAll(jsonDecode(pedido.body));
        }
        return http.Response(jsonEncode(bovino), 200);
      }
    }
    return http.Response('{"detail": "Bovino $id nao esta disponivel"}', 404);
  });
}

// O app de verdade, com os services de mentira no topo, como o main.dart faz.
// O .value entrega ao Provider um objeto que já existe, em vez de criá-lo.
// Sem a API de bovinos, a de mentira responde uma lista vazia.
Widget appDeMentira(SessaoService sessao, {http.Client? bovinos}) {
  final repositorio = BovinoRepository(
    cliente: bovinos ?? apiDeBovinos(200, []),
  );
  return MultiProvider(
    providers: [
      ChangeNotifierProvider.value(value: sessao),
      Provider.value(value: BovinoService(repositorio, sessao)),
    ],
    child: const BovinosApp(),
  );
}

Future<void> preencherEEntrar(WidgetTester tester, String senha) async {
  await tester.enterText(find.byType(TextField).at(0), 'ana@bovino.com');
  await tester.enterText(find.byType(TextField).at(1), senha);
  await tester.tap(find.widgetWithText(ElevatedButton, 'Entrar'));
  await tester.pumpAndSettle();
}

Future<void> abrirOMenu(WidgetTester tester) async {
  await tester.tap(find.byIcon(Icons.menu));
  await tester.pumpAndSettle();
}

// Abre o cadastro pelo link do login e preenche os três campos.
Future<void> preencherECadastrar(
  WidgetTester tester,
  String email,
  String senha,
) async {
  await tester.tap(find.text('Criar uma conta'));
  await tester.pumpAndSettle();
  await tester.enterText(find.byType(TextField).at(0), 'Bia');
  await tester.enterText(find.byType(TextField).at(1), email);
  await tester.enterText(find.byType(TextField).at(2), senha);
  await tester.tap(find.widgetWithText(ElevatedButton, 'Cadastrar'));
  await tester.pumpAndSettle();
}

// Na lista aberta, toca no + e preenche o formulário com o nome e a raça.
Future<void> preencherOFormulario(
  WidgetTester tester,
  String nome,
  String raca, [
  String nomeMae = 'Branca de Neve',
]) async {
  await tester.tap(find.byTooltip('Novo bovino'));
  await tester.pumpAndSettle();
  await tester.enterText(find.byType(TextFormField).at(0), nome);
  await tester.enterText(find.byType(TextFormField).at(1), raca);
  await tester.enterText(find.byType(TextFormField).at(2), nomeMae);
}

// No detalhe aberto, toca em Excluir e responde ao diálogo com este botão.
Future<void> excluirRespondendo(WidgetTester tester, String resposta) async {
  await tester.tap(find.text('Excluir'));
  await tester.pumpAndSettle();
  await tester.tap(
    find.descendant(
      of: find.byType(AlertDialog),
      matching: find.text(resposta),
    ),
  );
  await tester.pumpAndSettle();
}

// Na lista aberta, digita no campo de busca e aperta o Enter.
Future<void> buscar(WidgetTester tester, String texto) async {
  await tester.enterText(find.byType(TextField).first, texto);
  await tester.testTextInput.receiveAction(TextInputAction.search);
  await tester.pumpAndSettle();
}

// A Ana já entrou (a sessão restaurada, como o main faz) e toca em Ver os bovinos.
Future<void> abrirOsBovinos(WidgetTester tester, http.Client bovinos) async {
  final sessao = sessaoDeMentira(
    guardado: {'token': 'token-de-ana@bovino.com'},
  );
  await sessao.restaurar();
  await tester.pumpWidget(appDeMentira(sessao, bovinos: bovinos));
  await tester.tap(find.text('Ver os bovinos'));
  await tester.pumpAndSettle();
}

// O que o aparelho de mentira tem guardado como token (ou null).
Future<String?> tokenGuardado() async {
  final prefs = await SharedPreferences.getInstance();
  return prefs.getString('token');
}

// Confere que o cadastro foi recusado, com esta frase para a tela.
Matcher recusadoCom(String frase) {
  return throwsA(
    isA<ErroDeCadastro>().having((e) => e.mensagem, 'mensagem', frase),
  );
}

void main() {
  testWidgets('a tela de login tem e-mail, senha e o botão Entrar', (
    tester,
  ) async {
    await tester.pumpWidget(appDeMentira(sessaoDeMentira()));

    expect(find.byType(TextField), findsNWidgets(2));
    expect(find.widgetWithText(ElevatedButton, 'Entrar'), findsOneWidget);
    expect(find.text('Criar uma conta'), findsOneWidget);
  });

  testWidgets('a tela de cadastro tem nome, e-mail e senha', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: CadastroScreen()));

    expect(find.byType(TextField), findsNWidgets(3));
    expect(find.widgetWithText(ElevatedButton, 'Cadastrar'), findsOneWidget);
  });

  testWidgets('com a senha certa, a rota /inicio abre a tela inicial', (
    tester,
  ) async {
    await tester.pumpWidget(appDeMentira(sessaoDeMentira()));

    await preencherEEntrar(tester, 'segredo123');

    expect(find.byType(InicioScreen), findsOneWidget);
    expect(find.text('Olá, Ana!'), findsOneWidget);
    expect(find.byType(LoginScreen), findsNothing);
  });

  testWidgets('com a senha errada, fica no login e mostra o erro', (
    tester,
  ) async {
    await tester.pumpWidget(appDeMentira(sessaoDeMentira()));

    await preencherEEntrar(tester, 'senha-errada');

    expect(find.text('E-mail ou senha incorretos'), findsOneWidget);
    expect(find.byType(LoginScreen), findsOneWidget);
  });

  testWidgets('o link Criar uma conta abre o cadastro pelo nome da rota', (
    tester,
  ) async {
    await tester.pumpWidget(appDeMentira(sessaoDeMentira()));

    await tester.tap(find.text('Criar uma conta'));
    await tester.pumpAndSettle();

    expect(find.byType(CadastroScreen), findsOneWidget);
  });

  testWidgets('cadastrar pela tela cria a conta e abre a tela inicial', (
    tester,
  ) async {
    await tester.pumpWidget(appDeMentira(sessaoDeMentira()));

    await preencherECadastrar(tester, 'bia@bovino.com', 'segredo456');

    expect(find.byType(InicioScreen), findsOneWidget);
    expect(find.text('Olá, Bia!'), findsOneWidget);
    expect(find.byType(CadastroScreen), findsNothing);
  });

  testWidgets('e-mail repetido: a tela mostra o erro e fica no cadastro', (
    tester,
  ) async {
    await tester.pumpWidget(appDeMentira(sessaoDeMentira()));

    await preencherECadastrar(tester, 'ana@bovino.com', 'segredo456');

    expect(find.text('Já existe uma conta com este e-mail'), findsOneWidget);
    expect(find.byType(CadastroScreen), findsOneWidget);
    expect(find.byType(InicioScreen), findsNothing);
  });

  testWidgets('o link Já tenho conta leva ao login', (tester) async {
    await tester.pumpWidget(appDeMentira(sessaoDeMentira()));
    await tester.tap(find.text('Criar uma conta'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Já tenho conta'));
    await tester.pumpAndSettle();

    expect(find.byType(LoginScreen), findsOneWidget);
    expect(find.byType(CadastroScreen), findsNothing);
  });

  testWidgets('o guarda: sem sessão, a rota /inicio mostra o login', (
    tester,
  ) async {
    await tester.pumpWidget(appDeMentira(sessaoDeMentira()));

    Navigator.of(tester.element(find.byType(LoginScreen)))
        .pushNamed(AppRoutes.inicio);
    await tester.pumpAndSettle();

    expect(find.byType(InicioScreen), findsNothing);
    expect(find.byType(LoginScreen), findsOneWidget);
  });

  testWidgets('o menu mostra o nome sem receber nada pelo construtor', (
    tester,
  ) async {
    await tester.pumpWidget(appDeMentira(sessaoDeMentira()));
    await preencherEEntrar(tester, 'segredo123');

    await abrirOMenu(tester);
    final menu = find.byType(Drawer);
    expect(
      find.descendant(of: menu, matching: find.text('Ana')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: menu, matching: find.text('ana@bovino.com')),
      findsOneWidget,
    );

    await tester.tap(find.descendant(of: menu, matching: find.text('Perfil')));
    await tester.pumpAndSettle();

    expect(find.byType(PerfilScreen), findsOneWidget);
    await abrirOMenu(tester);
    expect(
      find.descendant(of: find.byType(Drawer), matching: find.text('Ana')),
      findsOneWidget,
    );
  });

  testWidgets('sair volta ao login, limpa a pilha e apaga a sessão', (
    tester,
  ) async {
    final sessao = sessaoDeMentira();
    await tester.pumpWidget(appDeMentira(sessao));
    await preencherEEntrar(tester, 'segredo123');
    await tester.tap(find.text('Ver os bovinos'));
    await tester.pumpAndSettle();
    expect(find.byType(BovinosScreen), findsOneWidget);
    expect(await tokenGuardado(), 'token-de-ana@bovino.com');

    await abrirOMenu(tester);
    await tester.tap(find.text('Sair'));
    await tester.pumpAndSettle();

    expect(find.byType(LoginScreen), findsOneWidget);
    expect(find.byType(BovinosScreen), findsNothing);
    expect(
      Navigator.of(tester.element(find.byType(LoginScreen))).canPop(),
      isFalse,
    );
    expect(sessao.logado, isFalse);
    expect(await tokenGuardado(), isNull);
  });

  testWidgets('com a sessão restaurada, o app abre direto na tela inicial', (
    tester,
  ) async {
    final sessao = sessaoDeMentira(
      guardado: {'token': 'token-de-ana@bovino.com'},
    );
    await sessao.restaurar();

    await tester.pumpWidget(appDeMentira(sessao));

    expect(find.byType(InicioScreen), findsOneWidget);
    expect(find.text('Olá, Ana!'), findsOneWidget);
    expect(find.byType(LoginScreen), findsNothing);
  });

  testWidgets('o watch redesenha a tela quando o service avisa', (
    tester,
  ) async {
    final sessao = sessaoDeMentira();
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: sessao,
        child: MaterialApp(
          home: Builder(
            builder: (context) {
              final nome = context.watch<SessaoService>().usuario?.nome;
              return Text(nome ?? 'ninguém');
            },
          ),
        ),
      ),
    );
    expect(find.text('ninguém'), findsOneWidget);

    await sessao.entrar('ana@bovino.com', 'segredo123');
    await tester.pump();

    expect(find.text('Ana'), findsOneWidget);
  });

  // Os quatro estados da tela de bovinos: a lista, a vazia, o erro e o carregando.
  testWidgets('a tela de bovinos mostra a lista: um ListTile por bovino', (
    tester,
  ) async {
    await abrirOsBovinos(tester, apiDeBovinos(200, doisBovinos));

    expect(find.byType(ListTile), findsNWidgets(2));
    expect(find.text('Coruja'), findsOneWidget);
    expect(find.text('Brisa'), findsOneWidget);
    expect(find.text('Roxinha'), findsOneWidget);
    expect(find.text('Branca de Neve'), findsOneWidget);
  });

  testWidgets('sem bovino nenhum, a tela diz que a lista está vazia', (
    tester,
  ) async {
    await abrirOsBovinos(tester, apiDeBovinos(200, []));

    expect(find.text('Nenhum bovino ainda.'), findsOneWidget);
    expect(find.byType(ListTile), findsNothing);
  });

  testWidgets('com a API parada, o erro; o Tentar de novo pede outra vez', (
    tester,
  ) async {
    var noAr = false;
    final bovinos = MockClient((pedido) async {
      if (!noAr) {
        throw http.ClientException('Failed to fetch');
      }
      return http.Response(jsonEncode(doisBovinos), 200);
    });
    await abrirOsBovinos(tester, bovinos);
    expect(find.text('Não consegui carregar os bovinos'), findsOneWidget);
    expect(
      find.text('Não consegui falar com a API. O uvicorn está rodando?'),
      findsOneWidget,
    );

    noAr = true;
    await tester.tap(find.widgetWithText(ElevatedButton, 'Tentar de novo'));
    await tester.pumpAndSettle();

    expect(find.text('Coruja'), findsOneWidget);
    expect(find.text('Tentar de novo'), findsNothing);
  });

  testWidgets('enquanto a resposta não chega, a tela mostra o carregando', (
    tester,
  ) async {
    final resposta = Completer<http.Response>();
    final sessao = sessaoDeMentira(
      guardado: {'token': 'token-de-ana@bovino.com'},
    );
    await sessao.restaurar();
    await tester.pumpWidget(
      appDeMentira(sessao, bovinos: MockClient((pedido) => resposta.future)),
    );
    await tester.tap(find.text('Ver os bovinos'));
    // Sem pumpAndSettle: o círculo gira para sempre, e ele esperaria em vão.
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    resposta.complete(http.Response(jsonEncode(doisBovinos), 200));
    await tester.pumpAndSettle();

    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.text('Coruja'), findsOneWidget);
  });

  testWidgets(
    'tocar num bovino abre o detalhe, que busca o bovino na API pelo id',
    (tester) async {
      await abrirOsBovinos(tester, apiDeBovinos(200, doisBovinos));
      pedidos = 0;

      await tester.tap(find.text('Brisa'));
      await tester.pumpAndSettle();

      expect(find.byType(BovinoScreen), findsOneWidget);
      expect(find.text('Branca de Neve'), findsOneWidget);
      expect(find.text('Inativo'), findsOneWidget);
      expect(pedidos, 1);
    },
  );

  testWidgets(
    'o detalhe de um bovino que não existe mais mostra o erro da API',
    (tester) async {
      await abrirOsBovinos(tester, apiDeBovinos(200, doisBovinos));

      Navigator.of(tester.element(find.byType(BovinosScreen)))
          .pushNamed(AppRoutes.bovino, arguments: 99);
      await tester.pumpAndSettle();

      expect(find.text('Não consegui carregar o bovino'), findsOneWidget);
      expect(find.text('Bovino 99 nao esta no seu acervo'), findsOneWidget);
      expect(find.text('Tentar de novo'), findsOneWidget);
    },
  );

  testWidgets('sem o bovino na rota (o F5 no detalhe), a tela mostra a lista', (
    tester,
  ) async {
    await abrirOsBovinos(tester, apiDeBovinos(200, doisBovinos));

    Navigator.of(tester.element(find.byType(BovinosScreen)))
        .pushNamed(AppRoutes.bovino);
    await tester.pumpAndSettle();

    expect(find.byType(BovinosScreen), findsOneWidget);
    expect(find.text('Brisa'), findsOneWidget);
  });

  // O formulário: criar, a validação nas duas pontas, editar e excluir.
  testWidgets(
    'o + abre o formulário vazio, e salvar põe o bovino novo na lista',
    (tester) async {
      await abrirOsBovinos(tester, acervoDeMentira());
      await preencherOFormulario(tester, 'Estrela', 'Jersey');
      expect(find.text('Novo bovino'), findsOneWidget);
      await tester.tap(find.text('Salvar'));
      await tester.pumpAndSettle();
      expect(find.byType(FormularioScreen), findsNothing);
      expect(find.byType(ListTile), findsNWidgets(3));
      expect(find.text('Estrela'), findsOneWidget);
    },
  );
  testWidgets(
    'o validator segura o formulário: com campo errado, nada vai para a API',
    (tester) async {
      await abrirOsBovinos(tester, acervoDeMentira());
      await preencherOFormulario(tester, '', '', '');
      pedidos = 0;
      await tester.tap(find.text('Salvar'));
      await tester.pump();
      expect(find.text('Informe o nome do bovino'), findsOneWidget);
      expect(find.text('Informe a raça do bovino'), findsOneWidget);
      expect(find.text('Informe o nome da mãe do bovino'), findsOneWidget);
      await tester.enterText(find.byType(TextFormField).at(0), 'Estrela');
      await tester.enterText(find.byType(TextFormField).at(1), 'Jersey');
      await tester.enterText(
        find.byType(TextFormField).at(2),
        'Branca de Neve',
      );
      await tester.tap(find.text('Salvar'));
      await tester.pumpAndSettle();
      expect(find.text('Informe o nome do bovino'), findsNothing);
      expect(find.text('Informe a raça do bovino'), findsNothing);
      expect(find.text('Informe o nome da mãe do bovino'), findsNothing);
      expect(find.byType(FormularioScreen), findsNothing);
    },
  );
  testWidgets(
    'nome repetido: a API recusa (409), e o formulário mostra a frase e fica aberto',
    (tester) async {
      await abrirOsBovinos(tester, acervoDeMentira());
      await preencherOFormulario(tester, 'Brisa', 'Jersey');
      await tester.tap(find.text('Salvar'));
      await tester.pumpAndSettle();
      expect(find.text('Ja existe um bovino chamado Brisa'), findsOneWidget);
      expect(find.byType(FormularioScreen), findsOneWidget);
    },
  );
  testWidgets(
    'editar: o formulário vem preenchido, e salvar volta para a lista, já atualizada',
    (tester) async {
      await abrirOsBovinos(tester, acervoDeMentira());
      await tester.tap(find.text('Brisa'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Editar'));
      await tester.pumpAndSettle();
      expect(find.text('Editar bovino'), findsOneWidget);
      expect(find.widgetWithText(TextFormField, 'Brisa'), findsOneWidget);
      expect(find.widgetWithText(TextFormField, 'Jersey'), findsOneWidget);
      expect(
        find.widgetWithText(TextFormField, 'Branca de Neve'),
        findsOneWidget,
      );
      await tester.enterText(find.byType(TextFormField).at(1), 'Holandesa');
      await tester.tap(find.text('Salvar'));
      await tester.pumpAndSettle();
      expect(find.byType(FormularioScreen), findsNothing);
      expect(find.byType(BovinoScreen), findsNothing);
      expect(find.text('Brisa'), findsOneWidget);
      await tester.tap(find.text('Brisa'));
      await tester.pumpAndSettle();
      expect(find.text('Holandesa'), findsOneWidget);
    },
  );
  testWidgets(
    'excluir pergunta antes: Cancelar deixa o bovino; Excluir o tira da lista',
    (tester) async {
      await abrirOsBovinos(tester, acervoDeMentira());
      await tester.tap(find.text('Coruja'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Excluir'));
      await tester.pumpAndSettle();
      expect(find.text('Excluir Coruja?'), findsOneWidget);
      await tester.tap(find.text('Cancelar'));
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsNothing);
      expect(find.byType(BovinoScreen), findsOneWidget);
      await excluirRespondendo(tester, 'Excluir');
      expect(find.byType(BovinoScreen), findsNothing);
      expect(find.text('Coruja'), findsNothing);
      expect(find.byType(ListTile), findsOneWidget);
    },
  );
  testWidgets(
    'a API não deixa excluir o bovino inativo (409): o detalhe mostra a frase',
    (tester) async {
      await abrirOsBovinos(tester, acervoDeMentira());
      await tester.tap(find.text('Brisa'));
      await tester.pumpAndSettle();
      await excluirRespondendo(tester, 'Excluir');
      expect(find.text('Bovino 2 esta inativo'), findsOneWidget);
      expect(find.byType(BovinoScreen), findsOneWidget);
    },
  );
  // A busca e os avisos.
  testWidgets('a busca pede à API só os bovinos com o texto no nome', (tester) async {
    await abrirOsBovinos(tester, acervoDeMentira());
    await buscar(tester, 'oruj');
    expect(ultimoEndereco!.queryParameters['nome'], 'oruj');
    expect(find.text('Coruja'), findsOneWidget);
    expect(find.text('Brisa'), findsNothing);
    expect(find.byType(ListTile), findsOneWidget);
  });
  testWidgets('a busca sem resultado diz o que foi procurado', (tester) async {
    await abrirOsBovinos(tester, acervoDeMentira());
    await buscar(tester, 'xyz');
    expect(find.text('Nenhum bovino com "xyz" no nome.'), findsOneWidget);
    expect(find.byType(ListTile), findsNothing);
  });
  testWidgets('a busca vazia volta a lista inteira, sem o ?nome=', (tester) async {
    await abrirOsBovinos(tester, acervoDeMentira());
    await buscar(tester, 'oruj');
    await buscar(tester, '');
    expect(ultimoEndereco!.hasQuery, isFalse);
    expect(find.byType(ListTile), findsNWidgets(2));
  });
  testWidgets('depois de salvar, a lista pede de novo com a mesma busca', (tester) async {
    await abrirOsBovinos(tester, acervoDeMentira());
    await buscar(tester, 'oruj');
    await preencherOFormulario(tester, 'Estrela', 'Jersey');
    await tester.tap(find.text('Salvar'));
    await tester.pumpAndSettle();
    expect(find.byType(ListTile), findsOneWidget);
    expect(find.text('Coruja'), findsOneWidget);
    expect(find.text('Brisa'), findsNothing);
  });
  // O filtro dos disponíveis e o x que limpa a busca.
  testWidgets('o filtro Só os disponíveis pede à API o ?disponivel=true', (tester) async {
    await abrirOsBovinos(tester, acervoDeMentira());
    await tester.tap(find.text('Só os ativos'));
    await tester.pumpAndSettle();
    expect(ultimoEndereco!.queryParameters['disponivel'], 'true');
    expect(find.text('Coruja'), findsOneWidget);
    expect(find.text('Brisa'), findsNothing);
  });
  testWidgets('desligar o filtro volta a lista inteira', (tester) async {
    await abrirOsBovinos(tester, acervoDeMentira());
    await tester.tap(find.text('Só os ativos'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Só os ativos'));
    await tester.pumpAndSettle();
    expect(ultimoEndereco!.hasQuery, isFalse);
    expect(find.byType(ListTile), findsNWidgets(2));
  });
  testWidgets('a busca e o filtro vão juntos: ?nome=...&disponivel=true', (tester) async {
    await abrirOsBovinos(tester, acervoDeMentira());
    await buscar(tester, 'Brisa');
    await tester.tap(find.text('Só os ativos'));
    await tester.pumpAndSettle();
    expect(ultimoEndereco!.queryParameters, {'nome': 'Brisa', 'disponivel': 'true'});
    expect(find.text('Nenhum bovino com "Brisa" no nome.'), findsOneWidget);
  });
  testWidgets('o x apaga a busca e volta a lista inteira', (tester) async {
    await abrirOsBovinos(tester, acervoDeMentira());
    await buscar(tester, 'Coruja');
    await tester.tap(find.byTooltip('Limpar a busca'));
    await tester.pumpAndSettle();
    expect(ultimoEndereco!.hasQuery, isFalse);
    expect(find.byType(ListTile), findsNWidgets(2));
    expect(find.text('oruj'), findsNothing);
  });
  testWidgets('salvar mostra o aviso verde: Bovino salvo, já na lista', (tester) async {
    await abrirOsBovinos(tester, acervoDeMentira());
    await preencherOFormulario(tester, 'Estrela', 'Roxinha');
    await tester.tap(find.text('Salvar'));
    await tester.pumpAndSettle();
    expect(find.byType(FormularioScreen), findsNothing);
    expect(find.widgetWithText(SnackBar, 'Bovino salvo'), findsOneWidget);
  });
  testWidgets('a recusa da API mostra o aviso vermelho, e a frase fica no formulário', (tester) async {
    await abrirOsBovinos(tester, acervoDeMentira());
    await preencherOFormulario(tester, 'Coruja', 'Roxinha');
    await tester.tap(find.text('Salvar'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(SnackBar, 'Não deu para salvar'), findsOneWidget);
    expect(find.text('Ja existe um bovino chamado Coruja'), findsOneWidget);
    expect(find.byType(FormularioScreen), findsOneWidget);
  });
  testWidgets('excluir mostra o aviso: Bovino excluído; o inativo, Não deu para excluir', (tester) async {
    await abrirOsBovinos(tester, acervoDeMentira());
    await tester.tap(find.text('Coruja'));
    await tester.pumpAndSettle();
    await excluirRespondendo(tester, 'Excluir');
    expect(find.widgetWithText(SnackBar, 'Bovino excluído'), findsOneWidget);
    await tester.tap(find.text('Brisa'));
    await tester.pumpAndSettle();
    await excluirRespondendo(tester, 'Excluir');
    expect(find.widgetWithText(SnackBar, 'Não deu para excluir'), findsOneWidget);
    expect(find.text('Bovino 2 esta inativo'), findsOneWidget);
  });
  testWidgets(
    'depois de um F5 no formulário (a primeira tela da pilha), ele mostra a lista',
    (tester) async {
      await abrirOsBovinos(tester, acervoDeMentira());
      Navigator.of(tester.element(find.byType(BovinosScreen)))
          .pushNamedAndRemoveUntil(AppRoutes.formulario, (rota) => false);
      await tester.pumpAndSettle();
      expect(find.byType(FormularioScreen), findsOneWidget);
      expect(find.text('Novo bovino'), findsNothing);
      expect(find.text('Brisa'), findsOneWidget);
    },
  );

  // O service testado sozinho, sem tela nenhuma: é o que as camadas compram.
  test('o service recusa campos vazios sem nem chamar a API', () async {
    final sessao = sessaoDeMentira();
    pedidos = 0;

    await expectLater(sessao.entrar('', ''), throwsA(isA<ErroDeLogin>()));
    await expectLater(
      sessao.cadastrar('', '', ''),
      recusadoCom('Preencha o nome, o e-mail e a senha'),
    );
    expect(pedidos, 0);
    expect(sessao.logado, isFalse);
  });

  test('entrar e sair mudam a sessão e avisam quem está de olho', () async {
    final sessao = sessaoDeMentira();
    var avisos = 0;
    sessao.addListener(() => avisos++);

    await sessao.entrar('ana@bovino.com', 'segredo123');
    expect(sessao.token, 'token-de-ana@bovino.com');
    expect(sessao.usuario?.nome, 'Ana');
    expect(avisos, 1);

    await sessao.sair();
    expect(sessao.logado, isFalse);
    expect(sessao.usuario, isNull);
    expect(avisos, 2);
  });

  test(
    'cadastrar cria a conta e já entra com ela, pelo mesmo caminho do login',
    () async {
      final sessao = sessaoDeMentira();

      await sessao.cadastrar('Bia', 'bia@bovino.com', 'segredo456');

      expect(sessao.logado, isTrue);
      expect(sessao.usuario?.nome, 'Bia');
      expect(sessao.usuario?.email, 'bia@bovino.com');
      expect(sessao.token, 'token-de-bia@bovino.com');
    },
  );

  test('o service traduz a recusa da API: e-mail repetido (409) e campo inválido (422)', () async {
    final sessao = sessaoDeMentira();

    await expectLater(
      sessao.cadastrar('Ana', 'ana@bovino.com', 'segredo123'),
      recusadoCom('Já existe uma conta com este e-mail'),
    );
    await expectLater(
      sessao.cadastrar('Bia', 'bia@bovino.com', '123'),
      recusadoCom('senha: String should have at least 6 characters'),
    );
    expect(sessao.logado, isFalse);
    expect(await tokenGuardado(), isNull);
  });

  test('entrar guarda o token no aparelho', () async {
    final sessao = sessaoDeMentira();

    await sessao.entrar('ana@bovino.com', 'segredo123');

    expect(await tokenGuardado(), 'token-de-ana@bovino.com');
  });

  test('restaurar devolve a sessão a quem tem um token guardado', () async {
    final sessao = sessaoDeMentira(
      guardado: {'token': 'token-de-ana@bovino.com'},
    );
    pedidos = 0;

    await sessao.restaurar();

    expect(sessao.logado, isTrue);
    expect(sessao.usuario?.nome, 'Ana');
    expect(pedidos, 1);
  });

  test('restaurar sem token guardado não pede nada à API', () async {
    final sessao = sessaoDeMentira();
    pedidos = 0;

    await sessao.restaurar();

    expect(sessao.logado, isFalse);
    expect(pedidos, 0);
  });

  test('restaurar apaga o token que a API não aceita mais', () async {
    final sessao = sessaoDeMentira(guardado: {'token': 'token-vencido'});

    await sessao.restaurar();

    expect(sessao.logado, isFalse);
    expect(await tokenGuardado(), isNull);
  });

  test('sair apaga o token guardado no aparelho', () async {
    final sessao = sessaoDeMentira(
      guardado: {'token': 'token-de-ana@bovino.com'},
    );
    await sessao.restaurar();
    expect(sessao.logado, isTrue);

    await sessao.sair();

    expect(await tokenGuardado(), isNull);
  });

  test(
    'o repositório manda o token no cabeçalho e devolve objetos Bovino',
    () async {
      String? cabecalho;
      final cliente = MockClient((pedido) async {
        cabecalho = pedido.headers['Authorization'];
        return http.Response(jsonEncode(doisBovinos), 200);
      });

      final bovinos = await BovinoRepository(cliente: cliente).listar('tk-123');

      expect(cabecalho, 'Bearer tk-123');
      expect(bovinos, hasLength(2));
      expect(bovinos.first, isA<Bovino>());
      expect(bovinos.first.nome, 'Coruja');
      expect(bovinos.last.status, isFalse);
    },
  );

  test(
    'o repositório busca um bovino só pelo id, com o token: GET /bovinos/2',
    () async {
      String? caminho;
      String? cabecalho;
      final cliente = MockClient((pedido) async {
        caminho = pedido.url.path;
        cabecalho = pedido.headers['Authorization'];
        return http.Response(jsonEncode(doisBovinos.last), 200);
      });

      final bovino = await BovinoRepository(cliente: cliente)
          .buscar('tk-123', 2);

      expect(caminho, '/bovinos/2');
      expect(cabecalho, 'Bearer tk-123');
      expect(bovino.nome, 'Brisa');
    },
  );

  test(
    'o service dos bovinos traduz a recusa: a frase da API vai para a tela',
    () async {
      final sessao = sessaoDeMentira();
      await sessao.entrar('ana@bovino.com', 'segredo123');
      final recusa = apiDeBovinos(401, {'detail': 'Token invalido ou vencido'});
      final servico = BovinoService(BovinoRepository(cliente: recusa), sessao);

      await expectLater(
        servico.listar(),
        throwsA(
          isA<ErroDeBovinos>().having(
            (e) => '$e',
            'texto',
            'Token invalido ou vencido',
          ),
        ),
      );
    },
  );
}
