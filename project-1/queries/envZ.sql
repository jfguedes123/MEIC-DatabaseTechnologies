-- Create Environment Z 
-- With standard integrity constraints and any additional indexes you consider appropriate

DROP VIEW IF EXISTS vencedores;
DROP MATERIALIZED VIEW IF EXISTS mv_vencedores;
DROP TABLE IF EXISTS zdistritos;
DROP TABLE IF EXISTS zconcelhos;
DROP TABLE IF EXISTS zfreguesias;
DROP TABLE IF EXISTS zpartidos;
DROP TABLE IF EXISTS zparticipacoes;
DROP TABLE IF EXISTS zlistas;
DROP TABLE IF EXISTS zvotacoes; 

-- Tables Creation
CREATE TABLE zdistritos AS SELECT * FROM GTD7.distritos;
CREATE TABLE zconcelhos AS SELECT * FROM GTD7.concelhos;
CREATE TABLE zfreguesias AS SELECT * FROM GTD7.freguesias;
CREATE TABLE zpartidos AS SELECT * FROM GTD7.partidos;
CREATE TABLE zparticipacoes AS SELECT * FROM GTD7.participacoes;
CREATE TABLE zlistas AS SELECT * FROM GTD7.listas;
CREATE TABLE zvotacoes AS SELECT * FROM GTD7.votacoes;

-- Primary Keys
ALTER TABLE zdistritos ADD CONSTRAINT pk_zdistritos PRIMARY KEY (codigo);
ALTER TABLE zconcelhos ADD CONSTRAINT pk_zconcelhos PRIMARY KEY (codigo);
ALTER TABLE zfreguesias ADD CONSTRAINT pk_zfreguesias PRIMARY KEY (codigo);
ALTER TABLE zpartidos ADD CONSTRAINT pk_zpartidos PRIMARY KEY (sigla);
ALTER TABLE zparticipacoes ADD CONSTRAINT pk_zpart_distrito PRIMARY KEY (distrito);
ALTER TABLE zlistas ADD CONSTRAINT pk_zlistas PRIMARY KEY (distrito, partido);
ALTER TABLE zvotacoes ADD CONSTRAINT pk_zvotacoes PRIMARY KEY (freguesia, partido);

-- Foreign Keys
ALTER TABLE zconcelhos ADD CONSTRAINT fk_zconcelhos_distrito FOREIGN KEY (distrito) REFERENCES zdistritos(codigo);
ALTER TABLE zfreguesias ADD CONSTRAINT fk_zfreguesias_concelho FOREIGN KEY (concelho) REFERENCES zconcelhos(codigo);
ALTER TABLE zparticipacoes ADD CONSTRAINT fk_zparticipacoes_distrito FOREIGN KEY (distrito) REFERENCES zdistritos(codigo);
ALTER TABLE zlistas ADD CONSTRAINT fk_zlistas_distrito FOREIGN KEY (distrito) REFERENCES zdistritos(codigo);
ALTER TABLE zlistas ADD CONSTRAINT fk_zlistas_partido FOREIGN KEY (partido) REFERENCES zpartidos(sigla);
ALTER TABLE zvotacoes ADD CONSTRAINT fk_zvotacoes_freguesia FOREIGN KEY (freguesia) REFERENCES zfreguesias(codigo);
ALTER TABLE zvotacoes ADD CONSTRAINT fk_zvotacoes_partido FOREIGN KEY (partido) REFERENCES zpartidos(sigla);

-- Indexes
CREATE INDEX idx_zconcelhos_distrito ON zconcelhos(distrito);
CREATE INDEX idx_zfreguesias_concelho ON zfreguesias(concelho);
CREATE INDEX idx_zvotacoes_freguesia ON zvotacoes(freguesia);
CREATE INDEX idx_zlistas_distrito ON zlistas(distrito);
CREATE BITMAP INDEX idx_zvotacoes_partido_bm ON zvotacoes(partido);
CREATE BITMAP INDEX idx_zlistas_partido_bm ON zlistas(partido);
-- Removed: CREATE BITMAP INDEX idx_zparticipacoes_distrito_bm ON zparticipacoes(distrito);
-- (Oracle automatically indexes the Primary Key)

-- 1
-- a)
SELECT codigo, nome
FROM zfreguesias
WHERE concelho = 1103
OR concelho = (  
        SELECT codigo
        FROM zconcelhos
        WHERE nome = 'Azambuja'
    );

-- b)
SELECT p.sigla, p.designacao, l.mandatos
FROM zpartidos p
JOIN zlistas l ON p.sigla = l.partido
JOIN zdistritos d ON d.codigo = l.distrito 
WHERE d.nome = 'Lisboa';

-- c)
SELECT f.codigo, f.nome AS nome_freguesia, v.votos 
FROM zvotacoes v
JOIN zfreguesias f ON v.freguesia = f.codigo
JOIN zconcelhos c ON f.concelho = c.codigo
JOIN zdistritos d ON c.distrito = d.codigo
WHERE v.partido = 'BE' AND d.nome = 'Lisboa';

