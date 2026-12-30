-- ============================================================================
-- 001_initial_schema.sql
-- Adopción y Rescate de Mascotas - Catamarca
-- Esquema escalable (provinces -> localities), RBAC (admin/shelter) y RLS
-- ============================================================================

-- 1. TABLAS GEOGRÁFICAS ESCALABLES (Santa María -> Catamarca -> Argentina)
-- ----------------------------------------------------------------------------

CREATE TABLE public.provinces (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  name text NOT NULL UNIQUE,
  slug text NOT NULL UNIQUE,
  country_code text NOT NULL DEFAULT 'AR',
  active boolean NOT NULL DEFAULT false,
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE public.localities (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  province_id uuid NOT NULL REFERENCES public.provinces(id) ON DELETE RESTRICT,
  name text NOT NULL,
  slug text NOT NULL,
  center_lat double precision NOT NULL,
  center_lng double precision NOT NULL,
  active boolean NOT NULL DEFAULT false,
  created_at timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT localities_province_name_unique UNIQUE (province_id, name),
  CONSTRAINT localities_province_slug_unique UNIQUE (province_id, slug)
);

-- 2. TABLAS DE NEGOCIO, ROLES Y SEGURIDAD
-- ----------------------------------------------------------------------------

CREATE TABLE public.shelters (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  locality_id uuid NOT NULL REFERENCES public.localities(id) ON DELETE RESTRICT,
  name text NOT NULL,
  whatsapp_number text NOT NULL,
  active boolean NOT NULL DEFAULT true,
  last_assigned_at timestamptz,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE public.profiles (
  id uuid PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
  role text NOT NULL CHECK (role IN ('admin', 'shelter')),
  shelter_id uuid REFERENCES public.shelters(id) ON DELETE SET NULL,
  created_at timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT profiles_role_shelter_consistency CHECK (
    (role = 'admin' AND shelter_id IS NULL)
    OR (role = 'shelter' AND shelter_id IS NOT NULL)
  )
);

CREATE TABLE public.pets (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  locality_id uuid NOT NULL REFERENCES public.localities(id) ON DELETE RESTRICT,
  shelter_id uuid REFERENCES public.shelters(id) ON DELETE SET NULL,
  name text NOT NULL CHECK (char_length(trim(name)) BETWEEN 1 AND 80),
  species text NOT NULL CHECK (species IN ('dog', 'cat')),
  size text NOT NULL CHECK (size IN ('small', 'medium', 'large')),
  age_label text NOT NULL CHECK (char_length(trim(age_label)) BETWEEN 1 AND 60),
  neighborhood text NOT NULL CHECK (char_length(trim(neighborhood)) BETWEEN 1 AND 100),
  description text NOT NULL CHECK (char_length(trim(description)) BETWEEN 10 AND 1000),
  image_path text,
  whatsapp_number text NOT NULL,
  whatsapp_consent boolean NOT NULL CHECK (whatsapp_consent = true),
  status text NOT NULL DEFAULT 'pending' CHECK (
    status IN ('pending', 'approved', 'rejected', 'adopted', 'flagged', 'expired')
  ),
  magic_token_hash text UNIQUE,
  approved_at timestamptz,
  expires_at timestamptz,
  adopted_at timestamptz,
  image_cleaned_at timestamptz,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE public.reports (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  pet_id uuid NOT NULL REFERENCES public.pets(id) ON DELETE CASCADE,
  reason text NOT NULL CHECK (
    reason IN ('already_adopted', 'wrong_phone', 'inappropriate', 'other')
  ),
  ip_hash text NOT NULL,
  resolved boolean NOT NULL DEFAULT false,
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE public.rate_limits (
  id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  ip_hash text NOT NULL,
  action text NOT NULL CHECK (action IN ('create_pet', 'report_pet', 'contact_pet')),
  created_at timestamptz NOT NULL DEFAULT now()
);

-- 3. ÍNDICES DE RENDIMIENTO Y REGLAS ÚNICAS
-- ----------------------------------------------------------------------------

CREATE INDEX idx_localities_province_active
  ON public.localities (province_id, active)
  WHERE active = true;

CREATE INDEX idx_pets_public_catalog
  ON public.pets (locality_id, approved_at DESC)
  WHERE status = 'approved';

CREATE INDEX idx_pets_shelter_featured
  ON public.pets (locality_id, shelter_id)
  WHERE status = 'approved' AND shelter_id IS NOT NULL;

CREATE INDEX idx_pets_filters
  ON public.pets (locality_id, species, size)
  WHERE status = 'approved';

CREATE INDEX idx_pets_expiration
  ON public.pets (expires_at)
  WHERE status = 'approved';

CREATE INDEX idx_pets_storage_cleanup
  ON public.pets (status, expires_at, adopted_at)
  WHERE image_path IS NOT NULL;

CREATE INDEX idx_pets_magic_token_hash
  ON public.pets (magic_token_hash)
  WHERE magic_token_hash IS NOT NULL;

-- Un mismo hash de IP no puede reportar 2 veces una misma publicación activa
CREATE UNIQUE INDEX idx_reports_unique_active_ip
  ON public.reports (pet_id, ip_hash)
  WHERE resolved = false;

CREATE INDEX idx_shelters_round_robin
  ON public.shelters (locality_id, last_assigned_at ASC NULLS FIRST)
  WHERE active = true;

CREATE INDEX idx_rate_limits_lookup
  ON public.rate_limits (ip_hash, action, created_at DESC);

-- 4. TRIGGERS DE CONSISTENCIA
-- ----------------------------------------------------------------------------

CREATE OR REPLACE FUNCTION public.set_updated_at()
RETURNS trigger
LANGUAGE plpgsql
AS $$
BEGIN
  NEW.updated_at = now();
  RETURN NEW;
END;
$$;

CREATE TRIGGER trg_shelters_updated_at
  BEFORE UPDATE ON public.shelters
  FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

CREATE TRIGGER trg_pets_updated_at
  BEFORE UPDATE ON public.pets
  FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

-- 5. FUNCIONES AUXILIARES DE ROLES (RBAC)
-- ----------------------------------------------------------------------------

CREATE OR REPLACE FUNCTION public.is_admin()
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT EXISTS (
    SELECT 1
    FROM public.profiles
    WHERE id = auth.uid() AND role = 'admin'
  );
$$;

CREATE OR REPLACE FUNCTION public.current_user_shelter_id()
RETURNS uuid
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT shelter_id
  FROM public.profiles
  WHERE id = auth.uid() AND role = 'shelter'
  LIMIT 1;
$$;

-- 6. VISTA PÚBLICA SEGURA (SIN WHATSAPP NI MAGIC_TOKEN_HASH)
-- ----------------------------------------------------------------------------

CREATE OR REPLACE VIEW public.public_pets AS
SELECT
  p.id,
  p.locality_id,
  l.name AS locality_name,
  l.slug AS locality_slug,
  pr.id AS province_id,
  pr.name AS province_name,
  pr.slug AS province_slug,
  p.shelter_id,
  s.name AS shelter_name,
  (p.shelter_id IS NOT NULL) AS is_verified_shelter,
  p.name,
  p.species,
  p.size,
  p.age_label,
  p.neighborhood,
  p.description,
  p.image_path,
  p.approved_at,
  p.expires_at,
  p.created_at
FROM public.pets p
INNER JOIN public.localities l ON l.id = p.locality_id AND l.active = true
INNER JOIN public.provinces pr ON pr.id = l.province_id AND pr.active = true
LEFT JOIN public.shelters s ON s.id = p.shelter_id AND s.active = true
WHERE p.status = 'approved';

REVOKE ALL ON public.public_pets FROM PUBLIC;
GRANT SELECT ON public.public_pets TO anon, authenticated;

-- 7. POLÍTICAS RLS (ROW LEVEL SECURITY)
-- ----------------------------------------------------------------------------

ALTER TABLE public.provinces ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.localities ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.shelters ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.profiles ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.pets ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.reports ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.rate_limits ENABLE ROW LEVEL SECURITY;

-- Defensa en profundidad: revocar permisos directos de anon sobre tablas sensibles
REVOKE ALL ON public.pets FROM anon;
REVOKE ALL ON public.reports FROM anon;
REVOKE ALL ON public.rate_limits FROM anon;
REVOKE ALL ON public.profiles FROM anon;
REVOKE ALL ON public.shelters FROM anon;

-- provinces: público lee solo provincias activas; admin gestiona todo
CREATE POLICY "provinces_public_select_active"
  ON public.provinces FOR SELECT
  TO anon, authenticated
  USING (active = true);

CREATE POLICY "provinces_admin_all"
  ON public.provinces FOR ALL
  TO authenticated
  USING (public.is_admin())
  WITH CHECK (public.is_admin());

-- localities: público lee solo localidades activas; admin gestiona todo
CREATE POLICY "localities_public_select_active"
  ON public.localities FOR SELECT
  TO anon, authenticated
  USING (active = true);

CREATE POLICY "localities_admin_all"
  ON public.localities FOR ALL
  TO authenticated
  USING (public.is_admin())
  WITH CHECK (public.is_admin());

-- profiles: cada cuenta lee su propio perfil; admin gestiona todos
CREATE POLICY "profiles_select_own"
  ON public.profiles FOR SELECT
  TO authenticated
  USING (id = auth.uid());

CREATE POLICY "profiles_admin_all"
  ON public.profiles FOR ALL
  TO authenticated
  USING (public.is_admin())
  WITH CHECK (public.is_admin());

-- shelters: protectora lee su propio registro; admin gestiona todos
CREATE POLICY "shelters_select_own"
  ON public.shelters FOR SELECT
  TO authenticated
  USING (id = public.current_user_shelter_id());

CREATE POLICY "shelters_admin_all"
  ON public.shelters FOR ALL
  TO authenticated
  USING (public.is_admin())
  WITH CHECK (public.is_admin());

-- pets: CERO acceso directo para anon (lee vía public_pets, escribe vía /api/pets)
CREATE POLICY "pets_shelter_select_own"
  ON public.pets FOR SELECT
  TO authenticated
  USING (shelter_id = public.current_user_shelter_id());

CREATE POLICY "pets_shelter_insert_pending"
  ON public.pets FOR INSERT
  TO authenticated
  WITH CHECK (
    shelter_id = public.current_user_shelter_id()
    AND status = 'pending'
    AND approved_at IS NULL
    AND expires_at IS NULL
  );

-- La protectora solo puede pasar sus propias mascotas a 'adopted' o 'pending'
CREATE POLICY "pets_shelter_update_own"
  ON public.pets FOR UPDATE
  TO authenticated
  USING (
    shelter_id = public.current_user_shelter_id()
    AND status IN ('pending', 'approved', 'expired')
  )
  WITH CHECK (
    shelter_id = public.current_user_shelter_id()
    AND status IN ('pending', 'adopted')
  );

CREATE POLICY "pets_admin_all"
  ON public.pets FOR ALL
  TO authenticated
  USING (public.is_admin())
  WITH CHECK (public.is_admin());

-- reports: solo admin (el envío público pasa por /api/reports con service_role)
CREATE POLICY "reports_admin_all"
  ON public.reports FOR ALL
  TO authenticated
  USING (public.is_admin())
  WITH CHECK (public.is_admin());

-- rate_limits: sin políticas públicas (uso exclusivo del backend con service_role)

-- 8. STORAGE BUCKET PARA IMÁGENES WEBP (LÍMITE 5 MB)
-- ----------------------------------------------------------------------------

INSERT INTO storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
VALUES (
  'pet-images',
  'pet-images',
  true,
  5242880,
  ARRAY['image/webp']
)
ON CONFLICT (id) DO NOTHING;

CREATE POLICY "pet_images_public_read"
  ON storage.objects FOR SELECT
  TO anon, authenticated
  USING (bucket_id = 'pet-images');

CREATE POLICY "pet_images_admin_manage"
  ON storage.objects FOR ALL
  TO authenticated
  USING (bucket_id = 'pet-images' AND public.is_admin())
  WITH CHECK (bucket_id = 'pet-images' AND public.is_admin());

-- 9. DATOS INICIALES (CATAMARCA + PILOTO SANTA MARÍA + CAPITAL PREPARADA)
-- ----------------------------------------------------------------------------

INSERT INTO public.provinces (name, slug, country_code, active)
VALUES ('Catamarca', 'catamarca', 'AR', true)
ON CONFLICT (slug) DO NOTHING;

INSERT INTO public.localities (province_id, name, slug, center_lat, center_lng, active)
SELECT p.id, v.name, v.slug, v.center_lat, v.center_lng, v.active
FROM public.provinces p
CROSS JOIN (
  VALUES
    ('Santa María', 'santa-maria', -26.6952, -66.0468, true),
    ('San Fernando del Valle de Catamarca', 'catamarca-capital', -28.4696, -65.7795, false)
) AS v(name, slug, center_lat, center_lng, active)
WHERE p.slug = 'catamarca'
ON CONFLICT (province_id, slug) DO NOTHING;
