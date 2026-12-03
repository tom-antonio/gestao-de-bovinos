import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';

import 'package:frontend/repositories/bovino_repository.dart';
import 'package:frontend/repositories/usuario_repository.dart';
import 'package:frontend/screens/bovinos_screen.dart';
import 'package:frontend/services/bovino_service.dart';
import 'package:frontend/services/sessao_service.dart';

// A lista pede os bovinos à API. Aqui, quem responde é uma API de mentira: para
// qualquer pedido, ela devolve o texto que o teste escolheu.
Future<void> abrirALista(WidgetTester tester, String respostaDaApi) async {
  final api = MockClient((pedido) async => http.Response(respostaDaApi, 200));
  final sessao = SessaoService(UsuarioRepository());
  sessao.token = 'um-token';
  final bovinos = BovinoService(BovinoRepository(cliente: api), sessao);

  await tester.pumpWidget(
    Provider.value(
      value: bovinos,
      child: const MaterialApp(home: BovinosScreen()),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('a lista mostra o bovino que a API devolveu', (tester) async {
    await abrirALista(
      tester,
      '[{"id": 1, "nome": "Coruja", "nome_mae": "Roxinha", "raca": "Angus", "status": true}]',
    );

    expect(find.text('Coruja'), findsOneWidget);
    expect(find.text('Nenhum bovino ainda.'), findsNothing);
  });

  testWidgets('sem bovino nenhum, a lista avisa que está vazia', (tester) async {
    await abrirALista(tester, '[]');

    expect(find.text('Nenhum bovino ainda.'), findsOneWidget);
  });
}
