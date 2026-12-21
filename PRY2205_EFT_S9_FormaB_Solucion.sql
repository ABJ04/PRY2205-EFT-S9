SHOW USER



SET VERIFY OFF
-- Elegir USERS para XE o DATA para Cloud.
ACCEPT ts_datos CHAR DEFAULT 'USERS' PROMPT 'Tablespace USERS (XE) o DATA (Cloud) [USERS]: '
-- Cada clave debe tener >=12 caracteres, >=2 mayusculas, >=1 minuscula,
-- >=2 numeros, y no incluir el nombre de la cuenta. Usar claves distintas.g
-- Para estos prompts, evitar comillas dobles, apostrofes y ampersand.
ACCEPT clave_owner CHAR PROMPT 'Clave PRY2205_EFT: ' HIDE
ACCEPT clave_des CHAR PROMPT 'Clave PRY2205_EFT_DES: ' HIDE
ACCEPT clave_con CHAR PROMPT 'Clave PRY2205_EFT_CON: ' HIDE

-- Valida las claves antes de crear usuarios. Ejecutar con F5 como script.
-- Si la validacion falla, detenerse y corregir las claves antes del DDL.
WHENEVER SQLERROR EXIT SQL.SQLCODE
DECLARE
  PROCEDURE validar(p_clave VARCHAR2, p_usuario VARCHAR2) IS
  BEGIN
    IF LENGTH(p_clave) < 12 OR REGEXP_COUNT(p_clave, '[A-Z]', 1, 'c') < 2
       OR REGEXP_COUNT(p_clave, '[a-z]', 1, 'c') < 1
       OR REGEXP_COUNT(p_clave, '[0-9]') < 2
       OR INSTR(UPPER(p_clave), UPPER(p_usuario)) > 0 THEN
      RAISE_APPLICATION_ERROR(-20001, 'Clave no cumple politica: ' || p_usuario);
    END IF;
  END;
BEGIN
  validar('&clave_owner', 'PRY2205_EFT');
  validar('&clave_des', 'PRY2205_EFT_DES');
  validar('&clave_con', 'PRY2205_EFT_CON');
END;
/
CREATE USER PRY2205_EFT IDENTIFIED BY "&clave_owner"
  DEFAULT TABLESPACE &ts_datos TEMPORARY TABLESPACE TEMP
  QUOTA 10M ON &ts_datos;
CREATE USER PRY2205_EFT_DES IDENTIFIED BY "&clave_des"
  DEFAULT TABLESPACE &ts_datos TEMPORARY TABLESPACE TEMP
  QUOTA 10M ON &ts_datos;
CREATE USER PRY2205_EFT_CON IDENTIFIED BY "&clave_con"
  DEFAULT TABLESPACE &ts_datos TEMPORARY TABLESPACE TEMP
  QUOTA 10M ON &ts_datos;
UNDEFINE clave_owner
UNDEFINE clave_des
UNDEFINE clave_con
UNDEFINE ts_datos




CREATE ROLE PRY2205_ROL_D;
CREATE ROLE PRY2205_ROL_C;
GRANT PRY2205_ROL_D TO PRY2205_EFT_DES;
GRANT PRY2205_ROL_C TO PRY2205_EFT_CON;
-- Permisos de sistema individuales segun responsabilidades.
GRANT CREATE SESSION, CREATE TABLE, CREATE VIEW, CREATE SEQUENCE,
      CREATE SYNONYM, CREATE PUBLIC SYNONYM TO PRY2205_EFT;
-- El propietario puede indexar sus propias tablas sin CREATE ANY INDEX.
GRANT CREATE SESSION, CREATE TABLE, CREATE SEQUENCE, CREATE TRIGGER
      TO PRY2205_EFT_DES;
GRANT CREATE SESSION TO PRY2205_EFT_CON;

-- Evidencia de configuracion explicita de almacenamiento y roles.
SELECT username, default_tablespace, temporary_tablespace
FROM dba_users WHERE username IN ('PRY2205_EFT','PRY2205_EFT_DES','PRY2205_EFT_CON');
SELECT username, tablespace_name, max_bytes/1024/1024 AS cuota_mb
FROM dba_ts_quotas WHERE username IN ('PRY2205_EFT','PRY2205_EFT_DES','PRY2205_EFT_CON');
SELECT grantee, granted_role FROM dba_role_privs
WHERE grantee IN ('PRY2205_EFT_DES','PRY2205_EFT_CON');
SELECT grantee, privilege FROM dba_sys_privs
WHERE grantee IN ('PRY2205_EFT','PRY2205_EFT_DES','PRY2205_EFT_CON')
ORDER BY grantee, privilege;
WHENEVER SQLERROR CONTINUE




