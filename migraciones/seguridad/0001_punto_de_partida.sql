-- Punto de partida del versionado de esquema (Hito 3).
-- No cambia nada de la estructura vigente: solo crea la tabla de versión y deja registrada la estructura ACTUAL de cada BD como versión 1.
-- Guardar en UTF-8 (VS Code), nunca desde EMS (porque EMS guarda como UTF-16).
CREATE TABLE ESQUEMA_VERSION (
    ID          INTEGER NOT NULL PRIMARY KEY,
    VERSION     INTEGER NOT NULL,
    ACTUALIZADO  TIMESTAMP
);
COMMIT;
INSERT INTO ESQUEMA_VERSION (ID, VERSION, ACTUALIZADO) VALUES (1, 1, CURRENT_TIMESTAMP);
COMMIT;
