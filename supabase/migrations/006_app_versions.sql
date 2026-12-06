-- Migration: versiones publicadas de la app y bucket de instaladores
-- Description: el CI registra cada release en app_versions y sube el APK y el
-- instalador de Windows al bucket releases; la app consulta la última fila al
-- abrir y ofrece actualizar.

CREATE TABLE IF NOT EXISTS app_versions (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  version TEXT NOT NULL,
  build_number INTEGER NOT NULL UNIQUE,
  notes TEXT,
  apk_url TEXT,
  apk_sha256 TEXT,
  apk_size BIGINT,
  setup_url TEXT,
  setup_sha256 TEXT,
  setup_size BIGINT,
  -- Una build instalada por debajo de este número no puede saltear el update.
  min_build_number INTEGER,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- Cualquiera puede leer qué versión hay; solo el CI (service_role, que saltea
-- RLS) puede escribir. A diferencia del resto de las tablas, sin policy de
-- escritura: con la anon key alguien podría apuntar la app a otro instalador.
ALTER TABLE app_versions ENABLE ROW LEVEL SECURITY;
CREATE POLICY "Read app_versions" ON app_versions FOR SELECT USING (true);
REVOKE INSERT, UPDATE, DELETE ON app_versions FROM anon, authenticated;

-- Bucket público sin policies sobre storage.objects: se descarga por URL, pero
-- no se puede listar ni subir sin la service key. La URL de cada binario solo
-- figura en app_versions.
INSERT INTO storage.buckets (id, name, public, file_size_limit)
VALUES ('releases', 'releases', true, 52428800)
ON CONFLICT (id) DO NOTHING;
