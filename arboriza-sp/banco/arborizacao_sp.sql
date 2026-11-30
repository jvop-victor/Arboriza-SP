-- =====================================================================
-- ARBORIZA SP — BANCO DE DADOS COMPLETO (arborizacao_sp)
-- =====================================================================
-- Este arquivo sozinho cria TUDO, na ordem certa:
--   1. Banco de dados (utf8mb4)
--   2. Tabelas: regioes, especies_arvores, clientes, pedidos, usuarios
--   3. Índices
--   4. Views:   vw_clientes_regioes, vw_pedidos_requisitados, vw_resumo_regioes
--   5. Procedures: novo_pedido_requisitado, atualizar_para_andamento,
--                  atualizar_para_finalizado, cancelar_pedido
--   6. Dados iniciais (cidades e espécies)
--   7. Usuários do site: admin, atendente e consulta (senha 123, em hash)
--   8. Usuários do MySQL com privilégio mínimo (u_consulta, u_atendente)
--
-- =====================================================================


-- =====================================================================
-- 1. BANCO DE DADOS
-- =====================================================================

CREATE DATABASE arborizacao_sp
    DEFAULT CHARACTER SET utf8mb4
    DEFAULT COLLATE utf8mb4_unicode_ci;

USE arborizacao_sp;


-- =====================================================================
-- 2. TABELAS
-- =====================================================================

-- 2.1 Cidades/Regiões de SP
CREATE TABLE regioes (
    id_cidade            INT AUTO_INCREMENT PRIMARY KEY,
    nome_cidade          VARCHAR(100) NOT NULL UNIQUE,
    regiao_metropolitana VARCHAR(80)  NOT NULL
);

-- 2.2 Espécies de árvores adequadas para arborização urbana em SP
--     "imagem" guarda só o caminho da foto enviada pelo painel (ex.: img/ab12cd34.jpg)
CREATE TABLE especies_arvores (
    id_especie      INT AUTO_INCREMENT PRIMARY KEY,
    nome_popular    VARCHAR(80)  NOT NULL UNIQUE,
    nome_cientifico VARCHAR(120) NOT NULL,
    porte           ENUM('pequeno', 'medio', 'grande') NOT NULL,
    nativa_sp       BOOLEAN      NOT NULL DEFAULT TRUE,
    imagem          VARCHAR(255) NULL
);

-- 2.3 Clientes (Solicitantes)
CREATE TABLE clientes (
    cpf       CHAR(14)     PRIMARY KEY,           -- Formato '000.000.000-00'
    nome      VARCHAR(120) NOT NULL,
    idade     INT          NOT NULL CHECK (idade >= 18),
    id_cidade INT          NOT NULL,
    FOREIGN KEY (id_cidade) REFERENCES regioes(id_cidade) ON DELETE RESTRICT
);

-- 2.4 Tabela Única de Pedidos de Arborização
CREATE TABLE pedidos (
    id_pedido        INT AUTO_INCREMENT PRIMARY KEY,
    cpf_cliente      CHAR(14)     NOT NULL,
    id_cidade        INT          NOT NULL,
    id_especie       INT          NULL,           -- Opcional: vistoria/poda sem espécie definida
    tipo_servico     ENUM('plantio', 'poda', 'remocao', 'vistoria') NOT NULL DEFAULT 'plantio',
    endereco_plantio VARCHAR(200) NOT NULL,
    status           ENUM('requisitado', 'em_andamento', 'finalizado', 'cancelado') NOT NULL DEFAULT 'requisitado',
    data_pedido      DATE         NOT NULL,
    hora_pedido      TIME         NOT NULL,
    data_inicio      DATETIME     NULL,
    data_finalizacao DATETIME     NULL,
    FOREIGN KEY (cpf_cliente) REFERENCES clientes(cpf)                   ON DELETE RESTRICT,
    FOREIGN KEY (id_cidade)   REFERENCES regioes(id_cidade)              ON DELETE RESTRICT,
    FOREIGN KEY (id_especie)  REFERENCES especies_arvores(id_especie)    ON DELETE RESTRICT
);

-- 2.5 Usuários que podem entrar no painel administrativo (login do site)
--     perfil define o que a pessoa pode fazer no site:
--       admin     = tudo (cadastros, fluxo dos pedidos, exclusões e usuários)
--       atendente = abre/edita pedidos e cadastra/edita clientes
--       consulta  = somente leitura (início, pedidos e relatórios)
CREATE TABLE usuarios (
    id      INT AUTO_INCREMENT PRIMARY KEY,
    usuario VARCHAR(50)  NOT NULL UNIQUE,
    senha   VARCHAR(255) NOT NULL,                -- hash bcrypt (password_hash), nunca a senha pura
    perfil  ENUM('admin', 'atendente', 'consulta') NOT NULL DEFAULT 'consulta'
);


