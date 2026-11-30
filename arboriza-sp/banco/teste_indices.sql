-- =====================================================================
-- ARBORIZA SP — TESTE DE DESEMPENHO: COM x SEM ÍNDICES
-- =====================================================================
-- O que este script faz:
--   1. Cria duas tabelas de teste com a MESMA estrutura da tabela "pedidos":
--        pedidos_sem_idx - só a chave primária (nenhum outro índice)
--        pedidos_com_idx - chave primária + os índices do seu banco
--   2. Gera 100.000 pedidos com UM único INSERT ... SELECT e copia os
--      mesmos dados para a segunda tabela (comparação justa).
--   3. Roda EXPLAIN e mede o tempo de 6 consultas nas duas tabelas.
--
-- Por que tabelas separadas e não a "pedidos" de verdade?
--   a) Não mexe nos seus dados nem nos índices do banco.
--   b) Na "pedidos" real é impossível ficar sem índice nas colunas de chave
--      estrangeira: o MySQL cria um índice automático para cada FOREIGN KEY.
--      As tabelas de teste não têm FK, então a comparação é de verdade.
--
-- Como rodar (XAMPP na porta 3307, sem senha). O -t deixa a saída em tabela:
--   C:\xampp\mysql\bin\mysql.exe -u root -h 127.0.0.1 -P 3307 --default-character-set=utf8mb4 -t < teste_indices.sql > resultado.txt
-- e abra o resultado.txt. Pode demorar de 10 a 60 segundos.
--
-- Requisitos: banco arborizacao_sp já criado (arborizacao_sp_completo.sql).
-- No fim há comandos para APAGAR as tabelas de teste.
-- =====================================================================

USE arborizacao_sp;

DROP TABLE IF EXISTS pedidos_sem_idx;
DROP TABLE IF EXISTS pedidos_com_idx;
DROP TABLE IF EXISTS seq_digitos;

-- ---------------------------------------------------------------------
-- 1. TABELA SEM ÍNDICES (somente a chave primária)
-- ---------------------------------------------------------------------
CREATE TABLE pedidos_sem_idx (
    id_pedido        INT AUTO_INCREMENT PRIMARY KEY,
    cpf_cliente      CHAR(14)     NOT NULL,
    id_cidade        INT          NOT NULL,
    id_especie       INT          NULL,
    tipo_servico     ENUM('plantio', 'poda', 'remocao', 'vistoria') NOT NULL DEFAULT 'plantio',
    endereco_plantio VARCHAR(200) NOT NULL,
    status           ENUM('requisitado', 'em_andamento', 'finalizado', 'cancelado') NOT NULL DEFAULT 'requisitado',
    data_pedido      DATE         NOT NULL,
    hora_pedido      TIME         NOT NULL,
    data_inicio      DATETIME     NULL,
    data_finalizacao DATETIME     NULL
);

-- Tabela auxiliar com os dígitos 0 a 9. Juntando-a 5 vezes (CROSS JOIN)
-- obtemos os números de 1 a 100.000 sem precisar digitar linha por linha.
CREATE TABLE seq_digitos (d INT PRIMARY KEY);
INSERT INTO seq_digitos (d) VALUES (0),(1),(2),(3),(4),(5),(6),(7),(8),(9);

-- ---------------------------------------------------------------------
-- 2. O INSERT ENORME: 100.000 pedidos de uma vez
-- ---------------------------------------------------------------------
-- Dados parecidos com os de um sistema real:
--   status: 85% finalizado, 8% cancelado, 4% em andamento, 3% requisitado
--           (poucos abertos no meio de muitos concluídos: é exatamente o
--           caso em que o índice em "status" compensa)
--   serviço: 40% plantio, 30% poda, 20% vistoria, 10% remoção
--   espécie: só nos plantios (os outros serviços ficam com NULL)
--   data: espalhada pelos últimos 2 anos (até 28/11/2026)
--   cliente: 2.000 CPFs de teste (900.000.001-01 ...), ~50 pedidos cada
--   cidade: ids 1 a 5 (as cidades do script do banco)
-- Para mudar o tamanho: tire ou acrescente um "CROSS JOIN seq_digitos x"
-- na parte (g) — cada junção multiplica por 10 (4 junções = 10.000 linhas).
-- ---------------------------------------------------------------------
SET @t0 = NOW(6);

