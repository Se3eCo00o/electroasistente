-- =============================================================================
-- ElectroAsistente IA — Database Schema
-- Supabase (PostgreSQL 15+) con pgvector
-- Normativa: REBT (RD 842/2002)
-- =============================================================================
-- Orden de ejecución en Supabase SQL Editor:
--   1. Extensions
--   2. Tables
--   3. Indexes
--   4. Row Level Security
-- =============================================================================

-- ---------------------------------------------------------------------------
-- 0. EXTENSIONS
-- ---------------------------------------------------------------------------

CREATE EXTENSION IF NOT EXISTS "uuid-ossp";
CREATE EXTENSION IF NOT EXISTS "vector";           -- pgvector para embeddings REBT


-- ---------------------------------------------------------------------------
-- 1. TABLES
-- ---------------------------------------------------------------------------

-- 1.1  users ─────────────────────────────────────────────────────────────────
-- Extiende auth.users de Supabase Auth. Un registro por usuario autenticado.

CREATE TABLE IF NOT EXISTS public.users (
  id            UUID PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
  email         TEXT        NOT NULL UNIQUE,
  full_name     TEXT        NOT NULL,
  role          TEXT        NOT NULL DEFAULT 'electrician'
                            CHECK (role IN ('electrician', 'admin')),
  avatar_url    TEXT,
  created_at    TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at    TIMESTAMPTZ NOT NULL DEFAULT now()
);

COMMENT ON TABLE public.users IS 'Perfil de usuario vinculado a Supabase Auth';
COMMENT ON COLUMN public.users.role IS 'electrician | admin';


-- 1.2  projects ───────────────────────────────────────────────────────────────
-- Obra eléctrica industrial o comercial. Contrato con shared/types/index.ts: Project

CREATE TABLE IF NOT EXISTS public.projects (
  id                UUID        PRIMARY KEY DEFAULT uuid_generate_v4(),
  user_id           UUID        NOT NULL REFERENCES public.users(id) ON DELETE CASCADE,
  name              TEXT        NOT NULL,
  client            TEXT        NOT NULL,
  address           TEXT        NOT NULL,
  installation_type TEXT        NOT NULL
                                CHECK (installation_type IN ('industrial', 'commercial', 'residential')),
  contracted_power  NUMERIC(10, 2) NOT NULL CHECK (contracted_power > 0), -- kW
  status            TEXT        NOT NULL DEFAULT 'active'
                                CHECK (status IN ('active', 'completed', 'paused')),
  notes             TEXT,
  created_at        TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at        TIMESTAMPTZ NOT NULL DEFAULT now()
);

COMMENT ON TABLE public.projects IS 'Obra eléctrica industrial/comercial';
COMMENT ON COLUMN public.projects.contracted_power IS 'Potencia contratada en kW (ITC-BT-10)';
COMMENT ON COLUMN public.projects.installation_type IS 'industrial | commercial | residential';


-- 1.3  calculations ───────────────────────────────────────────────────────────
-- Resultado de cálculo de sección de cable. Contrato: CableCalculation
-- REGLA: requires_human_validation siempre se evalúa; nunca se omite.

CREATE TABLE IF NOT EXISTS public.calculations (
  id                       UUID        PRIMARY KEY DEFAULT uuid_generate_v4(),
  project_id               UUID        NOT NULL REFERENCES public.projects(id) ON DELETE CASCADE,
  created_by               UUID        NOT NULL REFERENCES public.users(id),
  description              TEXT        NOT NULL,

  -- Parámetros de entrada
  power_w                  NUMERIC(12, 2) NOT NULL CHECK (power_w > 0),   -- W
  voltage_v                NUMERIC(6,  2) NOT NULL CHECK (voltage_v > 0), -- V (230 / 400)
  length_m                 NUMERIC(10, 2) NOT NULL CHECK (length_m > 0),  -- m
  material                 TEXT        NOT NULL CHECK (material IN ('Cu', 'Al')),
  installation_type        TEXT        NOT NULL,  -- según ITC-BT-19 (tabla de instalación)

  -- Resultado calculado
  section_mm2              NUMERIC(8,  2) NOT NULL CHECK (section_mm2 > 0), -- mm²
  max_current_a            NUMERIC(8,  2) NOT NULL,                          -- A
  voltage_drop_pct         NUMERIC(5,  2) NOT NULL,                          -- %
  itc_reference            TEXT        NOT NULL,  -- ej: 'ITC-BT-19, Tabla 1'
  suggested_breaker_a      NUMERIC(8,  2) NOT NULL,                          -- A
  is_valid                 BOOLEAN     NOT NULL DEFAULT false,

  -- Control de validación humana obligatorio (agents.md regla 2)
  requires_human_validation BOOLEAN    NOT NULL DEFAULT true,
  validated_by             UUID        REFERENCES public.users(id),
  validated_at             TIMESTAMPTZ,

  created_at               TIMESTAMPTZ NOT NULL DEFAULT now()
);

