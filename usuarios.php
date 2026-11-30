<?php
/*
 * =============================================
 * ARQUIVO: usuarios.php
 * FUNÇÃO: Gerenciar os usuários do site e seus perfis
 * =============================================
 *
 * Tabela: usuarios (id, usuario, senha, perfil)
 * Somente o administrador acessa esta página.
 *
 * Perfis: admin, atendente e consulta (veja PERMISSOES em funcoes.php).
 * A senha é sempre guardada como hash bcrypt (password_hash).
 *
 *   C -> POST sem id         -> INSERT
 *   R -> SELECT ao carregar  -> tabela no final da página
 *   U -> POST com id         -> UPDATE do perfil (e da senha, se preenchida)
 *   D -> POST acao=excluir   -> DELETE
 *
 * Proteções: ninguém exclui o próprio usuário e o sistema nunca fica
 * sem administrador (não dá para excluir nem rebaixar o último).
 */
include('valida_sessao.php');
include('conexao.php');
include('funcoes.php');
exigir_permissao($conn, 'usuarios'); // somente administrador

$mensagem = null;
$class    = null;

function total_admins(mysqli $conn): int
{
    return (int)$conn->query("SELECT COUNT(*) AS total FROM usuarios WHERE perfil = 'admin'")->fetch_assoc()['total'];
}

function buscar_usuario(mysqli $conn, int $id): ?array
{
    $stmt = $conn->prepare("SELECT id, usuario, perfil FROM usuarios WHERE id = ?");
    $stmt->bind_param("i", $id);
    $stmt->execute();
    $u = $stmt->get_result()->fetch_assoc();
    $stmt->close();
    return $u ?: null;
}

$usuario_form = ['id' => '', 'usuario' => '', 'perfil' => 'atendente'];
$editando     = false;

// -----------------------------------------------
// READ — carrega o usuário para edição
// -----------------------------------------------
if (isset($_GET['edit_id'])) {
    $achado = buscar_usuario($conn, intval($_GET['edit_id']));
    if ($achado) {
        $usuario_form = $achado;
        $editando     = true;
    }
}