-- =====================================================================
-- 1B. PRY2205_EFT (propietario)
-- =====================================================================

SHOW USER
WHENEVER SQLERROR EXIT SQL.SQLCODE ROLLBACK
BEGIN
  IF USER <> 'PRY2205_EFT' THEN
    RAISE_APPLICATION_ERROR(-20004,'Conectarse como PRY2205_EFT');
  END IF;
END;
/
SELECT table_name FROM user_tables ORDER BY table_name;
SELECT table_name, column_id, column_name, data_type, data_length,
       data_precision, data_scale, nullable
FROM user_tab_columns
WHERE table_name IN ('CLIENTE','TARJETA_CLIENTE','CUOTA_TRANSAC_TARJETA_CLIENTE',
  'PAGO_MENSUAL_TARJETA_CLIENTE','TIPO_CLIENTE','PROFESION_OFICIO',
  'COMUNA','REGION','COBRO_MENSUAL_TARJETA')
ORDER BY table_name, column_id;
SELECT c.table_name, c.constraint_name, c.constraint_type, k.position,
       k.column_name, c.r_constraint_name
FROM user_constraints c JOIN user_cons_columns k
  ON k.constraint_name = c.constraint_name AND k.table_name = c.table_name
WHERE c.constraint_type IN ('P','R','U') ORDER BY c.table_name,c.constraint_name,k.position;
-- Validar cantidades base esperadas segun INSERT del anexo oficial.
SELECT 'CLIENTE' AS tabla, COUNT(*) AS filas FROM CLIENTE
UNION ALL SELECT 'TARJETA_CLIENTE', COUNT(*) FROM TARJETA_CLIENTE
UNION ALL SELECT 'TRANSACCION_TARJETA_CLIENTE', COUNT(*) FROM TRANSACCION_TARJETA_CLIENTE
UNION ALL SELECT 'CUOTA_TRANSAC_TARJETA_CLIENTE', COUNT(*) FROM CUOTA_TRANSAC_TARJETA_CLIENTE
UNION ALL SELECT 'PAGO_MENSUAL_TARJETA_CLIENTE', COUNT(*) FROM PAGO_MENSUAL_TARJETA_CLIENTE;
-- Esperado: 130, 130, 60, 714, 47 respectivamente.
-- El anexo actualiza ANNO_MES_PAGO a 2024 al finalizar la carga.
SELECT anno_mes_pago, COUNT(*) AS registros FROM PAGO_MENSUAL_TARJETA_CLIENTE
GROUP BY anno_mes_pago ORDER BY anno_mes_pago;
-- Sinonimos publicos: compartidos entre propietario y desarrollador/consultor.
-- Los sinonimos no otorgan privilegios por si solos.
CREATE OR REPLACE PUBLIC SYNONYM SYN_PANGO_CLIENTE FOR PRY2205_EFT.CLIENTE;
CREATE OR REPLACE PUBLIC SYNONYM SYN_PANGO_TARJETA FOR PRY2205_EFT.TARJETA_CLIENTE;
CREATE OR REPLACE PUBLIC SYNONYM SYN_PANGO_CUOTA FOR PRY2205_EFT.CUOTA_TRANSAC_TARJETA_CLIENTE;
CREATE OR REPLACE PUBLIC SYNONYM SYN_PANGO_PAGO FOR PRY2205_EFT.PAGO_MENSUAL_TARJETA_CLIENTE;
CREATE OR REPLACE PUBLIC SYNONYM SYN_PANGO_COBRO FOR PRY2205_EFT.COBRO_MENSUAL_TARJETA;
-- Sinonimos privados: tablas de catalogo usadas por el propietario en la vista.
CREATE OR REPLACE SYNONYM SYN_PANGO_TIPO FOR PRY2205_EFT.TIPO_CLIENTE;
CREATE OR REPLACE SYNONYM SYN_PANGO_PROF FOR PRY2205_EFT.PROFESION_OFICIO;
CREATE OR REPLACE SYNONYM SYN_PANGO_COMUNA FOR PRY2205_EFT.COMUNA;
CREATE OR REPLACE SYNONYM SYN_PANGO_REGION FOR PRY2205_EFT.REGION;

