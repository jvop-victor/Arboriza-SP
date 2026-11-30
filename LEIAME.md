# Arboriza SP - Painel administrativo

## Instalação (XAMPP, MySQL na porta 3307, sem senha)
1. Copie esta pasta para `C:\xampp\htdocs\arboriza_admin`.
2. Crie o banco completo (apaga e recria o `arborizacao_sp`):

       cd C:\xampp\htdocs\arboriza_admin
       C:\xampp\mysql\bin\mysql.exe -u root -h 127.0.0.1 -P 3307 --default-character-set=utf8mb4 < banco\arborizacao_sp_completo.sql

3. (Opcional) Dados de exemplo: `banco\dados_exemplo.sql`.
4. Confira a conexão em `conexao.php` e abra `http://localhost/arboriza_admin/teste_conexao.php`.
5. Entre em `http://localhost/arboriza_admin/login.php`.

## Usuários de teste (senha 123 para todos)
| Usuário   | Perfil        | Pode |
|-----------|---------------|------|
| admin     | Administrador | Tudo, inclusive usuários, cidades, espécies, exclusões e andamento dos pedidos |
| atendente | Atendente     | Abrir e editar pedidos; cadastrar e editar clientes; ver pedidos e relatórios |
| consulta  | Consulta      | Somente ver início, pedidos e relatórios |

As permissões ficam na constante `PERMISSOES` de `funcoes.php`.
Troque as senhas de teste antes de publicar o site.

## Arquivos
| Arquivo | Função |
|---|---|
| login.php / logout.php / valida_sessao.php | Autenticação e proteção das páginas |
| funcoes.php | Perfis e permissões, CSRF, imagens, CPF, mensagens |
| cabecalho.php / rodape.php | Topo (menu por perfil) e rodapé |
| index.php | Início: fluxo de pedidos, fila e módulos |
| listagem_pedidos.php | Painel de pedidos com filtros e ações do fluxo |
| cadastro_pedido.php | Abrir e editar pedidos |
| cadastro_cliente.php | Clientes (CPF com máscara e validação) |
| cadastro_cidade.php / cadastro_especie.php | Cidades e espécies (com foto) |
| relatorios.php | Relatórios lidos das views |
| usuarios.php | Usuários e perfis (somente administrador) |
| banco/ | Scripts SQL (banco completo, dados de exemplo, teste de índices) |
| geraSenha.php | `php geraSenha.php MinhaSenha` gera um hash para a tabela `usuarios` |

Para testar com CPFs falsos (111.111.111-11), mude `VALIDAR_CPF_REAL` para `false` em `funcoes.php`.