COMMENT ON TABLE public.calculations IS 'Cálculos de sección de cable conforme REBT';
COMMENT ON COLUMN public.calculations.itc_reference        IS 'Referencia exacta ITC-BT obligatoria (agents.md regla 3)';
COMMENT ON COLUMN public.calculations.requires_human_validation IS 'NUNCA puede ser false en certificados (agents.md regla 2)';
COMMENT ON COLUMN public.calculations.voltage_drop_pct     IS '% caída de tensión — máx 3% iluminación / 5% otros (ITC-BT-19)';


-- 1.4  materials ──────────────────────────────────────────────────────────────
-- Stock de materiales por obra. Contrato: Material

CREATE TABLE IF NOT EXISTS public.materials (
  id           UUID        PRIMARY KEY DEFAULT uuid_generate_v4(),
  project_id   UUID        NOT NULL REFERENCES public.projects(id) ON DELETE CASCADE,
  name         TEXT        NOT NULL,
  reference    TEXT        NOT NULL,        -- referencia comercial
  quantity     NUMERIC(10, 2) NOT NULL DEFAULT 0 CHECK (quantity >= 0),
  unit         TEXT        NOT NULL,        -- m, ud, kg, ...
  installed    NUMERIC(10, 2) NOT NULL DEFAULT 0 CHECK (installed >= 0),
  pending      NUMERIC(10, 2) GENERATED ALWAYS AS (quantity - installed) STORED,
  min_stock    NUMERIC(10, 2) NOT NULL DEFAULT 0 CHECK (min_stock >= 0), -- alerta si pending < min_stock
  created_at   TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at   TIMESTAMPTZ NOT NULL DEFAULT now(),

  CONSTRAINT installed_le_quantity CHECK (installed <= quantity)
);

COMMENT ON TABLE public.materials IS 'Stock de materiales por proyecto';
COMMENT ON COLUMN public.materials.pending   IS 'Columna calculada: quantity - installed';
COMMENT ON COLUMN public.materials.min_stock IS 'Umbral de alerta de stock bajo (agente autónomo)';


-- 1.5  daily_logs ─────────────────────────────────────────────────────────────
-- Bitácora diaria de obra. Contrato: DailyLog

CREATE TABLE IF NOT EXISTS public.daily_logs (
  id              UUID        PRIMARY KEY DEFAULT uuid_generate_v4(),
  project_id      UUID        NOT NULL REFERENCES public.projects(id) ON DELETE CASCADE,
  created_by      UUID        NOT NULL REFERENCES public.users(id),
  date            DATE        NOT NULL,
  summary         TEXT        NOT NULL,
  activities      TEXT[]      NOT NULL DEFAULT '{}',
  materials_used  JSONB       NOT NULL DEFAULT '[]', -- [{materialId, quantity}]
  photos          TEXT[]      NOT NULL DEFAULT '{}', -- URLs de Supabase Storage
  created_at      TIMESTAMPTZ NOT NULL DEFAULT now(),

  CONSTRAINT unique_log_per_day UNIQUE (project_id, date)
);

COMMENT ON TABLE public.daily_logs IS 'Bitácora diaria de obra (registro autónomo del agente)';
COMMENT ON COLUMN public.daily_logs.materials_used IS 'Array JSONB: [{materialId: uuid, quantity: number}]';
COMMENT ON COLUMN public.daily_logs.photos IS 'URLs de Supabase Storage';


-- 1.6  documents ──────────────────────────────────────────────────────────────
-- Documentación técnica generada o subida (informes, certificados, planos)