GRANT SELECT ON CLIENTE TO PRY2205_ROL_D;
GRANT SELECT ON TARJETA_CLIENTE TO PRY2205_ROL_D;
GRANT SELECT ON CUOTA_TRANSAC_TARJETA_CLIENTE TO PRY2205_ROL_D;
GRANT SELECT ON PAGO_MENSUAL_TARJETA_CLIENTE TO PRY2205_ROL_D;
-- El modelo de la figura 1 incluye COBRO_MENSUAL_TARJETA en el owner.
-- El desarrollador inserta el informe en esa tabla existente y puede delegar
-- SOLO la lectura al consultor, como pide el caso 2. No recibe UPDATE/DELETE.
GRANT INSERT ON COBRO_MENSUAL_TARJETA TO PRY2205_ROL_D;
GRANT SELECT ON COBRO_MENSUAL_TARJETA TO PRY2205_EFT_DES WITH GRANT OPTION;
-- PRY2205_ROL_C recibe acceso al resultado, no a los datos base innecesarios.
SELECT synonym_name, table_owner, table_name FROM all_synonyms
WHERE owner IN (USER,'PUBLIC') AND synonym_name LIKE 'SYN_PANGO_%'
ORDER BY owner,synonym_name;





-- =====================================================================
-- 2. PRY2205_EFT_DES (desarrollador): informe mensual
-- =====================================================================
SHOW USER
WHENEVER SQLERROR EXIT SQL.SQLCODE ROLLBACK
BEGIN
  IF USER <> 'PRY2205_EFT_DES' THEN
    RAISE_APPLICATION_ERROR(-20004,'Conectarse como PRY2205_EFT_DES');
  END IF;
END;
/
SET VERIFY OFF
-- Periodo parametrico. Valores por defecto requeridos por el enunciado.
ACCEPT periodo_anio NUMBER DEFAULT 2024 PROMPT 'Anio del informe [2024]: '
ACCEPT periodo_mes NUMBER DEFAULT 3 PROMPT 'Mes del informe [3]: '

VARIABLE inicio_mes VARCHAR2(10)
BEGIN
  IF &periodo_mes NOT BETWEEN 1 AND 12 OR &periodo_mes <> TRUNC(&periodo_mes)
     OR &periodo_anio NOT BETWEEN 1900 AND 9998 OR &periodo_anio <> TRUNC(&periodo_anio) THEN
    RAISE_APPLICATION_ERROR(-20002,'Periodo invalido');
  END IF;
  :inicio_mes := TO_CHAR(&periodo_anio,'FM0000') || '-' || TO_CHAR(&periodo_mes,'FM00') || '-01';
END;
/
INSERT INTO SYN_PANGO_COBRO (
  FECHA_PROCESO, NRO_TARJETA, RUN_CLIENTE, NOMBRE_CLIENTE,
  CUPO_TOTAL_ASIGNADO, CUPO_DISPONIBLE_ANTES_PAGO, VALOR_PAGO_MES,
  SALDO_PAGO_MES_ANT, VALOR_TOTAL_PAGAR_MES, CUPO_DISPONIBLE_DP_PAGO,
  FECHA_ULTIMO_PAGO
)
SELECT TO_NUMBER(TO_CHAR(TO_DATE(:inicio_mes,'FXYYYY-MM-DD'),'YYYYMM')) AS fecha_proceso,
       t.nro_tarjeta AS nro_tarjeta,
       TO_CHAR(c.numrun,'FM9999999990') || '-' || c.dvrun AS run_cliente,
       SUBSTR(UPPER(TRIM(c.pnombre) || ' ' || TRIM(c.appaterno)),1,50) AS nombre_cliente,
       ROUND(t.cupo_compra+t.cupo_super_avance) AS cupo_total_asignado,
       ROUND(t.cupo_disp_compra+t.cupo_disp_sp_avance) AS cupo_disponible_antes_pago,
       ROUND(NVL(q.valor_mes,0)) AS valor_pago_mes,
       ROUND(NVL(p.saldo_anterior,0)) AS saldo_pago_mes_ant,
       ROUND(NVL(q.valor_mes,0)+NVL(p.saldo_anterior,0)) AS valor_total_pagar_mes,
       ROUND(t.cupo_disp_compra+t.cupo_disp_sp_avance+NVL(q.valor_mes,0)) AS cupo_disponible_dp_pago,
       p.fecha_ultimo_pago AS fecha_ultimo_pago