// -----------------------------------------------
// CREATE / UPDATE / DELETE
// -----------------------------------------------
if ($_SERVER['REQUEST_METHOD'] == 'POST') {

    if (!csrf_valido()) {
        $mensagem = "Sessão expirada. Recarregue a página e tente de novo.";
        $class    = "error";

    } elseif (($_POST['acao'] ?? '') === 'excluir') {
        // ---- DELETE ----
        $id    = intval($_POST['id'] ?? 0);
        $alvo  = buscar_usuario($conn, $id);

        if (!$alvo) {
            $mensagem = "Usuário não encontrado.";
            $class    = "error";
        } elseif ($id === (int)$_SESSION['usuario_id']) {
            $mensagem = "Você não pode excluir o seu próprio usuário.";
            $class    = "error";
        } elseif ($alvo['perfil'] === 'admin' && total_admins($conn) <= 1) {
            $mensagem = "Não é possível excluir o último administrador.";
            $class    = "error";
        } else {
            try {
                $stmt = $conn->prepare("DELETE FROM usuarios WHERE id = ?");
                $stmt->bind_param("i", $id);
                $stmt->execute();
                $stmt->close();
                redirecionar('usuarios.php', 'Usuário "' . $alvo['usuario'] . '" excluído!');
            } catch (mysqli_sql_exception $e) {
                $mensagem = "Erro ao excluir: " . $e->getMessage();
                $class    = "error";
            }
        }

    } else {
        // ---- CREATE / UPDATE ----
        $id     = intval($_POST['id'] ?? 0);
        $nome   = trim($_POST['usuario'] ?? '');
        $perfil = $_POST['perfil'] ?? '';
        $senha  = $_POST['senha'] ?? '';

        // Mantém o que a pessoa digitou caso dê erro
        $usuario_form = ['id' => $id ?: '', 'usuario' => $nome, 'perfil' => $perfil];
        $editando     = ($id > 0);

        $alvo = $id ? buscar_usuario($conn, $id) : null;

        if ($id && !$alvo) {
            $mensagem = "Usuário não encontrado.";
            $class    = "error";
        } elseif (!$id && !preg_match('/^[A-Za-z0-9._-]{3,50}$/', $nome)) {
            $mensagem = "O usuário deve ter de 3 a 50 caracteres: letras, números, ponto, hífen ou sublinhado.";
            $class    = "error";
        } elseif (!array_key_exists($perfil, PERFIS)) {
            $mensagem = "Escolha o perfil do usuário.";
            $class    = "error";
        } elseif ((!$id || $senha !== '') && strlen($senha) < SENHA_MINIMA) {
            $mensagem = "A senha deve ter pelo menos " . SENHA_MINIMA . " caracteres.";
            $class    = "error";
        } elseif (strlen($senha) > 72) {
            $mensagem = "A senha pode ter no máximo 72 caracteres.";
            $class    = "error";
        } elseif ($alvo && $alvo['perfil'] === 'admin' && $perfil !== 'admin' && total_admins($conn) <= 1) {
            $mensagem = "Não é possível rebaixar o último administrador.";
            $class    = "error";
        } else {
            try {
                if ($id) {
                    if ($senha !== '') {
                        $hash = password_hash($senha, PASSWORD_BCRYPT);
                        $stmt = $conn->prepare("UPDATE usuarios SET perfil = ?, senha = ? WHERE id = ?");
                        $stmt->bind_param("ssi", $perfil, $hash, $id);
                    } else {
                        $stmt = $conn->prepare("UPDATE usuarios SET perfil = ? WHERE id = ?");
                        $stmt->bind_param("si", $perfil, $id);
                    }
                    $ok = "Usuário atualizado com sucesso!";
                } else {
                    $hash = password_hash($senha, PASSWORD_BCRYPT);
                    $stmt = $conn->prepare("INSERT INTO usuarios (usuario, senha, perfil) VALUES (?,?,?)");
                    $stmt->bind_param("sss", $nome, $hash, $perfil);
                    $ok = "Usuário cadastrado com sucesso!";
                }
                $stmt->execute();
                $stmt->close();
                redirecionar('usuarios.php', $ok);
            } catch (mysqli_sql_exception $e) {
                $mensagem = ($e->getCode() == 1062)
                    ? "Já existe um usuário chamado \"$nome\"."
                    : "Erro: " . $e->getMessage();
                $class = "error";
            }
        }
    }
}