INSERT INTO pedidos_sem_idx
    (cpf_cliente, id_cidade, id_especie, tipo_servico, endereco_plantio,
     status, data_pedido, hora_pedido, data_inicio, data_finalizacao)
SELECT
    CONCAT(SUBSTR(t.l, 1, 3), '.', SUBSTR(t.l, 4, 3), '.', SUBSTR(t.l, 7, 3), '-', LPAD(t.cli MOD 100, 2, '0')),
    (t.n MOD 5) + 1,
    IF(t.tipo = 'plantio', (t.n MOD 5) + 1, NULL),
    t.tipo,
    CONCAT('Rua Teste ', t.n, ', ', 100 + (t.n MOD 900), ' - Bairro ', t.n MOD 50),
    t.st,
    t.dia,
    t.hora,
    IF(t.st IN ('em_andamento', 'finalizado'), TIMESTAMP(t.dia, t.hora) + INTERVAL 2 HOUR, NULL),
    IF(t.st = 'finalizado',                    TIMESTAMP(t.dia, t.hora) + INTERVAL 26 HOUR, NULL)
FROM (
    SELECT
        g.n,
        (g.n MOD 2000) + 1                                   AS cli,
        LPAD(900000000 + (g.n MOD 2000) + 1, 9, '0')         AS l,
        CASE
            WHEN (g.n * 7919) MOD 100 < 85 THEN 'finalizado'
            WHEN (g.n * 7919) MOD 100 < 93 THEN 'cancelado'
            WHEN (g.n * 7919) MOD 100 < 97 THEN 'em_andamento'
            ELSE 'requisitado'
        END                                                  AS st,
        CASE
            WHEN (g.n * 13) MOD 10 < 4 THEN 'plantio'
            WHEN (g.n * 13) MOD 10 < 7 THEN 'poda'
            WHEN (g.n * 13) MOD 10 < 9 THEN 'vistoria'
            ELSE 'remocao'
        END                                                  AS tipo,
        DATE_SUB('2026-11-28', INTERVAL ((g.n * 31) MOD 730) DAY) AS dia,
        SEC_TO_TIME((g.n * 37) MOD 86400)                    AS hora
    FROM (
        SELECT a.d + b.d * 10 + c.d * 100 + e.d * 1000 + f.d * 10000 + 1 AS n
        FROM seq_digitos a
        CROSS JOIN seq_digitos b
        CROSS JOIN seq_digitos c
        CROSS JOIN seq_digitos e
        CROSS JOIN seq_digitos f
    ) g
) t;

SELECT ROUND(TIMESTAMPDIFF(MICROSECOND, @t0, NOW(6)) / 1000) AS ms_para_gerar_100mil_linhas;

DROP TABLE seq_digitos;

-- ---------------------------------------------------------------------
-- 3. TABELA COM ÍNDICES (mesmos dados, copiados da tabela acima)
-- ---------------------------------------------------------------------
CREATE TABLE pedidos_com_idx LIKE pedidos_sem_idx;
INSERT INTO pedidos_com_idx SELECT * FROM pedidos_sem_idx;

SET @t0 = NOW(6);

-- Os mesmos índices do seu banco (os da FK id_especie o MySQL cria sozinho)
ALTER TABLE pedidos_com_idx
    ADD INDEX idx_pedidos_data        (data_pedido),
    ADD INDEX idx_pedidos_status_data (status, data_pedido),
    ADD INDEX idx_pedidos_cliente     (cpf_cliente),
    ADD INDEX idx_pedidos_cidade      (id_cidade),
    ADD INDEX idx_pedidos_especie     (id_especie);