-- =====================================================================
-- 3. ÍNDICES
-- =====================================================================

-- Buscas por data (como testado no EXPLAIN)
CREATE INDEX idx_pedidos_data ON pedidos(data_pedido);

-- Filtrar pedidos por status e data (muito comum em painéis)
CREATE INDEX idx_pedidos_status_data ON pedidos(status, data_pedido);

-- Chaves estrangeiras mais consultadas
CREATE INDEX idx_pedidos_cliente ON pedidos(cpf_cliente);
CREATE INDEX idx_pedidos_cidade  ON pedidos(id_cidade);
CREATE INDEX idx_clientes_cidade ON clientes(id_cidade);


-- =====================================================================
-- 4. VIEWS
-- =====================================================================

-- Clientes com suas cidades e contagens calculadas em tempo real
CREATE VIEW vw_clientes_regioes AS
SELECT
    c.cpf,
    c.nome,
    c.idade,
    r.nome_cidade,
    SUM(CASE WHEN p.status = 'requisitado'  THEN 1 ELSE 0 END) AS qtd_requisicoes_ativas,
    SUM(CASE WHEN p.status = 'em_andamento' THEN 1 ELSE 0 END) AS qtd_requisicoes_andamento,
    SUM(CASE WHEN p.status = 'finalizado'   THEN 1 ELSE 0 END) AS qtd_requisicoes_feitas
FROM clientes c
INNER JOIN regioes r ON c.id_cidade = r.id_cidade
LEFT JOIN pedidos p  ON p.cpf_cliente = c.cpf
GROUP BY c.cpf, c.nome, c.idade, r.nome_cidade;

-- Pedidos requisitados (abertos) com espécie e endereço
CREATE VIEW vw_pedidos_requisitados AS
SELECT
    p.id_pedido,
    p.data_pedido,
    p.hora_pedido,
    p.tipo_servico,
    p.endereco_plantio,
    e.nome_popular AS especie,
    c.cpf          AS cliente_cpf,
    c.nome         AS cliente_nome,
    r.nome_cidade
FROM pedidos p
INNER JOIN clientes c ON p.cpf_cliente = c.cpf
INNER JOIN regioes r  ON p.id_cidade = r.id_cidade
LEFT JOIN especies_arvores e ON p.id_especie = e.id_especie
WHERE p.status = 'requisitado';

-- Visão consolidada por cidade de SP
CREATE VIEW vw_resumo_regioes AS
SELECT
    r.id_cidade,
    r.nome_cidade,
    r.regiao_metropolitana,
    COUNT(p.id_pedido) AS total_pedidos,
    SUM(CASE WHEN p.status = 'finalizado' THEN 1 ELSE 0 END) AS total_finalizados
FROM regioes r
LEFT JOIN pedidos p ON r.id_cidade = p.id_cidade
GROUP BY r.id_cidade, r.nome_cidade, r.regiao_metropolitana;


-- =====================================================================
-- 5. PROCEDURES
-- =====================================================================
DELIMITER $$

-- 5.1 Abrir novo pedido de arborização
CREATE PROCEDURE novo_pedido_requisitado(
    IN p_cpf          CHAR(14),
    IN p_id_cidade    INT,
    IN p_id_especie   INT,
    IN p_tipo_servico VARCHAR(20),
    IN p_endereco     VARCHAR(200)
)
BEGIN
    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        RESIGNAL; -- Propaga o erro em vez de esconder
    END;

    START TRANSACTION;

    INSERT INTO pedidos (
        cpf_cliente, id_cidade, id_especie, tipo_servico,
        endereco_plantio, status, data_pedido, hora_pedido
    )
    VALUES (
        p_cpf, p_id_cidade, p_id_especie, p_tipo_servico,
        p_endereco, 'requisitado', CURDATE(), CURTIME()
    );

    COMMIT;
END$$

-- 5.2 Avançar pedido de 'requisitado' para 'em_andamento'
CREATE PROCEDURE atualizar_para_andamento(
    IN p_id_pedido INT
)
BEGIN
    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        RESIGNAL;
    END;

    START TRANSACTION;

    UPDATE pedidos
    SET status = 'em_andamento',
        data_inicio = NOW()
    WHERE id_pedido = p_id_pedido
      AND status = 'requisitado';

    IF ROW_COUNT() = 0 THEN
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Pedido não encontrado ou não está no status requisitado.';
    END IF;

    COMMIT;