FROM SYN_PANGO_TARJETA t
JOIN SYN_PANGO_CLIENTE c ON c.numrun = t.numrun
LEFT JOIN (
  SELECT nro_tarjeta, SUM(valor_cuota) AS valor_mes
  FROM SYN_PANGO_CUOTA
  WHERE fecha_venc_cuota >= TO_DATE(:inicio_mes,'FXYYYY-MM-DD')
    AND fecha_venc_cuota < ADD_MONTHS(TO_DATE(:inicio_mes,'FXYYYY-MM-DD'),1)
  GROUP BY nro_tarjeta
) q ON q.nro_tarjeta = t.nro_tarjeta
LEFT JOIN (
  SELECT nro_tarjeta,
    SUM(CASE WHEN anno_mes_pago = TO_NUMBER(TO_CHAR(ADD_MONTHS(TO_DATE(:inicio_mes,'FXYYYY-MM-DD'),-1),'YYYYMM'))
             THEN saldo_por_pagar ELSE 0 END) AS saldo_anterior,
    MAX(CASE WHEN fecha_pago < ADD_MONTHS(TO_DATE(:inicio_mes,'FXYYYY-MM-DD'),1)
             THEN fecha_pago END) AS fecha_ultimo_pago
  FROM SYN_PANGO_PAGO
  GROUP BY nro_tarjeta
) p ON p.nro_tarjeta = t.nro_tarjeta
WHERE (NVL(q.valor_mes,0) > 0 OR NVL(p.saldo_anterior,0) > 0)
  AND NOT EXISTS (SELECT 1 FROM SYN_PANGO_COBRO x
    WHERE x.fecha_proceso = TO_NUMBER(TO_CHAR(TO_DATE(:inicio_mes,'FXYYYY-MM-DD'),'YYYYMM'))
      AND x.nro_tarjeta = t.nro_tarjeta);

SELECT fecha_proceso, COUNT(*) AS filas, COUNT(DISTINCT nro_tarjeta) AS tarjetas,
       SUM(valor_pago_mes) AS cuotas, SUM(saldo_pago_mes_ant) AS saldos,
       SUM(valor_total_pagar_mes) AS total_cobro
FROM SYN_PANGO_COBRO WHERE fecha_proceso = &periodo_anio * 100 + &periodo_mes
GROUP BY fecha_proceso;
-- Debe devolver cero filas.
SELECT fecha_proceso, nro_tarjeta FROM SYN_PANGO_COBRO
WHERE fecha_proceso = &periodo_anio * 100 + &periodo_mes
  AND (valor_total_pagar_mes <> valor_pago_mes + saldo_pago_mes_ant
       OR cupo_disponible_dp_pago <> cupo_disponible_antes_pago + valor_pago_mes);
-- Control adicional: si existe un error en las identidades, no confirmar.
DECLARE
  v_errores NUMBER;
BEGIN
  SELECT COUNT(*) INTO v_errores FROM SYN_PANGO_COBRO
  WHERE fecha_proceso = &periodo_anio * 100 + &periodo_mes
    AND (valor_total_pagar_mes <> valor_pago_mes + saldo_pago_mes_ant
      OR cupo_disponible_dp_pago <> cupo_disponible_antes_pago + valor_pago_mes);
  IF v_errores > 0 THEN
    ROLLBACK;
    RAISE_APPLICATION_ERROR(-20003,'Error en identidades de cobro');
  END IF;
END;
/
COMMIT;
-- Otorgar consulta via rol, asignado previamente a PRY2205_EFT_CON.
-- El GRANT realiza commit implicito; la carga se confirma previamente.
GRANT SELECT ON PRY2205_EFT.COBRO_MENSUAL_TARJETA TO PRY2205_ROL_C;
SELECT fecha_proceso, nro_tarjeta, run_cliente, nombre_cliente,
       cupo_total_asignado, cupo_disponible_antes_pago, valor_pago_mes,
       saldo_pago_mes_ant, valor_total_pagar_mes, cupo_disponible_dp_pago,
       TO_CHAR(fecha_ultimo_pago,'DD/MM/YY') AS fecha_ultimo_pago