-- 2
-- a)
SELECT SUM(votos) AS total_votos
FROM zvotacoes 
WHERE partido = 'PS';

-- b)
SELECT d.nome AS nome_distrito, v.partido, SUM(v.votos) AS total_votos
FROM zvotacoes v 
JOIN zfreguesias f ON v.freguesia = f.codigo 
JOIN zconcelhos c ON f.concelho = c.codigo 
JOIN zdistritos d ON d.codigo = c.distrito
GROUP BY d.nome, v.partido
ORDER BY d.nome, total_votos DESC;

-- c)
SELECT v.partido, f.nome AS nome_freguesia, v.votos
FROM zvotacoes v
JOIN zfreguesias f ON v.freguesia = f.codigo
WHERE v.votos = (SELECT MAX(votos) FROM zvotacoes);

-- d)
SELECT distrito, partido, total_votos
FROM (
    SELECT d.nome AS distrito,
           v.partido,
           SUM(v.votos) AS total_votos,
           RANK() OVER (PARTITION BY d.nome ORDER BY SUM(v.votos) DESC) AS rank
    FROM zvotacoes v
    JOIN zfreguesias f ON v.freguesia = f.codigo
    JOIN zconcelhos c ON f.concelho = c.codigo
    JOIN zdistritos d ON c.distrito = d.codigo
    GROUP BY d.nome, v.partido
) r
WHERE rank = 1
ORDER BY distrito;

-- 3 
-- Similar result with NOT IN and NOT EXISTS
SELECT sigla, designacao
FROM zpartidos
WHERE sigla NOT in (
    SELECT l.partido
    FROM zlistas l
    JOIN zdistritos d ON d.codigo = l.distrito 
    WHERE (d.nome = 'Lisboa'));

SELECT p.sigla, p.designacao
FROM zpartidos p 
WHERE NOT EXISTS (
    SELECT l.partido
    FROM zlistas l 
    JOIN zdistritos d ON d.codigo = l.distrito
    WHERE (d.nome = 'Lisboa') AND l.partido = p.sigla);

-- 4
-- i) DOUBLE NEGATION
-- a)
SELECT c.codigo AS CONCELHO, l.partido
FROM zconcelhos c 
JOIN zlistas l ON l.distrito = c.distrito
JOIN zdistritos d ON d.codigo = c.distrito 
WHERE d.nome = 'Porto'
  AND NOT EXISTS (
    SELECT 1
    FROM zfreguesias f 
    WHERE f.concelho = c.codigo
      AND NOT EXISTS (
        SELECT 1
        FROM zvotacoes v 
        WHERE v.freguesia = f.codigo AND v.partido = l.partido AND v.votos = (
              SELECT MAX(v2.votos)
              FROM zvotacoes v2
              WHERE v2.freguesia = f.codigo
          )
      )
);

-- b) With View
-- View (resolve quem ganhou em cada freguesia) e Query Principal (quem ganhou em todas as freguesias de um concelho)
CREATE VIEW vencedores AS
SELECT v.freguesia, v.partido
FROM zvotacoes v
WHERE v.votos = (  
    SELECT MAX(v2.votos)
    FROM zvotacoes v2
    WHERE v2.freguesia = v.freguesia);

SELECT c.codigo AS CONCELHO, l.partido
FROM zconcelhos c 
JOIN zlistas l ON l.distrito = c.distrito
JOIN zdistritos d ON d.codigo = c.distrito 
WHERE d.nome = 'Porto'
  AND NOT EXISTS (
    SELECT 1
    FROM zfreguesias f 
    WHERE f.concelho = c.codigo
      AND NOT EXISTS (
        SELECT 1
        FROM vencedores v
        WHERE v.freguesia = f.codigo 
          AND v.partido = l.partido
      )
);

-- c)
CREATE MATERIALIZED VIEW mv_vencedores AS
SELECT v.freguesia, v.partido
FROM zvotacoes v
WHERE v.votos = (
    SELECT MAX(v2.votos)
    FROM zvotacoes v2
    WHERE v2.freguesia = v.freguesia
);

-- Indixes
CREATE INDEX idx_mv_vencedores_freguesia ON mv_vencedores(freguesia);
CREATE BITMAP INDEX idx_mv_vencedores_partido ON mv_vencedores(partido);

SELECT c.codigo AS CONCELHO, l.partido
FROM zconcelhos c
JOIN zlistas l ON l.distrito = c.distrito
JOIN zdistritos d ON d.codigo = c.distrito
WHERE d.nome = 'Porto'
  AND NOT EXISTS (
      SELECT 1
      FROM zfreguesias f
      WHERE f.concelho = c.codigo
        AND NOT EXISTS (
            SELECT 1
            FROM mv_vencedores v
            WHERE v.freguesia = f.codigo
              AND v.partido = l.partido
        )
  );