SELECT ROUND(TIMESTAMPDIFF(MICROSECOND, @t0, NOW(6)) / 1000) AS ms_para_criar_os_indices;

-- Atualiza as estatísticas que o otimizador usa para escolher o plano
ANALYZE TABLE pedidos_sem_idx, pedidos_com_idx;

-- ---------------------------------------------------------------------
-- 4. CONFERÊNCIA: as duas tabelas devem ter os mesmos dados
-- ---------------------------------------------------------------------
SELECT 'sem_idx' AS tabela, COUNT(*) AS linhas, SUM(status = 'requisitado') AS requisitado,
       SUM(status = 'em_andamento') AS em_andamento, SUM(status = 'finalizado') AS finalizado,
       SUM(status = 'cancelado') AS cancelado
FROM pedidos_sem_idx
UNION ALL
SELECT 'com_idx', COUNT(*), SUM(status = 'requisitado'), SUM(status = 'em_andamento'),
       SUM(status = 'finalizado'), SUM(status = 'cancelado')
FROM pedidos_com_idx;

-- Custo dos índices: espaço em disco (dados x índices)
SELECT table_name AS tabela,
       ROUND(data_length  / 1024 / 1024, 1) AS dados_mb,
       ROUND(index_length / 1024 / 1024, 1) AS indices_mb
FROM information_schema.tables
WHERE table_schema = 'arborizacao_sp'
  AND table_name IN ('pedidos_sem_idx', 'pedidos_com_idx');

SHOW INDEX FROM pedidos_com_idx;

-- =====================================================================
-- 5. EXPLAIN — O PLANO DE CADA CONSULTA, SEM x COM ÍNDICE
-- =====================================================================
-- Como ler (colunas principais):
--   type  = ALL     - varre a tabela inteira (o pior caso)
--           ref / range - usa um índice (bom)
--   key   = qual índice foi escolhido (NULL = nenhum)
--   rows  = quantas linhas o banco ESTIMA ler (é uma estimativa)
--   Extra = "Using filesort" - ordenou na memória/disco por falta de índice
-- =====================================================================

-- ---------------------------------------------------------------------
-- Q1: Pedidos abertos (status = requisitado)
-- ---------------------------------------------------------------------
SELECT 'Q1 - EXPLAIN SEM índice' AS consulta;
EXPLAIN SELECT * FROM pedidos_sem_idx WHERE status = 'requisitado';
SELECT 'Q1 - EXPLAIN COM índice' AS consulta;
EXPLAIN SELECT * FROM pedidos_com_idx WHERE status = 'requisitado';

-- ---------------------------------------------------------------------
-- Q2: Fila de abertos ordenada por data
-- ---------------------------------------------------------------------
SELECT 'Q2 - EXPLAIN SEM índice' AS consulta;
EXPLAIN SELECT * FROM pedidos_sem_idx WHERE status = 'requisitado' ORDER BY data_pedido;
SELECT 'Q2 - EXPLAIN COM índice' AS consulta;
EXPLAIN SELECT * FROM pedidos_com_idx WHERE status = 'requisitado' ORDER BY data_pedido;

-- ---------------------------------------------------------------------
-- Q3: Pedidos de uma semana (intervalo de datas)
-- ---------------------------------------------------------------------
SELECT 'Q3 - EXPLAIN SEM índice' AS consulta;
EXPLAIN SELECT * FROM pedidos_sem_idx WHERE data_pedido BETWEEN '2026-11-01' AND '2026-11-07';
SELECT 'Q3 - EXPLAIN COM índice' AS consulta;
EXPLAIN SELECT * FROM pedidos_com_idx WHERE data_pedido BETWEEN '2026-11-01' AND '2026-11-07';