CREATE TABLE IF NOT EXISTS public.documents (
  id           UUID        PRIMARY KEY DEFAULT uuid_generate_v4(),
  project_id   UUID        NOT NULL REFERENCES public.projects(id) ON DELETE CASCADE,
  created_by   UUID        NOT NULL REFERENCES public.users(id),
  name         TEXT        NOT NULL,
  doc_type     TEXT        NOT NULL
               CHECK (doc_type IN ('certificate', 'report', 'plan', 'quote', 'other')),
  storage_path TEXT        NOT NULL,  -- path en Supabase Storage
  mime_type    TEXT        NOT NULL DEFAULT 'application/pdf',
  size_bytes   BIGINT      NOT NULL DEFAULT 0,

  -- Certificados requieren validación humana (agents.md regla 2)
  requires_human_validation BOOLEAN NOT NULL DEFAULT true,
  signed_by    UUID        REFERENCES public.users(id),
  signed_at    TIMESTAMPTZ,

  created_at   TIMESTAMPTZ NOT NULL DEFAULT now()
);

COMMENT ON TABLE public.documents IS 'Documentación técnica: certificados, informes, planos';
COMMENT ON COLUMN public.documents.requires_human_validation IS 'Certificados SIEMPRE true — el agente nunca firma (agents.md regla 2)';


-- 1.7  rebt_embeddings ────────────────────────────────────────────────────────
-- Vectores semánticos de los 44 ITC-BT para búsqueda RAG con pgvector

CREATE TABLE IF NOT EXISTS public.rebt_embeddings (
  id           UUID        PRIMARY KEY DEFAULT uuid_generate_v4(),
  itc_code     TEXT        NOT NULL,   -- ej: 'ITC-BT-19'
  section      TEXT,                   -- ej: 'Tabla 1 — Intensidades admisibles'
  content      TEXT        NOT NULL,   -- texto original del fragmento normativo
  embedding    vector(1536) NOT NULL,  -- OpenAI text-embedding-3-small / Cohere / similar
  metadata     JSONB        NOT NULL DEFAULT '{}',
  created_at   TIMESTAMPTZ NOT NULL DEFAULT now(),

  CONSTRAINT valid_itc_code CHECK (itc_code ~ '^ITC-BT-\d{2}$')
);

COMMENT ON TABLE public.rebt_embeddings IS 'Embeddings vectoriales de los 44 ITC-BT del REBT (RD 842/2002)';
COMMENT ON COLUMN public.rebt_embeddings.embedding IS 'vector(1536) — compatible con text-embedding-3-small';
COMMENT ON COLUMN public.rebt_embeddings.metadata IS 'Metadatos adicionales: página, capítulo, figura, etc.';


-- ---------------------------------------------------------------------------
-- 2. INDEXES
-- ---------------------------------------------------------------------------

-- projects
CREATE INDEX IF NOT EXISTS idx_projects_user_id   ON public.projects (user_id);
CREATE INDEX IF NOT EXISTS idx_projects_status     ON public.projects (status);

-- calculations
CREATE INDEX IF NOT EXISTS idx_calculations_project_id  ON public.calculations (project_id);
CREATE INDEX IF NOT EXISTS idx_calculations_created_by  ON public.calculations (created_by);
CREATE INDEX IF NOT EXISTS idx_calculations_is_valid     ON public.calculations (is_valid);
CREATE INDEX IF NOT EXISTS idx_calculations_requires_hv  ON public.calculations (requires_human_validation)
  WHERE requires_human_validation = true AND validated_at IS NULL; -- cálculos pendientes de validación

-- materials
CREATE INDEX IF NOT EXISTS idx_materials_project_id  ON public.materials (project_id);

-- daily_logs
CREATE INDEX IF NOT EXISTS idx_daily_logs_project_id  ON public.daily_logs (project_id);
CREATE INDEX IF NOT EXISTS idx_daily_logs_date         ON public.daily_logs (date DESC);
CREATE INDEX IF NOT EXISTS idx_daily_logs_created_by   ON public.daily_logs (created_by);

-- documents
CREATE INDEX IF NOT EXISTS idx_documents_project_id   ON public.documents (project_id);
CREATE INDEX IF NOT EXISTS idx_documents_doc_type      ON public.documents (doc_type);
CREATE INDEX IF NOT EXISTS idx_documents_unsigned      ON public.documents (requires_human_validation)
  WHERE requires_human_validation = true AND signed_at IS NULL; -- certificados sin firmar

-- rebt_embeddings — índice HNSW para búsqueda ANN por similitud coseno
CREATE INDEX IF NOT EXISTS idx_rebt_embeddings_vector
  ON public.rebt_embeddings
  USING hnsw (embedding vector_cosine_ops)
  WITH (m = 16, ef_construction = 64);

