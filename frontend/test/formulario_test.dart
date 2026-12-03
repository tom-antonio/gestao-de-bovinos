import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:frontend/screens/formulario_screen.dart';

// O formulário precisa de uma tela embaixo dele: sozinho na pilha, ele mostra a
// lista (é o caso do F5). Esta tela de baixo é só do teste.
Future<void> abrirOFormulario(WidgetTester tester) async {
  await tester.pumpWidget(const MaterialApp(home: Scaffold()));
  Navigator.of(tester.element(find.byType(Scaffold))).push(
    MaterialPageRoute(builder: (_) => const FormularioScreen()),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('o formulário vazio mostra as mensagens de validação', (
    tester,
  ) async {
    await abrirOFormulario(tester);

    await tester.tap(find.text('Salvar'));
    await tester.pump();

    expect(find.text('Informe o nome do bovino'), findsOneWidget);
    expect(find.text('Informe a raça do bovino'), findsOneWidget);
    expect(find.text('Informe o nome da mãe do bovino'), findsOneWidget);
  });

  testWidgets('com o nome e a mãe preenchidos, só a raça continua recusada', (
    tester,
  ) async {
    await abrirOFormulario(tester);
    await tester.enterText(find.byType(TextFormField).at(0), 'Brisa');
    await tester.enterText(find.byType(TextFormField).at(2), 'Branca de Neve');
    await tester.tap(find.text('Salvar'));
    await tester.pump();
    expect(find.text('Informe o nome do bovino'), findsNothing);
    expect(find.text('Informe a raça do bovino'), findsOneWidget);
    expect(find.text('Informe o nome da mãe do bovino'), findsNothing);
  });
}