FROM SYN_PANGO_COBRO WHERE fecha_proceso = &periodo_anio * 100 + &periodo_mes
ORDER BY fecha_proceso, valor_total_pagar_mes, nro_tarjeta;
UNDEFINE periodo_anio
UNDEFINE periodo_mes
WHENEVER SQLERROR CONTINUE






-- =====================================================================
-- 3.1. PRY2205_EFT (propietario): vista de solo lectura
-- =====================================================================
SHOW USER
WHENEVER SQLERROR EXIT SQL.SQLCODE ROLLBACK
BEGIN
  IF USER <> 'PRY2205_EFT' THEN
    RAISE_APPLICATION_ERROR(-20004,'Conectarse como PRY2205_EFT');
  END IF;
END;
/
CREATE OR REPLACE VIEW VW_INFO_CLIENTE_COMPLETA AS
SELECT ROW_NUMBER() OVER (ORDER BY c.numrun) AS nro,
       TO_CHAR(c.numrun,'FM999G999G990','NLS_NUMERIC_CHARACTERS='',.''') || '-' || c.dvrun AS run_cliente,
       INITCAP(TRIM(c.pnombre) || ' ' || TRIM(c.appaterno)) AS nombre_cliente,
       NVL(tc.nombre_tipo_cliente,'SIN TIPO') AS nombre_tipo_cliente,
       NVL(po.nombre_prof_ofic,'SIN PROFESION') AS profesion,
       NVL(co.nombre_comuna,'SIN COMUNA') AS nombre_comuna,
       NVL(re.nombre_region,'SIN REGION') AS nombre_region,
       CASE WHEN c.cod_tipo_cliente BETWEEN 10 AND 20 THEN 'ALTO INGRESO'
            WHEN c.cod_tipo_cliente = 30 THEN 'MEDIO INGRESO'
            ELSE 'BAJO INGRESO' END AS segmento_ingreso,
       ta.numero_tarjeta AS numero_tarjeta
FROM SYN_PANGO_CLIENTE c
LEFT JOIN SYN_PANGO_TIPO tc ON tc.cod_tipo_cliente = c.cod_tipo_cliente
LEFT JOIN SYN_PANGO_PROF po ON po.cod_prof_ofic = c.cod_prof_ofic
LEFT JOIN SYN_PANGO_COMUNA co ON co.cod_region = c.cod_region
  AND co.cod_provincia = c.cod_provincia AND co.cod_comuna = c.cod_comuna
LEFT JOIN SYN_PANGO_REGION re ON re.cod_region = c.cod_region
LEFT JOIN (SELECT numrun, MIN(nro_tarjeta) AS numero_tarjeta
           FROM SYN_PANGO_TARJETA GROUP BY numrun) ta ON ta.numrun = c.numrun
WITH READ ONLY;
-- ORDER BY al consultar la vista: una vista no garantiza orden de entrega.
SELECT * FROM VW_INFO_CLIENTE_COMPLETA ORDER BY nro;
SELECT (SELECT COUNT(*) FROM SYN_PANGO_CLIENTE) AS clientes_base,
       (SELECT COUNT(*) FROM VW_INFO_CLIENTE_COMPLETA) AS clientes_vista,
       (SELECT COUNT(DISTINCT run_cliente) FROM VW_INFO_CLIENTE_COMPLETA) AS clientes_unicos
FROM dual;
SELECT object_name,status FROM user_objects WHERE object_name = 'VW_INFO_CLIENTE_COMPLETA';
SELECT line, position, text FROM user_errors WHERE name = 'VW_INFO_CLIENTE_COMPLETA' ORDER BY sequence;
CREATE OR REPLACE PUBLIC SYNONYM SYN_PANGO_INFO_CLIENTE FOR PRY2205_EFT.VW_INFO_CLIENTE_COMPLETA;
GRANT SELECT ON VW_INFO_CLIENTE_COMPLETA TO PRY2205_ROL_C;







-- =====================================================================
-- 3.2. PRY2205_EFT (propietario): planes de ejecucion antes/despues
-- =====================================================================
SHOW USER
WHENEVER SQLERROR EXIT SQL.SQLCODE ROLLBACK
BEGIN
  IF USER <> 'PRY2205_EFT' THEN
    RAISE_APPLICATION_ERROR(-20004,'Conectarse como PRY2205_EFT');
  END IF;
