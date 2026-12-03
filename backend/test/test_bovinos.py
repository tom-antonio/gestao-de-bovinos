"""Cada teste faz pedidos de verdade à API, sem uvicorn e sem o seu banco."""

BOVINO = {"nome": "Brisa", "raca": "Gir", "nome_mae": "Branca de Neve", "status": "True"}


# Cria a conta, faz o login e devolve o cabeçalho com o token.
def entrar(cliente, email):
    cliente.post("/usuarios/", json={"nome": "Teste", "email": email, "senha": "segredo123"})
    dados = {"username": email, "password": "segredo123"}
    resposta = cliente.post("/usuarios/login", data=dados)
    return {"Authorization": "Bearer " + resposta.json()["access_token"]}


def test_criar_um_bovino_devolve_201_com_o_nome(cliente):
    ana = entrar(cliente, "ana@ifg.edu.br")

    resposta = cliente.post("/bovinos/", json=BOVINO, headers=ana)

    assert resposta.status_code == 201
    assert resposta.json()["nome"] == "Brisa"

def test_sem_token_a_api_recusa(cliente):
    resposta = cliente.get("/bovinos/")
    assert resposta.status_code == 401

def test_o_bruno_nao_ve_o_livro_da_ana(cliente):
    ana = entrar(cliente, "ana@ifg.edu.br")
    bruno = entrar(cliente, "bruno@ifg.edu.br")
    cliente.post("/bovinos/", json=BOVINO, headers=ana)
    lista_da_ana = cliente.get("/bovinos/", headers=ana).json()
    lista_do_bruno = cliente.get("/bovinos/", headers=bruno).json()
    assert len(lista_da_ana) == 1
    assert lista_do_bruno == []

def test_editar_muda_o_nome(cliente):
    ana = entrar(cliente, "ana@ifg.edu.br")
    bovino = cliente.post("/bovinos/", json=BOVINO, headers=ana).json()
    mudanca = {"nome": "Brisa"}
    resposta = cliente.patch(f"/bovinos/{bovino['id']}", json=mudanca, headers=ana)
    assert resposta.status_code == 200
    assert resposta.json()["nome"] == "Brisa"

def test_excluir_tira_o_bovino_da_lista(cliente):
    ana = entrar(cliente, "ana@ifg.edu.br")
    bovino = cliente.post("/bovinos/", json=BOVINO, headers=ana).json()
    resposta = cliente.delete(f"/bovinos/{bovino['id']}", headers=ana)
    assert resposta.status_code == 204
    assert cliente.get("/bovinos/", headers=ana).json() == []

def test_bovino_que_nao_existe_devolve_404(cliente):
    ana = entrar(cliente, "ana@ifg.edu.br")
    resposta = cliente.get("/bovinos/999", headers=ana)
    assert resposta.status_code == 404

def test_o_mesmo_nome_duas_vezes_devolve_409(cliente):
    ana = entrar(cliente, "ana@ifg.edu.br")
    cliente.post("/bovinos/", json=BOVINO, headers=ana)
    resposta = cliente.post("/bovinos/", json=BOVINO, headers=ana)
    assert resposta.status_code == 409

def test_a_busca_devolve_so_o_que_combina(cliente):
    ana = entrar(cliente, "ana@ifg.edu.br")
    cliente.post("/bovinos/", json=BOVINO, headers=ana)
    cliente.post("/bovinos/", json={"nome": "Brisa", "status": False}, headers=ana)
    resposta = cliente.get("/bovinos/", params={"nome": "brisa"}, headers=ana)
    assert len(resposta.json()) == 1
    assert resposta.json()[0]["nome"] == "Brisa"

def test_senha_errada_devolve_401(cliente):
    entrar(cliente, "ana@ifg.edu.br")
    dados = {"username": "ana@ifg.edu.br", "password": "senha-errada"}
    resposta = cliente.post("/usuarios/login", data=dados)
    assert resposta.status_code == 401