// -----------------------------------------------
// READ — listagem
// -----------------------------------------------
$usuarios = $conn->query("SELECT id, usuario, perfil FROM usuarios
                          ORDER BY FIELD(perfil, 'admin', 'atendente', 'consulta'), usuario");

// Quadro "o que cada perfil pode fazer" (lido de PERMISSOES; null = todos)
$matriz = [
    'Ver início, pedidos e relatórios'          => null,
    'Abrir e editar pedidos'                    => 'pedidos_gravar',
    'Cadastrar e editar clientes'               => 'clientes_gravar',
    'Iniciar, finalizar e cancelar pedidos'     => 'pedidos_fluxo',
    'Excluir registros'                         => 'excluir',
    'Gerenciar cidades e espécies'              => 'cadastros',
    'Gerenciar usuários do sistema'             => 'usuarios',
];

$titulo_pagina = $editando ? 'Editar usuário' : 'Usuários';
$pagina_ativa  = 'usuarios';
include('cabecalho.php');
?>

<div class="page-header-bar">
    <h2><?php echo $editando ? 'Editar usuário' : 'Novo usuário'; ?></h2>
    <div class="header-actions">
        <a href="index.php" class="btn-back">Voltar ao início</a>
    </div>
</div>

<?php mostrar_mensagem($mensagem, $class); ?>

<form method="post" action="" autocomplete="off">
    <?php echo csrf_campo(); ?>
    <input type="hidden" name="id" value="<?php echo h($usuario_form['id']); ?>">

    <div class="form-grid">

        <div class="form-group">
            <label for="usuario">Usuário <span class="req">*</span></label>
            <input type="text" id="usuario" name="usuario" maxlength="50"
                value="<?php echo h($usuario_form['usuario']); ?>"
                <?php echo $editando ? 'readonly' : 'required'; ?>
                placeholder="Ex: maria.silva">
            <?php if ($editando): ?>
                <small>O nome de usuário não pode ser alterado.</small>
            <?php endif; ?>
        </div>

        <div class="form-group">
            <label for="perfil">Perfil <span class="req">*</span></label>
            <select id="perfil" name="perfil" required>
                <?php foreach (PERFIS as $valor => $rotulo): ?>
                    <option value="<?php echo $valor; ?>" <?php echo $usuario_form['perfil'] === $valor ? 'selected' : ''; ?>>
                        <?php echo h($rotulo); ?>
                    </option>
                <?php endforeach; ?>
            </select>
        </div>

        <div class="form-group">
            <label for="senha">Senha <?php echo $editando ? '' : '<span class="req">*</span>'; ?></label>
            <input type="password" id="senha" name="senha" maxlength="72"
                <?php echo $editando ? '' : 'required'; ?>
                autocomplete="new-password"
                placeholder="<?php echo $editando ? 'Deixe vazio para manter a atual' : 'Mínimo de ' . SENHA_MINIMA . ' caracteres'; ?>">
            <small>A senha é guardada como hash e não pode ser consultada depois.</small>
        </div>

        <div class="form-actions">
            <button type="submit" class="btn-primary">
                <?php echo $editando ? 'Atualizar' : 'Cadastrar'; ?>
            </button>
            <?php if ($editando): ?>
                <a href="usuarios.php" class="btn-back">Cancelar</a>
            <?php endif; ?>
        </div>
    </div>
</form>

<h3>Usuários cadastrados</h3>

<div class="table-container">
    <table>
        <thead>
            <tr>
                <th>Usuário</th>
                <th>Perfil</th>
                <th class="col-acoes">Ações</th>
            </tr>
        </thead>
        <tbody>
            <?php while ($row = $usuarios->fetch_assoc()): ?>
                <?php $sou_eu = ((int)$row['id'] === (int)$_SESSION['usuario_id']); ?>
                <tr>
                    <td>
                        <?php echo h($row['usuario']); ?>
                        <?php if ($sou_eu): ?><small>Você está logado com este usuário</small><?php endif; ?>
                    </td>
                    <td><?php echo badge_perfil($row['perfil']); ?></td>
                    <td>
                        <div class="action-buttons">
                            <a href="?edit_id=<?php echo (int)$row['id']; ?>" class="btn-edit">Editar</a>
                            <?php if (!$sou_eu): ?>
                                <?php echo botao_post(
                                    'excluir',
                                    ['id' => $row['id']],
                                    'Excluir',
                                    'btn-delete',
                                    'Excluir o usuário ' . $row['usuario'] . '?',
                                    'Excluir ' . $row['usuario']
                                ); ?>
                            <?php endif; ?>
                        </div>
                    </td>
                </tr>
            <?php endwhile; ?>
        </tbody>
    </table>
</div>

<h3>O que cada perfil pode fazer</h3>

<div class="table-container">
    <table>
        <thead>
            <tr>
                <th>Ação</th>
                <?php foreach (PERFIS as $rotulo): ?>
                    <th><?php echo h($rotulo); ?></th>
                <?php endforeach; ?>
            </tr>
        </thead>
        <tbody>
            <?php foreach ($matriz as $acao => $permissao): ?>
                <tr>
                    <td><?php echo h($acao); ?></td>
                    <?php foreach (array_keys(PERFIS) as $chave): ?>
                        <?php $sim = ($permissao === null) || perfil_pode($chave, $permissao); ?>
                        <td><span class="<?php echo $sim ? 'perm-sim' : 'perm-nao'; ?>"><?php echo $sim ? 'Sim' : 'Não'; ?></span></td>
                    <?php endforeach; ?>
                </tr>
            <?php endforeach; ?>
        </tbody>
    </table>
</div>

<?php include('rodape.php'); ?>
