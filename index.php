<?php
/*
 * =============================================
 * ARQUIVO: index.php
 * FUNÇÃO: Página inicial do painel
 * =============================================
 *
 * Primeira página após o login. Mostra:
 *   - quantos pedidos há em cada etapa do fluxo
 *   - os pedidos que esperam atendimento há mais tempo
 *   - o menu com os módulos que o perfil do usuário pode usar
 */
include('valida_sessao.php');
include('conexao.php');
include('funcoes.php');
exigir_permissao($conn); // confere o usuário e carrega o perfil

// Quantidade de pedidos por status (os que não existirem ficam com 0)
$contagem = array_fill_keys(array_keys(STATUS), 0);
$res = $conn->query("SELECT status, COUNT(*) AS total FROM pedidos GROUP BY status");
while ($l = $res->fetch_assoc()) {
    $contagem[$l['status']] = (int)$l['total'];
}

// Os 5 pedidos requisitados mais antigos (usa a view do banco)
$fila = $conn->query("SELECT * FROM vw_pedidos_requisitados
                      ORDER BY data_pedido, hora_pedido LIMIT 5");

$titulo_pagina = 'Início';
$pagina_ativa  = 'inicio';
include('cabecalho.php');
?>

<div class="page-header">
    <h1>Olá, <?php echo h($_SESSION['usuario']); ?></h1>
    <p>Acompanhe o andamento dos pedidos de arborização.</p>
</div>

<?php mostrar_mensagem(); ?>

<!-- Fluxo dos pedidos: requisitado -> em andamento -> finalizado -->
<nav class="pipeline" aria-label="Pedidos por etapa">
    <a class="stage stage-requisitado" href="listagem_pedidos.php?status=requisitado">
        <span class="stage-number"><?php echo $contagem['requisitado']; ?></span>
        <span class="stage-name">Requisitados</span>
        <span class="stage-desc">Aguardando início</span>
    </a>
    <a class="stage stage-em_andamento" href="listagem_pedidos.php?status=em_andamento">
        <span class="stage-number"><?php echo $contagem['em_andamento']; ?></span>
        <span class="stage-name">Em andamento</span>
        <span class="stage-desc">Equipe em campo</span>
    </a>
    <a class="stage stage-finalizado" href="listagem_pedidos.php?status=finalizado">
        <span class="stage-number"><?php echo $contagem['finalizado']; ?></span>
        <span class="stage-name">Finalizados</span>
        <span class="stage-desc">Serviço concluído</span>
    </a>
</nav>
<p class="pipeline-note">
    <?php echo $contagem['cancelado']; ?> pedido(s) cancelado(s) -
    <a href="listagem_pedidos.php?status=cancelado">ver cancelados</a>
</p>

<!-- Fila de espera -->
<h3>Esperando atendimento há mais tempo</h3>
<div class="table-container">
    <table>
        <thead>
            <tr>
                <th>Pedido</th>
                <th>Aberto em</th>
                <th>Serviço</th>
                <th>Endereço</th>
                <th>Cliente</th>
            </tr>
        </thead>
        <tbody>
            <?php if ($fila->num_rows > 0): ?>
                <?php while ($p = $fila->fetch_assoc()): ?>
                    <tr>
                        <td>#<?php echo (int)$p['id_pedido']; ?></td>
                        <td><?php echo data_br($p['data_pedido']) . ' ' . h(substr($p['hora_pedido'], 0, 5)); ?></td>
                        <td><?php echo h(SERVICOS[$p['tipo_servico']] ?? $p['tipo_servico']); ?></td>
                        <td>
                            <?php echo h($p['endereco_plantio']); ?>
                            <small><?php echo h($p['nome_cidade']); ?></small>
                        </td>
                        <td><?php echo h($p['cliente_nome']); ?></td>
                    </tr>
                <?php endwhile; ?>
            <?php else: ?>
                <tr>
                    <td colspan="5" class="empty-cell">Nenhum pedido aguardando.<?php if (pode('pedidos_gravar')): ?> <a href="cadastro_pedido.php">Abrir um novo pedido</a><?php endif; ?></td>
                </tr>
            <?php endif; ?>
        </tbody>
    </table>
</div>

<!-- Módulos: cada perfil vê só o que pode usar -->
<?php
// [arquivo, título, descrição, permissão exigida (null = todos)]
$modulos = [
    ['cadastro_pedido.php',    'Novo pedido',         'Plantio, poda, remoção ou vistoria',      'pedidos_gravar'],
    ['listagem_pedidos.php',   'Painel de pedidos',   'Filtre e acompanhe cada pedido',          null],
    ['cadastro_cliente.php',   'Clientes',            'Cadastre e edite solicitantes',           'clientes_gravar'],
    ['cadastro_cidade.php',    'Cidades',             'Cidades e regiões atendidas',             'cadastros'],
    ['cadastro_especie.php',   'Espécies de árvores', 'Catálogo com foto e porte',               'cadastros'],
    ['relatorios.php',         'Relatórios',          'Resumo por cidade e por cliente',         null],
    ['usuarios.php',           'Usuários do sistema', 'Crie acessos e defina os perfis',         'usuarios'],
];
?>
<h3>Módulos</h3>
<div class="menu-grid">
    <?php foreach ($modulos as [$arquivo, $titulo, $descricao, $permissao]): ?>
        <?php if ($permissao !== null && !pode($permissao)) continue; ?>
        <div class="menu-card">
            <a href="<?php echo $arquivo; ?>">
                <div class="menu-card-title"><?php echo h($titulo); ?></div>
                <div class="menu-card-desc"><?php echo h($descricao); ?></div>
            </a>
        </div>
    <?php endforeach; ?>
</div>

<?php include('rodape.php'); ?>
