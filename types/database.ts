// Alineado manualmente con supabase/migrations/001_initial_schema.sql.
// Si cambia el esquema, actualizar este archivo en la misma HU.

export type Species = "dog" | "cat";
export type PetSize = "small" | "medium" | "large";
export type PetStatus =
  | "pending"
  | "approved"
  | "rejected"
  | "adopted"
  | "flagged"
  | "expired";
export type ReportReason =
  | "already_adopted"
  | "wrong_phone"
  | "inappropriate"
  | "other";
export type RateLimitAction = "create_pet" | "report_pet" | "contact_pet";
export type UserRole = "admin" | "shelter";

type ProvinceRow = {
  id: string;
  name: string;
  slug: string;
  country_code: string;
  active: boolean;
  created_at: string;
};

type LocalityRow = {
  id: string;
  province_id: string;
  name: string;
  slug: string;
  center_lat: number;
  center_lng: number;
  active: boolean;
  created_at: string;
};

type ShelterRow = {
  id: string;
  locality_id: string;
  name: string;
  whatsapp_number: string;
  active: boolean;
  last_assigned_at: string | null;
  created_at: string;
  updated_at: string;
};

type ProfileRow = {
  id: string;
  role: UserRole;
  shelter_id: string | null;
  created_at: string;
};

type PetRow = {
  id: string;
  locality_id: string;
  shelter_id: string | null;
  name: string;
  species: Species;
  size: PetSize;
  age_label: string;
  neighborhood: string;
  description: string;
  image_path: string | null;
  whatsapp_number: string;
  whatsapp_consent: boolean;
  status: PetStatus;
  magic_token_hash: string | null;
  approved_at: string | null;
  expires_at: string | null;
  adopted_at: string | null;
  image_cleaned_at: string | null;
  created_at: string;
  updated_at: string;
};

type ReportRow = {
  id: string;
  pet_id: string;
  reason: ReportReason;
  ip_hash: string;
  resolved: boolean;
  created_at: string;
};

type RateLimitRow = {
  id: number;
  ip_hash: string;
  action: RateLimitAction;
  created_at: string;
};

// Columnas expuestas por public.public_pets: nunca incluye whatsapp_number ni magic_token_hash.
export type PublicPetRow = {
  id: string;
  locality_id: string;
  locality_name: string;
  locality_slug: string;
  province_id: string;
  province_name: string;
  province_slug: string;
  shelter_id: string | null;
  shelter_name: string | null;
  is_verified_shelter: boolean;
  name: string;
  species: Species;
  size: PetSize;
  age_label: string;
  neighborhood: string;
  description: string;
  image_path: string | null;
  approved_at: string | null;
  expires_at: string | null;
  created_at: string;
};

type LocalityProvinceFk = {
  foreignKeyName: "localities_province_id_fkey";
  columns: ["province_id"];
  isOneToOne: false;
  referencedRelation: "provinces";
  referencedColumns: ["id"];
};

type ShelterLocalityFk = {
  foreignKeyName: "shelters_locality_id_fkey";
  columns: ["locality_id"];
  isOneToOne: false;
  referencedRelation: "localities";
  referencedColumns: ["id"];
};

type ProfileShelterFk = {
  foreignKeyName: "profiles_shelter_id_fkey";
  columns: ["shelter_id"];
  isOneToOne: false;
  referencedRelation: "shelters";
  referencedColumns: ["id"];
};

type PetLocalityFk = {
  foreignKeyName: "pets_locality_id_fkey";
  columns: ["locality_id"];
  isOneToOne: false;
  referencedRelation: "localities";
  referencedColumns: ["id"];
};

type PetShelterFk = {
  foreignKeyName: "pets_shelter_id_fkey";
  columns: ["shelter_id"];
  isOneToOne: false;
  referencedRelation: "shelters";
  referencedColumns: ["id"];
};

type ReportPetFk = {
  foreignKeyName: "reports_pet_id_fkey";
  columns: ["pet_id"];
  isOneToOne: false;
  referencedRelation: "pets";
  referencedColumns: ["id"];
};

export type Database = {
  public: {
    Tables: {
      provinces: {
        Row: ProvinceRow;
        Insert: Pick<ProvinceRow, "name" | "slug"> &
          Partial<Omit<ProvinceRow, "name" | "slug">>;
        Update: Partial<ProvinceRow>;
        Relationships: [];
      };
      localities: {
        Row: LocalityRow;
        Insert: Pick<
          LocalityRow,
          "province_id" | "name" | "slug" | "center_lat" | "center_lng"
        > &
          Partial<
            Omit<
              LocalityRow,
              "province_id" | "name" | "slug" | "center_lat" | "center_lng"
            >
          >;
        Update: Partial<LocalityRow>;
        Relationships: [LocalityProvinceFk];
      };
      shelters: {
        Row: ShelterRow;
        Insert: Pick<ShelterRow, "locality_id" | "name" | "whatsapp_number"> &
          Partial<Omit<ShelterRow, "locality_id" | "name" | "whatsapp_number">>;
        Update: Partial<ShelterRow>;
        Relationships: [ShelterLocalityFk];
      };
      profiles: {
        Row: ProfileRow;
        Insert: Pick<ProfileRow, "id" | "role"> &
          Partial<Omit<ProfileRow, "id" | "role">>;
        Update: Partial<ProfileRow>;
        Relationships: [ProfileShelterFk];
      };
      pets: {
        Row: PetRow;
        Insert: Pick<
          PetRow,
          | "locality_id"
          | "name"
          | "species"
          | "size"
          | "age_label"
          | "neighborhood"
          | "description"
          | "whatsapp_number"
          | "whatsapp_consent"
        > &
          Partial<
            Omit<
              PetRow,
              | "locality_id"
              | "name"
              | "species"
              | "size"
              | "age_label"
              | "neighborhood"
              | "description"
              | "whatsapp_number"
              | "whatsapp_consent"
            >
          >;
        Update: Partial<PetRow>;
        Relationships: [PetLocalityFk, PetShelterFk];
      };
      reports: {
        Row: ReportRow;
        Insert: Pick<ReportRow, "pet_id" | "reason" | "ip_hash"> &
          Partial<Omit<ReportRow, "pet_id" | "reason" | "ip_hash">>;
        Update: Partial<ReportRow>;
        Relationships: [ReportPetFk];
      };
      rate_limits: {
        Row: RateLimitRow;
        // id es GENERATED ALWAYS: no se puede insertar ni actualizar.
        Insert: Pick<RateLimitRow, "ip_hash" | "action"> &
          Partial<Pick<RateLimitRow, "created_at">>;
        Update: Partial<Omit<RateLimitRow, "id">>;
        Relationships: [];
      };
    };
    Views: {
      public_pets: {
        Row: PublicPetRow;
        Relationships: [];
      };
    };
    Functions: {
      is_admin: {
        Args: Record<PropertyKey, never>;
        Returns: boolean;
      };
      current_user_shelter_id: {
        Args: Record<PropertyKey, never>;
        Returns: string | null;
      };
    };
  };
};