CREATE INDEX IF NOT EXISTS idx_rebt_embeddings_itc_code ON public.rebt_embeddings (itc_code);


-- ---------------------------------------------------------------------------
-- 3. UPDATED_AT TRIGGER (tablas con updated_at)
-- ---------------------------------------------------------------------------

CREATE OR REPLACE FUNCTION public.set_updated_at()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
  NEW.updated_at = now();
  RETURN NEW;
END;
$$;

CREATE OR REPLACE TRIGGER trg_users_updated_at
  BEFORE UPDATE ON public.users
  FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

CREATE OR REPLACE TRIGGER trg_projects_updated_at
  BEFORE UPDATE ON public.projects
  FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

CREATE OR REPLACE TRIGGER trg_materials_updated_at
  BEFORE UPDATE ON public.materials
  FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();


-- ---------------------------------------------------------------------------
-- 4. ROW LEVEL SECURITY (RLS)
-- ---------------------------------------------------------------------------
-- Principio: cada usuario solo accede a sus propios datos.
-- Los admins ven todo dentro de su tenant.
-- rebt_embeddings es de solo lectura para todos los usuarios autenticados.

-- Helper: rol del usuario actual
CREATE OR REPLACE FUNCTION public.current_user_role()
RETURNS TEXT
LANGUAGE sql STABLE
AS $$
  SELECT role FROM public.users WHERE id = auth.uid();
$$;

-- ── users ──────────────────────────────────────────────────────────────────

ALTER TABLE public.users ENABLE ROW LEVEL SECURITY;

CREATE POLICY "users: select own profile"
  ON public.users FOR SELECT
  USING (id = auth.uid());

CREATE POLICY "users: update own profile"
  ON public.users FOR UPDATE
  USING (id = auth.uid());

CREATE POLICY "users: admin select all"
  ON public.users FOR SELECT
  USING (public.current_user_role() = 'admin');

-- ── projects ───────────────────────────────────────────────────────────────

ALTER TABLE public.projects ENABLE ROW LEVEL SECURITY;

CREATE POLICY "projects: select own"
  ON public.projects FOR SELECT
  USING (user_id = auth.uid() OR public.current_user_role() = 'admin');

CREATE POLICY "projects: insert own"
  ON public.projects FOR INSERT
  WITH CHECK (user_id = auth.uid());

CREATE POLICY "projects: update own"
  ON public.projects FOR UPDATE
  USING (user_id = auth.uid() OR public.current_user_role() = 'admin');

CREATE POLICY "projects: delete own"
  ON public.projects FOR DELETE
  USING (user_id = auth.uid() OR public.current_user_role() = 'admin');

-- ── calculations ───────────────────────────────────────────────────────────

ALTER TABLE public.calculations ENABLE ROW LEVEL SECURITY;

-- Acceso a cálculos del proyecto propio
CREATE POLICY "calculations: select via project"
  ON public.calculations FOR SELECT
  USING (
    EXISTS (
      SELECT 1 FROM public.projects p
      WHERE p.id = project_id
        AND (p.user_id = auth.uid() OR public.current_user_role() = 'admin')
    )
  );

CREATE POLICY "calculations: insert via project"
  ON public.calculations FOR INSERT
  WITH CHECK (
    created_by = auth.uid()
    AND EXISTS (
      SELECT 1 FROM public.projects p
      WHERE p.id = project_id AND p.user_id = auth.uid()
    )
  );

CREATE POLICY "calculations: update via project"
  ON public.calculations FOR UPDATE
  USING (
    EXISTS (
      SELECT 1 FROM public.projects p
      WHERE p.id = project_id
        AND (p.user_id = auth.uid() OR public.current_user_role() = 'admin')
    )
  );

-- ── materials ──────────────────────────────────────────────────────────────

ALTER TABLE public.materials ENABLE ROW LEVEL SECURITY;

CREATE POLICY "materials: select via project"
  ON public.materials FOR SELECT
  USING (
    EXISTS (
      SELECT 1 FROM public.projects p
      WHERE p.id = project_id
        AND (p.user_id = auth.uid() OR public.current_user_role() = 'admin')
    )
  );

CREATE POLICY "materials: insert via project"
  ON public.materials FOR INSERT
  WITH CHECK (
    EXISTS (
      SELECT 1 FROM public.projects p
      WHERE p.id = project_id AND p.user_id = auth.uid()
    )
  );

