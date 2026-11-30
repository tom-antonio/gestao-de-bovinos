import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/bovino.dart';
import '../routes.dart';
import '../services/bovino_service.dart';
import '../widgets/app_drawer.dart';

// A lista dos bovinos de quem está logado, vinda da API. A tela tem quatro
// estados, um de cada vez: carregando, erro, lista vazia e a lista.
class BovinosScreen extends StatefulWidget {
  const BovinosScreen({super.key});

  @override
  State<BovinosScreen> createState() => _BovinosScreenState();
}

class _BovinosScreenState extends State<BovinosScreen> {
  // O pedido à API: nasce UMA vez, quando a tela nasce, e só é refeito no
  // Tentar de novo. Criado dentro do build, sairia de novo a cada redesenho.
  late Future<List<Bovino>> bovinos;
  // O que a pessoa procurou: '' é a lista inteira.
  String busca = '';

  @override
  void initState() {
    super.initState();
    bovinos = context.read<BovinoService>().listar();
  }

  void pedirDeNovo() {
    setState(() {
      bovinos = context.read<BovinoService>().listar(busca: busca);
    });
  }

  // O Enter no campo de busca: guarda o texto e pede de novo. Quem filtra é a
  // API (o ?nome=), e não a tela.
  void buscar(String texto) {
    busca = texto.trim();
    pedirDeNovo();
  }


   // Os quatro estados da lista, como antes; vazia, a frase diz o que foi buscado.
  Widget listaDosBovinos() {
    return FutureBuilder<List<Bovino>>(
      future: bovinos,
      builder: (context, snapshot) {
        // 1. Carregando: a resposta ainda não chegou.
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        // 2. Erro: a API recusou, ou nem respondeu.
        if (snapshot.hasError) {
          return Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.cloud_off, size: 56),
                const SizedBox(height: 16),
                const Text('Não consegui carregar os bovinos'),
                const SizedBox(height: 8),
                Text(
                  '${snapshot.error}',
                  style: const TextStyle(color: Colors.red),
                ),
                const SizedBox(height: 16),
                ElevatedButton(
                  onPressed: pedirDeNovo,
                  child: const Text('Tentar de novo'),
                ),
              ],
            ),
          );
        }
        final lista = snapshot.data!;
        // 3. Vazia: o pedido deu certo, mas não há bovino nenhum.
        if (lista.isEmpty) {
          final frase = busca.isEmpty
              ? 'Nenhum bovino ainda.'
              : 'Nenhum bovino com "$busca" no nome.';
          return Center(child: Text(frase));
        }
        // 4. A lista: um ListTile por bovino. O toque abre o detalhe e leva só
        // o id: a tela do bovino busca o bovino de agora na API. O await espera
        // o detalhe fechar: com true (editou ou excluiu), a lista pede de novo.
        return ListView.builder(
          itemCount: lista.length,
          itemBuilder: (context, i) {
            final bovino = lista[i];
            return ListTile(
              leading: const Icon(Icons.menu_book),
              title: Text(bovino.nome),
              subtitle: Text(bovino.nomeMae),
              trailing: const Icon(Icons.chevron_right),
              onTap: () async {
                final mudou = await Navigator.pushNamed(context, AppRoutes.bovino, arguments: bovino.id);
                if (mudou == true) {
                  pedirDeNovo();
                }
              },
            );
          },
        );
      },
    );
  }
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Bovinos')),
      drawer: const AppDrawer(),
      body: Column(
        children: [
          // A busca: o Enter (onSubmitted) chama o buscar com o texto digitado.
          Padding(
            padding: const EdgeInsets.all(12),
            child: TextField(
              decoration: const InputDecoration(
                labelText: 'Buscar pelo nome',
                prefixIcon: Icon(Icons.search),
                border: OutlineInputBorder(),
              ),
              textInputAction: TextInputAction.search,
              onSubmitted: buscar,
            ),
          ),
          // A lista ocupa o resto da tela, embaixo da busca.
          Expanded(child: listaDosBovinos()),
        ],
      ),
      // O + abre o formulário vazio. Ele fecha com true quando salvou: aí, a
      // lista pede de novo, e o bovino novo aparece.
      floatingActionButton: FloatingActionButton(
        tooltip: 'Novo bovino',
        onPressed: () async {
          final salvou = await Navigator.pushNamed(context, AppRoutes.formulario);
          if (salvou == true) {
            pedirDeNovo();
          }
        },
        child: const Icon(Icons.add),
      ),
    );
  }
}