END;
/
-- Revisar estadisticas e indices existentes antes de proponer uno nuevo.
SELECT i.table_name,i.index_name,i.uniqueness,i.status,c.column_position,c.column_name
FROM user_indexes i JOIN user_ind_columns c ON c.index_name=i.index_name
WHERE i.table_name IN ('CLIENTE','TARJETA_CLIENTE','TIPO_CLIENTE','PROFESION_OFICIO','COMUNA','REGION')
ORDER BY i.table_name,i.index_name,c.column_position;
BEGIN
  DBMS_STATS.GATHER_TABLE_STATS(USER,'CLIENTE',cascade=>TRUE);
  DBMS_STATS.GATHER_TABLE_STATS(USER,'TARJETA_CLIENTE',cascade=>TRUE);
END;
/
DELETE FROM plan_table WHERE statement_id IN ('PANGO_ANTES','PANGO_DESPUES');
EXPLAIN PLAN SET STATEMENT_ID='PANGO_ANTES' FOR
SELECT * FROM VW_INFO_CLIENTE_COMPLETA ORDER BY nro;
SELECT * FROM TABLE(DBMS_XPLAN.DISPLAY(NULL,'PANGO_ANTES','TYPICAL +PREDICATE'));

DECLARE
  v_existe NUMBER;
BEGIN
  SELECT COUNT(*) INTO v_existe FROM user_indexes i
  WHERE i.table_name='TARJETA_CLIENTE'
    AND EXISTS (SELECT 1 FROM user_ind_columns c WHERE c.index_name=i.index_name
                AND c.column_position=1 AND c.column_name='NUMRUN')
    AND EXISTS (SELECT 1 FROM user_ind_columns c WHERE c.index_name=i.index_name
                AND c.column_position=2 AND c.column_name='NRO_TARJETA');
  IF v_existe = 0 THEN
    EXECUTE IMMEDIATE 'CREATE INDEX IDX_PANGO_TAR_RUN_NRO ON TARJETA_CLIENTE(NUMRUN,NRO_TARJETA)';
  END IF;
END;
/
BEGIN
  DBMS_STATS.GATHER_TABLE_STATS(USER,'TARJETA_CLIENTE',cascade=>TRUE);
END;
/
EXPLAIN PLAN SET STATEMENT_ID='PANGO_DESPUES' FOR
SELECT * FROM VW_INFO_CLIENTE_COMPLETA ORDER BY nro;
SELECT * FROM TABLE(DBMS_XPLAN.DISPLAY(NULL,'PANGO_DESPUES','TYPICAL +PREDICATE'));
SELECT statement_id, operation, options, object_name, cost, cardinality
FROM plan_table WHERE statement_id IN ('PANGO_ANTES','PANGO_DESPUES')
ORDER BY statement_id,id;







-- =====================================================================
-- 4. PRY2205_EFT_CON (consulta): ejecucion de ambos informes
-- =====================================================================
SHOW USER
SELECT * FROM session_roles WHERE role='PRY2205_ROL_C';
ACCEPT periodo_anio NUMBER DEFAULT 2024 PROMPT 'Anio del informe [2024]: '
ACCEPT periodo_mes NUMBER DEFAULT 3 PROMPT 'Mes del informe [3]: '
SELECT fecha_proceso,nro_tarjeta,run_cliente,nombre_cliente,cupo_total_asignado,
       cupo_disponible_antes_pago,valor_pago_mes,saldo_pago_mes_ant,
       valor_total_pagar_mes,cupo_disponible_dp_pago,
       TO_CHAR(fecha_ultimo_pago,'DD/MM/YY') AS fecha_ultimo_pago
FROM SYN_PANGO_COBRO
WHERE fecha_proceso = &periodo_anio * 100 + &periodo_mes
ORDER BY fecha_proceso,valor_total_pagar_mes,nro_tarjeta;
SELECT * FROM SYN_PANGO_INFO_CLIENTE ORDER BY nro;
UNDEFINE periodo_anio
UNDEFINE periodo_mes
-- Verificacion: el consultor no debe recibir permisos de escritura ni DDL.
SELECT * FROM session_privs ORDER BY privilege;