CREATE POLICY "materials: update via project"
  ON public.materials FOR UPDATE
  USING (
    EXISTS (
      SELECT 1 FROM public.projects p
      WHERE p.id = project_id
        AND (p.user_id = auth.uid() OR public.current_user_role() = 'admin')
    )
  );

CREATE POLICY "materials: delete via project"
  ON public.materials FOR DELETE
  USING (
    EXISTS (
      SELECT 1 FROM public.projects p
      WHERE p.id = project_id AND p.user_id = auth.uid()
    )
  );

-- ── daily_logs ─────────────────────────────────────────────────────────────

ALTER TABLE public.daily_logs ENABLE ROW LEVEL SECURITY;

CREATE POLICY "daily_logs: select via project"
  ON public.daily_logs FOR SELECT
  USING (
    EXISTS (
      SELECT 1 FROM public.projects p
      WHERE p.id = project_id
        AND (p.user_id = auth.uid() OR public.current_user_role() = 'admin')
    )
  );

CREATE POLICY "daily_logs: insert via project"
  ON public.daily_logs FOR INSERT
  WITH CHECK (
    created_by = auth.uid()
    AND EXISTS (
      SELECT 1 FROM public.projects p
      WHERE p.id = project_id AND p.user_id = auth.uid()
    )
  );

CREATE POLICY "daily_logs: update own"
  ON public.daily_logs FOR UPDATE
  USING (created_by = auth.uid() OR public.current_user_role() = 'admin');

-- ── documents ──────────────────────────────────────────────────────────────

ALTER TABLE public.documents ENABLE ROW LEVEL SECURITY;

CREATE POLICY "documents: select via project"
  ON public.documents FOR SELECT
  USING (
    EXISTS (
      SELECT 1 FROM public.projects p
      WHERE p.id = project_id
        AND (p.user_id = auth.uid() OR public.current_user_role() = 'admin')
    )
  );

CREATE POLICY "documents: insert via project"
  ON public.documents FOR INSERT
  WITH CHECK (
    created_by = auth.uid()
    AND EXISTS (
      SELECT 1 FROM public.projects p
      WHERE p.id = project_id AND p.user_id = auth.uid()
    )
  );

-- Solo admin puede firmar documentos (agents.md regla 2 — SOLO HUMANO)
CREATE POLICY "documents: update signing — admin only"
  ON public.documents FOR UPDATE
  USING (public.current_user_role() = 'admin');

-- ── rebt_embeddings ────────────────────────────────────────────────────────
-- Solo lectura para todos los usuarios autenticados.
-- La carga de embeddings se realiza con service_role (seed scripts).

ALTER TABLE public.rebt_embeddings ENABLE ROW LEVEL SECURITY;

CREATE POLICY "rebt_embeddings: authenticated read"
  ON public.rebt_embeddings FOR SELECT
  USING (auth.role() = 'authenticated');


-- ---------------------------------------------------------------------------
-- 5. UTILITY FUNCTION — búsqueda semántica REBT
-- ---------------------------------------------------------------------------
-- Busca los k fragmentos normativos más cercanos al embedding de consulta.
-- Uso desde el backend: SELECT * FROM match_rebt_chunks($1::vector, 5);

CREATE OR REPLACE FUNCTION public.match_rebt_chunks(
  query_embedding vector(1536),
  match_count      INT DEFAULT 5,
  itc_filter       TEXT DEFAULT NULL   -- filtrar por ITC-BT específica (opcional)
)
RETURNS TABLE (
  id          UUID,
  itc_code    TEXT,
  section     TEXT,
  content     TEXT,
  metadata    JSONB,
  similarity  FLOAT
)
LANGUAGE plpgsql STABLE SECURITY DEFINER
AS $$
BEGIN
  RETURN QUERY
  SELECT
    e.id,
    e.itc_code,
    e.section,
    e.content,
    e.metadata,
    1 - (e.embedding <=> query_embedding) AS similarity
  FROM public.rebt_embeddings e
  WHERE (itc_filter IS NULL OR e.itc_code = itc_filter)
  ORDER BY e.embedding <=> query_embedding
  LIMIT match_count;
END;
$$;

COMMENT ON FUNCTION public.match_rebt_chunks IS
  'Búsqueda semántica ANN sobre los ITC-BT del REBT. Devuelve los k fragmentos más similares.';
