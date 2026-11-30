import '../models/bovino.dart';
import '../repositories/bovino_repository.dart';
import '../repositories/usuario_repository.dart';
import 'sessao_service.dart';

// A recusa dos bovinos, com a frase que a tela mostra.
class ErroDeBovinos implements Exception {
  ErroDeBovinos(this.mensagem);

  final String mensagem;

  // O texto do erro quando a tela o mostra: é o __str__ do Python.
  @override
  String toString() => mensagem;
}

// As regras dos bovinos. Não guarda estado (não é um ChangeNotifier): quem
// lembra se está carregando, se deu erro ou qual é a lista é a própria tela.
// O service pega o token na sessão, pede ao repositório e traduz a recusa.
class BovinoService {
  BovinoService(this.repositorio, this.sessao);

  final BovinoRepository repositorio;
  final SessaoService sessao;

  Future<List<Bovino>> listar({String busca = '', bool soAtivos = false}) async {
    try {
      // O guarda só abre a tela de bovinos com sessão: o token nunca é null aqui.
      return await repositorio.listar(sessao.token!, busca: busca, soAtivos: soAtivos);
    } on RecusaDaApi catch (e) {
      throw ErroDeBovinos(e.mensagem);
    } on Exception {
      // Uma falha de fora, como a rede: a API nem respondeu (o uvicorn parado).
      // Um erro do próprio código não é Exception: passa direto, e a tela o
      // mostra inteiro.
      throw ErroDeBovinos(
        'Não consegui falar com a API. O uvicorn está rodando?',
      );
    }
  }

  // Um bovino só, pelo id: as mesmas regras do listar.
  Future<Bovino> buscar(int id) async {
    try {
      return await repositorio.buscar(sessao.token!, id);
    } on RecusaDaApi catch (e) {
      throw ErroDeBovinos(e.mensagem);
    } on Exception {
      throw ErroDeBovinos(
        'Não consegui falar com a API. O uvicorn está rodando?',
      );
    }
  }

  // Criar, editar e excluir: o mesmo molde do listar. O token vem da sessão,
  // e a recusa da API (422, 409, 404) vira a frase que a tela mostra.
  Future<Bovino> criar(
    String nome,
    String raca,
    String nomeMae,
    bool status,
  ) async {
    try {
      return await repositorio.criar(
        sessao.token!,
        nome,
        raca,
        nomeMae,
        status,
      );
    } on RecusaDaApi catch (e) {
      throw ErroDeBovinos(e.mensagem);
    } on Exception {
      throw ErroDeBovinos(
        'Não consegui falar com a API. O uvicorn está rodando?',
      );
    }
  }

  Future<Bovino> atualizar(
    int id,
    String nome,
    String raca,
    String nomeMae,
    bool status,
  ) async {
    try {
      return await repositorio.atualizar(
        sessao.token!,
        id,
        nome,
        raca,
        nomeMae,
        status,
      );
    } on RecusaDaApi catch (e) {
      throw ErroDeBovinos(e.mensagem);
    } on Exception {
      throw ErroDeBovinos(
        'Não consegui falar com a API. O uvicorn está rodando?',
      );
    }
  }

  Future<void> excluir(int id) async {
    try {
      await repositorio.excluir(sessao.token!, id);
    } on RecusaDaApi catch (e) {
      throw ErroDeBovinos(e.mensagem);
    } on Exception {
      throw ErroDeBovinos(
        'Não consegui falar com a API. O uvicorn está rodando?',
      );
    }
  }
}
