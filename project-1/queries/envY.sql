-- Create Environment Y -- With standard integrity constraints (primary keys and foreign keys)

-- Tables Creation
CREATE TABLE ydistritos AS SELECT * FROM xdistritos;
CREATE TABLE yconcelhos AS SELECT * FROM xconcelhos;
CREATE TABLE yfreguesias AS SELECT * FROM xfreguesias;
CREATE TABLE ypartidos AS SELECT * FROM xpartidos;
CREATE TABLE yvotacoes AS SELECT * FROM xvotacoes;
CREATE TABLE ylistas AS SELECT * FROM xlistas;
CREATE TABLE yparticipacoes AS SELECT * FROM xparticipacoes;

-- Primary Keys
ALTER TABLE ydistritos ADD CONSTRAINT pk_ydistritos PRIMARY KEY (codigo);
ALTER TABLE yconcelhos ADD CONSTRAINT pk_yconcelhos PRIMARY KEY (codigo);
ALTER TABLE yfreguesias ADD CONSTRAINT pk_yfreguesias PRIMARY KEY (codigo);
ALTER TABLE ypartidos ADD CONSTRAINT pk_ypartidos PRIMARY KEY (sigla);
ALTER TABLE yvotacoes ADD CONSTRAINT pk_yvotacoes PRIMARY KEY (freguesia, partido);
ALTER TABLE ylistas ADD CONSTRAINT pk_ylistas PRIMARY KEY (distrito, partido);
ALTER TABLE yparticipacoes ADD CONSTRAINT pk_ypart_distrito PRIMARY KEY (distrito);

-- Foreign Keys
ALTER TABLE yconcelhos ADD CONSTRAINT fk_yconcelhos_distrito FOREIGN KEY (distrito) REFERENCES ydistritos(codigo);
ALTER TABLE yfreguesias ADD CONSTRAINT fk_yfreguesias_concelho FOREIGN KEY (concelho) REFERENCES yconcelhos(codigo);
ALTER TABLE yparticipacoes ADD CONSTRAINT fk_yparticipacoes_distrito FOREIGN KEY (distrito) REFERENCES ydistritos(codigo);
ALTER TABLE ylistas ADD CONSTRAINT fk_ylistas_distrito FOREIGN KEY (distrito) REFERENCES ydistritos(codigo);
ALTER TABLE ylistas ADD CONSTRAINT fk_ylistas_partido FOREIGN KEY (partido) REFERENCES ypartidos(sigla);
ALTER TABLE yvotacoes ADD CONSTRAINT fk_yvotacoes_freguesia FOREIGN KEY (freguesia) REFERENCES yfreguesias(codigo);
ALTER TABLE yvotacoes ADD CONSTRAINT fk_yvotacoes_partido FOREIGN KEY (partido) REFERENCES ypartidos(sigla);

-- Question 1 Queries: Selection and Join

-- Y
-- 1.a 
SELECT codigo, nome 
FROM yfreguesias 
WHERE concelho = 1103
   OR concelho = (  
        SELECT codigo
        FROM yconcelhos
        WHERE nome = 'Azambuja'
    );

/* 
-- Alternatively, as two separate queries:
SELECT codigo, nome 
FROM yfreguesias WHERE concelho = 1103;
SELECT f.codigo, f.nome 
FROM yfreguesias f JOIN yconcelhos c ON f.concelho = c.codigo WHERE c.nome = 'Azambuja';
*/

-- 1.b
SELECT p.sigla, p.designacao, l.mandatos 
FROM ypartidos p
JOIN ylistas l ON p.sigla = l.partido
JOIN ydistritos d ON l.distrito = d.codigo
WHERE d.nome = 'Lisboa';

-- 1.c
SELECT f.codigo, f.nome AS nome_freguesia, v.votos 
FROM yvotacoes v
JOIN yfreguesias f ON v.freguesia = f.codigo
JOIN yconcelhos c ON f.concelho = c.codigo
JOIN ydistritos d ON c.distrito = d.codigo
WHERE v.partido = 'BE' AND d.nome = 'Lisboa';


-- Question 2 Queries

-- 2.a
SELECT SUM(votos) AS total_votos 
FROM yvotacoes 
WHERE partido = 'PS';

-- 2.b
SELECT d.nome AS nome_distrito, v.partido, SUM(v.votos) AS total_votos
FROM yvotacoes v
JOIN yfreguesias f ON v.freguesia = f.codigo
JOIN yconcelhos c ON f.concelho = c.codigo
JOIN ydistritos d ON c.distrito = d.codigo
GROUP BY d.nome, v.partido
ORDER BY d.nome, total_votos DESC;

-- 2.c
SELECT v.partido, f.nome AS nome_freguesia, v.votos
FROM yvotacoes v
JOIN yfreguesias f ON v.freguesia = f.codigo
WHERE v.votos = (SELECT MAX(votos) FROM yvotacoes);

-- 2.d
SELECT distrito, partido, total_votos
FROM (
    SELECT d.nome AS distrito,
           v.partido,
           SUM(v.votos) AS total_votos,
           RANK() OVER (PARTITION BY d.nome ORDER BY SUM(v.votos) DESC) AS rank
    FROM yvotacoes v
    JOIN yfreguesias f ON v.freguesia = f.codigo
    JOIN yconcelhos c ON f.concelho = c.codigo
    JOIN ydistritos d ON c.distrito = d.codigo
    GROUP BY d.nome, v.partido
) r
WHERE rank = 1
ORDER BY distrito;


-- Question 3 Queries

SELECT sigla, designacao
FROM ypartidos
WHERE sigla NOT IN (
    SELECT l.partido
    FROM ylistas l 
    JOIN ydistritos d ON l.distrito = d.codigo
    WHERE d.nome = 'Lisboa'
);

-- Drop Environment Y

DROP TABLE yvotacoes CASCADE CONSTRAINTS;
DROP TABLE ylistas CASCADE CONSTRAINTS;
DROP TABLE yparticipacoes CASCADE CONSTRAINTS;
DROP TABLE yfreguesias CASCADE CONSTRAINTS;
DROP TABLE yconcelhos CASCADE CONSTRAINTS;
DROP TABLE ypartidos CASCADE CONSTRAINTS;
DROP TABLE ydistritos CASCADE CONSTRAINTS;