-- ---------------------------------------------------------------------
-- Q4: Pedidos de um cliente (por CPF)
-- ---------------------------------------------------------------------
SELECT 'Q4 - EXPLAIN SEM índice' AS consulta;
EXPLAIN SELECT * FROM pedidos_sem_idx WHERE cpf_cliente = '900.000.101-01';
SELECT 'Q4 - EXPLAIN COM índice' AS consulta;
EXPLAIN SELECT * FROM pedidos_com_idx WHERE cpf_cliente = '900.000.101-01';

-- ---------------------------------------------------------------------
-- Q5: Em andamento em uma cidade (dois filtros)
-- ---------------------------------------------------------------------
SELECT 'Q5 - EXPLAIN SEM índice' AS consulta;
EXPLAIN SELECT * FROM pedidos_sem_idx WHERE id_cidade = 3 AND status = 'em_andamento';
SELECT 'Q5 - EXPLAIN COM índice' AS consulta;
EXPLAIN SELECT * FROM pedidos_com_idx WHERE id_cidade = 3 AND status = 'em_andamento';

-- ---------------------------------------------------------------------
-- Q6: CONTRAEXEMPLO: função na coluna impede o uso do índice
-- ---------------------------------------------------------------------
SELECT 'Q6 - EXPLAIN SEM índice' AS consulta;
EXPLAIN SELECT * FROM pedidos_sem_idx WHERE YEAR(data_pedido) = 2026 AND MONTH(data_pedido) = 11;
SELECT 'Q6 - EXPLAIN COM índice' AS consulta;
EXPLAIN SELECT * FROM pedidos_com_idx WHERE YEAR(data_pedido) = 2026 AND MONTH(data_pedido) = 11;

-- =====================================================================
-- 6. TEMPO REAL DE CADA CONSULTA (em milissegundos)
-- =====================================================================
-- Cada consulta é executada de verdade e cronometrada. O resultado vai
-- para uma variável (INTO @x), então nada é impresso além do tempo.
-- DICA: rode o script DUAS vezes e use os números da segunda: na primeira
-- os dados ainda estão frios no disco e a comparação fica distorcida.
-- =====================================================================

-- Q1: Pedidos abertos (status = requisitado)
SET @t0 = NOW(6);
SELECT COUNT(*) INTO @x FROM pedidos_sem_idx WHERE status = 'requisitado';
SELECT 'Q1' AS consulta, 'sem índice' AS versao, @x AS linhas_encontradas, ROUND(TIMESTAMPDIFF(MICROSECOND, @t0, NOW(6)) / 1000, 1) AS ms;
SET @t0 = NOW(6);
SELECT COUNT(*) INTO @x FROM pedidos_com_idx WHERE status = 'requisitado';
SELECT 'Q1' AS consulta, 'com índice' AS versao, @x AS linhas_encontradas, ROUND(TIMESTAMPDIFF(MICROSECOND, @t0, NOW(6)) / 1000, 1) AS ms;

-- Q2: Fila de abertos ordenada por data
SET @t0 = NOW(6);
SELECT COUNT(*) INTO @x FROM (SELECT id_pedido FROM pedidos_sem_idx WHERE status = 'requisitado' ORDER BY data_pedido LIMIT 1000000) q;
SELECT 'Q2' AS consulta, 'sem índice' AS versao, @x AS linhas_encontradas, ROUND(TIMESTAMPDIFF(MICROSECOND, @t0, NOW(6)) / 1000, 1) AS ms;
SET @t0 = NOW(6);
SELECT COUNT(*) INTO @x FROM (SELECT id_pedido FROM pedidos_com_idx WHERE status = 'requisitado' ORDER BY data_pedido LIMIT 1000000) q;
SELECT 'Q2' AS consulta, 'com índice' AS versao, @x AS linhas_encontradas, ROUND(TIMESTAMPDIFF(MICROSECOND, @t0, NOW(6)) / 1000, 1) AS ms;