END$$

-- 5.3 Avançar pedido de 'em_andamento' para 'finalizado'
CREATE PROCEDURE atualizar_para_finalizado(
    IN p_id_pedido INT
)
BEGIN
    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        RESIGNAL;
    END;

    START TRANSACTION;

    UPDATE pedidos
    SET status = 'finalizado',
        data_finalizacao = NOW()
    WHERE id_pedido = p_id_pedido
      AND status = 'em_andamento';

    IF ROW_COUNT() = 0 THEN
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Pedido não encontrado ou não está em andamento.';
    END IF;

    COMMIT;
END$$

-- 5.4 Cancelar pedido (apenas se ainda não foi finalizado)
CREATE PROCEDURE cancelar_pedido(
    IN p_id_pedido INT
)
BEGIN
    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        RESIGNAL;
    END;

    START TRANSACTION;

    UPDATE pedidos
    SET status = 'cancelado'
    WHERE id_pedido = p_id_pedido
      AND status IN ('requisitado', 'em_andamento');

    IF ROW_COUNT() = 0 THEN
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Pedido não encontrado ou já finalizado/cancelado.';
    END IF;

    COMMIT;
END$$

DELIMITER ;


-- =====================================================================
-- 6. DADOS INICIAIS
-- =====================================================================

-- Cidades de SP
INSERT INTO regioes (nome_cidade, regiao_metropolitana) VALUES
('São Paulo',      'RMSP'),
('Santo André',    'RMSP - ABC'),
('Campinas',       'RMC'),
('Ribeirão Preto', 'RMRP'),
('Santos',         'Baixada Santista');

-- Espécies comuns na arborização de SP
INSERT INTO especies_arvores (nome_popular, nome_cientifico, porte, nativa_sp) VALUES
('Ipê-Amarelo',     'Handroanthus chrysotrichus', 'medio',   TRUE),
('Manacá-da-Serra', 'Pleroma mutabile',           'pequeno', TRUE),
('Quaresmeira',     'Pleroma granulosum',         'medio',   TRUE),
('Sibipiruna',      'Cenostigma pluviosum',       'grande',  TRUE),
('Resedá',          'Lagerstroemia indica',       'pequeno', FALSE);


-- =====================================================================
-- 7. USUÁRIOS DO SITE (um de cada perfil) — senha de todos: 123
-- =====================================================================
-- As senhas ficam salvas como hash bcrypt (password_hash), nunca em texto.
-- Cada hash tem um "sal" diferente, por isso os três valores são diferentes
-- mesmo sendo a mesma senha.
-- Para criar outro hash: php geraSenha.php MinhaSenha
-- Troque as senhas de teste antes de publicar o site.
INSERT INTO usuarios (usuario, senha, perfil) VALUES
('admin',     '$2y$12$x7pccsWB9beRgddn8CPVJOu8aewfQ06SNXUJTTtpBpZDIhFcRRS0m',     'admin'),
('atendente', '$2y$12$NEI4W8S6mgWQmweuSeV4MOETw.F19OuD2iwpaMwmUPsZCT9WgwZ5S', 'atendente'),
('consulta',  '$2y$12$m5F1GqOB15BrR7xBHfT7qOqEGnz087bI4oSQpGbfD.vIWu7T5tBc.',  'consulta');


-- =====================================================================
-- 8. USUÁRIOS DO MYSQL (princípio do menor privilégio)
-- =====================================================================
CREATE USER IF NOT EXISTS 'u_consulta'@'localhost'  IDENTIFIED BY 'Consulta@2026';
CREATE USER IF NOT EXISTS 'u_atendente'@'localhost' IDENTIFIED BY 'Atend@2026';

-- u_consulta: apenas leitura nas views
GRANT SELECT ON arborizacao_sp.vw_clientes_regioes     TO 'u_consulta'@'localhost';
GRANT SELECT ON arborizacao_sp.vw_pedidos_requisitados TO 'u_consulta'@'localhost';
GRANT SELECT ON arborizacao_sp.vw_resumo_regioes       TO 'u_consulta'@'localhost';

-- u_atendente: leitura em duas views + abertura de pedidos via procedure
GRANT SELECT  ON arborizacao_sp.vw_clientes_regioes               TO 'u_atendente'@'localhost';
GRANT SELECT  ON arborizacao_sp.vw_pedidos_requisitados           TO 'u_atendente'@'localhost';
GRANT EXECUTE ON PROCEDURE arborizacao_sp.novo_pedido_requisitado TO 'u_atendente'@'localhost';

FLUSH PRIVILEGES;