-- ii) COUNTING STRATEGIES 
--a) 
SELECT c.codigo AS CONCELHO , v.partido
FROM zconcelhos c 
JOIN zdistritos d ON c.distrito = d.codigo 
JOIN zfreguesias f ON f.concelho = c.codigo 
JOIN zvotacoes v ON v.freguesia = f.codigo 
WHERE d.nome = 'Porto' AND v.votos = (
  SELECT MAX(v2.votos)
  FROM zvotacoes v2 
  WHERE v2.freguesia = f.codigo
)
GROUP BY c.codigo, v.partido
HAVING COUNT(*) = (
  SELECT COUNT(*)
  FROM zfreguesias f2
  WHERE f2.concelho = c.codigo
);

-- b)
/* CREATE VIEW vencedores AS
SELECT v.freguesia, v.partido
FROM zvotacoes v
WHERE v.votos = (  
    SELECT MAX(v2.votos)
    FROM zvotacoes v2
    WHERE v2.freguesia = v.freguesia); */

SELECT c.codigo AS CONCELHO , v2.partido
FROM zconcelhos c 
JOIN zdistritos d ON c.distrito = d.codigo 
JOIN zfreguesias f ON f.concelho = c.codigo 
JOIN vencedores v2 ON v2.freguesia = f.codigo 
WHERE d.nome = 'Porto'
GROUP BY c.codigo, v2.partido
HAVING COUNT(*) = (
  SELECT COUNT(*)
  FROM zfreguesias f2
  WHERE f2.concelho = c.codigo
);

-- c)
/* CREATE MATERIALIZED VIEW mv_vencedores AS
SELECT v.freguesia, v.partido
FROM zvotacoes v
WHERE v.votos = (
    SELECT MAX(v2.votos)
    FROM zvotacoes v2
    WHERE v2.freguesia = v.freguesia
);

-- Indixes
CREATE INDEX idx_mv_vencedores_freguesia ON mv_vencedores(freguesia);
CREATE BITMAP INDEX idx_mv_vencedores_partido ON mv_vencedores(partido); */

SELECT c.codigo AS CONCELHO , v2.partido
FROM zconcelhos c 
JOIN zdistritos d ON c.distrito = d.codigo 
JOIN zfreguesias f ON f.concelho = c.codigo 
JOIN mv_vencedores v2 ON v2.freguesia = f.codigo 
WHERE d.nome = 'Porto'
GROUP BY c.codigo, v2.partido
HAVING COUNT(*) = (
  SELECT COUNT(*)
  FROM zfreguesias f2
  WHERE f2.concelho = c.codigo
);

-- 5
-- Clear the conflicting indexes created at the top of the Environment Z script
DROP INDEX idx_zconcelhos_distrito;
DROP INDEX idx_zvotacoes_partido_bm;

-- a) B-Tree Indexes Test
CREATE INDEX idx_concelhos_distrito_5 ON zconcelhos(distrito);
CREATE INDEX idx_votacoes_partido_5 ON zvotacoes(partido);

SELECT d.codigo AS DISTRITO, v.partido AS PARTIDO, SUM(v.votos) AS VOTOS_TOTAIS
FROM zvotacoes v
JOIN zfreguesias f ON v.freguesia = f.codigo
JOIN zconcelhos c ON c.codigo = f.concelho 
JOIN zdistritos d ON d.codigo = c.distrito
WHERE v.partido IN ('PSD', 'PS') AND d.codigo IN (11, 15, 17)
GROUP BY d.codigo, v.partido;

-- Clean up B-Tree indexes
DROP INDEX idx_concelhos_distrito_5;
DROP INDEX idx_votacoes_partido_5;

-- b) Bitmap Indexes Test
CREATE BITMAP INDEX idx_concelhos_distrito_bm_5 ON zconcelhos(distrito);
CREATE BITMAP INDEX idx_votacoes_partido_bm_5 ON zvotacoes(partido);

SELECT d.codigo AS DISTRITO, v.partido AS PARTIDO, SUM(v.votos) AS VOTOS_TOTAIS
FROM zvotacoes v
JOIN zfreguesias f ON v.freguesia = f.codigo
JOIN zconcelhos c ON c.codigo = f.concelho 
JOIN zdistritos d ON d.codigo = c.distrito
WHERE v.partido IN ('PSD', 'PS') AND d.codigo IN (11, 15, 17)
GROUP BY d.codigo, v.partido;

-- Clean up Bitmap indexes
DROP INDEX idx_concelhos_distrito_bm_5;
DROP INDEX idx_votacoes_partido_bm_5;

-- Drop Views and Tables (Oracle compliant syntax)
DROP VIEW vencedores;

DROP TABLE mv_vencedores CASCADE CONSTRAINTS; 

-- Drop Tables
DROP TABLE zvotacoes CASCADE CONSTRAINTS;
DROP TABLE zlistas CASCADE CONSTRAINTS;
DROP TABLE zparticipacoes CASCADE CONSTRAINTS;
DROP TABLE zpartidos CASCADE CONSTRAINTS;
DROP TABLE zfreguesias CASCADE CONSTRAINTS;
DROP TABLE zconcelhos CASCADE CONSTRAINTS;
DROP TABLE zdistritos CASCADE CONSTRAINTS;