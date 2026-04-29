drop database if exists card_game ;

CREATE DATABASE card_game ;

CREATE TABLE rarezas (
                         id                SMALLSERIAL  PRIMARY KEY,
                         slug              VARCHAR(20)  UNIQUE NOT NULL,
                         nombre            VARCHAR(30)  NOT NULL,
                         orden             SMALLINT     NOT NULL,         -- 1=Común … 7=Limitada
                         probabilidad_pct  NUMERIC(5,2) NOT NULL,         -- 60.00, 20.00, 10.00...
                         multiplicador_poder NUMERIC(4,2) NOT NULL,       -- ×1.0, ×1.3, ×1.7...
                         color_hex         CHAR(7)      NOT NULL
);


CREATE TABLE familias (
                          id             SMALLSERIAL  PRIMARY KEY,
                          slug           VARCHAR(20)  UNIQUE NOT NULL,
                          nombre         VARCHAR(30)  NOT NULL,
                          ratio_atk      NUMERIC(4,2) NOT NULL,   -- fracción del poder base (suma = 1)
                          ratio_def      NUMERIC(4,2) NOT NULL,
                          ratio_vel      NUMERIC(4,2) NOT NULL,
                          efecto_pasivo  TEXT         NOT NULL,
                          habilidad_leg  TEXT         NOT NULL
);

CREATE TABLE catalogo_cartas (
                                 id               SERIAL        PRIMARY KEY,
                                 slug             VARCHAR(80)   UNIQUE NOT NULL,
                                 nombre           VARCHAR(80)   NOT NULL,
                                 familia_id       SMALLINT      NOT NULL REFERENCES familias(id),
                                 rareza_base_id   SMALLINT      NOT NULL REFERENCES rarezas(id),
                                 poder_base       SMALLINT      NOT NULL,              -- presupuesto de stats base
                                 frags_evolucion  SMALLINT      NOT NULL,              -- frags para subir UNA rareza
                                 frags_desmantelar SMALLINT     NOT NULL,              -- frags al romper esta carta
                                 descripcion      TEXT          NOT NULL,
                                 ilustracion_url  TEXT,
    -- Rutas, efectos especiales y metadata variable en JSONB
                                 datos_especiales  JSONB         NOT NULL DEFAULT '{}',
                                 es_activa        BOOLEAN       NOT NULL DEFAULT true,
                                 es_limitada      BOOLEAN       NOT NULL DEFAULT false,
                                 disponible_hasta TIMESTAMPTZ,
                                 creada_en        TIMESTAMPTZ   NOT NULL DEFAULT NOW()
);

CREATE INDEX idx_catalogo_familia  ON catalogo_cartas(familia_id);
CREATE INDEX idx_catalogo_rareza   ON catalogo_cartas(rareza_base_id);
CREATE INDEX idx_catalogo_jsonb    ON catalogo_cartas USING gin(datos_especiales);
CREATE INDEX idx_catalogo_activa   ON catalogo_cartas(es_activa) WHERE es_activa = true;


CREATE TABLE jugadores (
                           id               BIGSERIAL     PRIMARY KEY,
                           username         VARCHAR(50)   UNIQUE NOT NULL,
                           email            VARCHAR(120)  UNIQUE NOT NULL,
                           password_hash    VARCHAR(255)  NOT NULL,
                           saldo_fragmentos INT           NOT NULL DEFAULT 0,
                           creado_en        TIMESTAMPTZ   NOT NULL DEFAULT NOW(),
                           ultimo_acceso    TIMESTAMPTZ,
                           CONSTRAINT saldo_positivo CHECK (saldo_fragmentos >= 0)
);

CREATE TABLE inventario_jugador (
                                    id               BIGSERIAL     PRIMARY KEY,
                                    jugador_id       BIGINT        NOT NULL REFERENCES jugadores(id) ON DELETE CASCADE,
                                    carta_id         INT           NOT NULL REFERENCES catalogo_cartas(id),
                                    rareza_actual_id SMALLINT      NOT NULL REFERENCES rarezas(id),
                                    ruta_elegida_id  SMALLINT      REFERENCES familias(id),   -- NULL hasta 1ª evolución

    -- Stats calculados al momento de obtener/evolucionar la carta
    -- Se almacenan para no recalcular en cada lectura de combate
                                    ataque_actual    SMALLINT      NOT NULL,
                                    defensa_actual   SMALLINT      NOT NULL,
                                    velocidad_actual SMALLINT      NOT NULL,

                                    obtenida_en      TIMESTAMPTZ   NOT NULL DEFAULT NOW(),
                                    origen           VARCHAR(20)   NOT NULL -- 'sobre'|'craft'|'evento'|'recompensa'


);

CREATE INDEX idx_inv_jugador      ON inventario_jugador(jugador_id, carta_id);
CREATE INDEX idx_inv_duplicados   ON inventario_jugador(jugador_id, carta_id)
    WHERE ruta_elegida_id IS NULL;

CREATE TABLE historial_fragmentos (
                                      id            BIGSERIAL    PRIMARY KEY,
                                      jugador_id    BIGINT       NOT NULL REFERENCES jugadores(id),
                                      delta         INT          NOT NULL,           -- +N ganado / -N gastado
                                      motivo        VARCHAR(25)  NOT NULL,           -- 'evolucion'|'desmantelar'|'evento'
                                      inv_carta_id  BIGINT       REFERENCES inventario_jugador(id) ON DELETE SET NULL,
                                      creado_en     TIMESTAMPTZ  NOT NULL DEFAULT NOW()
);