-- Q3: Pedidos de uma semana (intervalo de datas)
SET @t0 = NOW(6);
SELECT COUNT(*) INTO @x FROM pedidos_sem_idx WHERE data_pedido BETWEEN '2026-11-01' AND '2026-11-07';
SELECT 'Q3' AS consulta, 'sem índice' AS versao, @x AS linhas_encontradas, ROUND(TIMESTAMPDIFF(MICROSECOND, @t0, NOW(6)) / 1000, 1) AS ms;
SET @t0 = NOW(6);
SELECT COUNT(*) INTO @x FROM pedidos_com_idx WHERE data_pedido BETWEEN '2026-11-01' AND '2026-11-07';
SELECT 'Q3' AS consulta, 'com índice' AS versao, @x AS linhas_encontradas, ROUND(TIMESTAMPDIFF(MICROSECOND, @t0, NOW(6)) / 1000, 1) AS ms;

-- Q4: Pedidos de um cliente (por CPF)
SET @t0 = NOW(6);
SELECT COUNT(*) INTO @x FROM pedidos_sem_idx WHERE cpf_cliente = '900.000.101-01';
SELECT 'Q4' AS consulta, 'sem índice' AS versao, @x AS linhas_encontradas, ROUND(TIMESTAMPDIFF(MICROSECOND, @t0, NOW(6)) / 1000, 1) AS ms;
SET @t0 = NOW(6);
SELECT COUNT(*) INTO @x FROM pedidos_com_idx WHERE cpf_cliente = '900.000.101-01';
SELECT 'Q4' AS consulta, 'com índice' AS versao, @x AS linhas_encontradas, ROUND(TIMESTAMPDIFF(MICROSECOND, @t0, NOW(6)) / 1000, 1) AS ms;

-- Q5: Em andamento em uma cidade (dois filtros)
SET @t0 = NOW(6);
SELECT COUNT(*) INTO @x FROM pedidos_sem_idx WHERE id_cidade = 3 AND status = 'em_andamento';
SELECT 'Q5' AS consulta, 'sem índice' AS versao, @x AS linhas_encontradas, ROUND(TIMESTAMPDIFF(MICROSECOND, @t0, NOW(6)) / 1000, 1) AS ms;
SET @t0 = NOW(6);
SELECT COUNT(*) INTO @x FROM pedidos_com_idx WHERE id_cidade = 3 AND status = 'em_andamento';
SELECT 'Q5' AS consulta, 'com índice' AS versao, @x AS linhas_encontradas, ROUND(TIMESTAMPDIFF(MICROSECOND, @t0, NOW(6)) / 1000, 1) AS ms;

-- Q6: CONTRAEXEMPLO: função na coluna impede o uso do índice
SET @t0 = NOW(6);
SELECT COUNT(*) INTO @x FROM pedidos_sem_idx WHERE YEAR(data_pedido) = 2026 AND MONTH(data_pedido) = 11;
SELECT 'Q6' AS consulta, 'sem índice' AS versao, @x AS linhas_encontradas, ROUND(TIMESTAMPDIFF(MICROSECOND, @t0, NOW(6)) / 1000, 1) AS ms;
SET @t0 = NOW(6);
SELECT COUNT(*) INTO @x FROM pedidos_com_idx WHERE YEAR(data_pedido) = 2026 AND MONTH(data_pedido) = 11;
SELECT 'Q6' AS consulta, 'com índice' AS versao, @x AS linhas_encontradas, ROUND(TIMESTAMPDIFF(MICROSECOND, @t0, NOW(6)) / 1000, 1) AS ms;

-- =====================================================================
-- 7. LIMPEZA — apaga as tabelas de teste (rode quando terminar)
-- =====================================================================
-- Tire o "-- " do começo das duas linhas abaixo para apagar:
-- DROP TABLE pedidos_sem_idx;
-- DROP TABLE pedidos_com_idx;
