export type Json =
  | string
  | number
  | boolean
  | null
  | { [key: string]: Json | undefined }
  | Json[]

export type Database = {
  // Allows to automatically instantiate createClient with right options
  // instead of createClient<Database, { PostgrestVersion: 'XX' }>(URL, KEY)
  __InternalSupabase: {
    PostgrestVersion: "17.1"
  }
  public: {
    Tables: {
      admins: {
        Row: {
          created_at: string
          id: string
          user_id: string
        }
        ComputedFields: never
        Insert: {
          created_at?: string
          id?: string
          user_id: string
        }
        Update: {
          created_at?: string
          id?: string
          user_id?: string
        }
        Relationships: []
      }
      match_goals: {
        Row: {
          created_at: string
          id: string
          match_id: string
          minute: number
          player_id: string
          side: string
        }
        ComputedFields: never
        Insert: {
          created_at?: string
          id?: string
          match_id: string
          minute: number
          player_id: string
          side: string
        }
        Update: {
          created_at?: string
          id?: string
          match_id?: string
          minute?: number
          player_id?: string
          side?: string
        }
        Relationships: [
          {
            foreignKeyName: "match_goals_match_id_fkey"
            columns: ["match_id"]
            isOneToOne: false
            referencedRelation: "matches"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "match_goals_player_id_fkey"
            columns: ["player_id"]
            isOneToOne: false
            referencedRelation: "profiles"
            referencedColumns: ["id"]
          },
        ]
      }
      matches: {
        Row: {
          capacity: number
          created_at: string | null
          created_by: string
          elapsed_seconds: number
          ends_at: string
          finished_at: string | null
          format: string
          id: string
          organizer_id: string | null
          paused_at: string | null
          payment_method: string
          pitch_id: string
          price_millimes: number
          resumed_at: string | null
          score_a: number
          score_b: number
          started_at: string | null
          starts_at: string
          status: string
          title_ar: string | null
          title_fr: string
          updated_at: string | null
          waitlist_capacity: number
        }
        ComputedFields: never
        Insert: {
          capacity: number
          created_at?: string | null
          created_by: string
          elapsed_seconds?: number
          ends_at: string
          finished_at?: string | null
          format: string
          id?: string
          organizer_id?: string | null
          paused_at?: string | null
          payment_method?: string
          pitch_id: string
          price_millimes?: number
          resumed_at?: string | null
          score_a?: number
          score_b?: number
          started_at?: string | null
          starts_at: string
          status?: string
          title_ar?: string | null
          title_fr: string
          updated_at?: string | null
          waitlist_capacity?: number
        }
        Update: {
          capacity?: number
          created_at?: string | null
          created_by?: string
          elapsed_seconds?: number
          ends_at?: string
          finished_at?: string | null
          format?: string
          id?: string
          organizer_id?: string | null
          paused_at?: string | null
          payment_method?: string
          pitch_id?: string
          price_millimes?: number
          resumed_at?: string | null
          score_a?: number
          score_b?: number
          started_at?: string | null
          starts_at?: string
          status?: string
          title_ar?: string | null
          title_fr?: string
          updated_at?: string | null
          waitlist_capacity?: number
        }
        Relationships: [
          {
            foreignKeyName: "matches_created_by_fkey"
            columns: ["created_by"]
            isOneToOne: false
            referencedRelation: "profiles"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "matches_organizer_id_fkey"
            columns: ["organizer_id"]
            isOneToOne: false
            referencedRelation: "profiles"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "matches_pitch_id_fkey"
            columns: ["pitch_id"]
            isOneToOne: false
            referencedRelation: "pitches"
            referencedColumns: ["id"]
          },
        ]
      }
      pitches: {
        Row: {
          created_at: string | null
          id: string
          is_homologated: boolean | null
          name_ar: string | null
          name_fr: string
          updated_at: string | null
          venue_id: string
        }
        ComputedFields: never
        Insert: {
          created_at?: string | null
          id?: string
          is_homologated?: boolean | null
          name_ar?: string | null
          name_fr: string
          updated_at?: string | null
          venue_id: string
        }
        Update: {
          created_at?: string | null
          id?: string
          is_homologated?: boolean | null
          name_ar?: string | null
          name_fr?: string
          updated_at?: string | null
          venue_id?: string
        }
        Relationships: [
          {
            foreignKeyName: "pitches_venue_id_fkey"
            columns: ["venue_id"]
            isOneToOne: false
            referencedRelation: "venues"
            referencedColumns: ["id"]
          },
        ]
      }
      profiles: {
        Row: {
          avatar_path: string | null
          created_at: string | null
          full_name: string | null
          id: string
          is_active: boolean
          is_admin: boolean
          is_coach: boolean
          is_organizer: boolean
          is_player: boolean
          matches_played: number
          position: string | null
          skill_level: string | null
          total_goals: number
          updated_at: string | null
        }
        ComputedFields: never
        Insert: {
          avatar_path?: string | null
          created_at?: string | null
          full_name?: string | null
          id: string
          is_active?: boolean
          is_admin?: boolean
          is_coach?: boolean
          is_organizer?: boolean
          is_player?: boolean
          matches_played?: number
          position?: string | null
          skill_level?: string | null
          total_goals?: number
          updated_at?: string | null
        }
        Update: {
          avatar_path?: string | null
          created_at?: string | null
          full_name?: string | null
          id?: string
          is_active?: boolean
          is_admin?: boolean
          is_coach?: boolean
          is_organizer?: boolean
          is_player?: boolean
          matches_played?: number
          position?: string | null
          skill_level?: string | null
          total_goals?: number
          updated_at?: string | null
        }
        Relationships: []
      }
      reservations: {
        Row: {
          created_at: string | null
          id: string
          match_id: string
          player_id: string
          price_millimes: number
          reference: string
          status: string
          updated_at: string | null
        }
        ComputedFields: never
        Insert: {
          created_at?: string | null
          id?: string
          match_id: string
          player_id: string
          price_millimes: number
          reference: string
          status?: string
          updated_at?: string | null
        }
        Update: {
          created_at?: string | null
          id?: string
          match_id?: string
          player_id?: string
          price_millimes?: number
          reference?: string
          status?: string
          updated_at?: string | null
        }
        Relationships: [
          {
            foreignKeyName: "reservations_match_id_fkey"
            columns: ["match_id"]
            isOneToOne: false
            referencedRelation: "matches"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "reservations_player_id_fkey"
            columns: ["player_id"]
            isOneToOne: false
            referencedRelation: "profiles"
            referencedColumns: ["id"]
          },
        ]
      }
      venues: {
        Row: {
          address_ar: string | null
          address_fr: string | null
          created_at: string | null
          delegation_code: string | null
          governorate_code: string | null
          id: string
          name_ar: string | null
          name_fr: string
          updated_at: string | null
        }
        ComputedFields: never
        Insert: {
          address_ar?: string | null
          address_fr?: string | null
          created_at?: string | null
          delegation_code?: string | null
          governorate_code?: string | null
          id?: string
          name_ar?: string | null
          name_fr: string
          updated_at?: string | null
        }
        Update: {
          address_ar?: string | null
          address_fr?: string | null
          created_at?: string | null
          delegation_code?: string | null
          governorate_code?: string | null
          id?: string
          name_ar?: string | null
          name_fr?: string
          updated_at?: string | null
        }
        Relationships: []
      }
    }
    Views: {
      [_ in never]: never
    }
    Functions: {
      add_match_goal: {
        Args: {
          p_match_id: string
          p_minute: number
          p_player_id: string
          p_side: string
        }
        Returns: string
      }
      cancel_match_reservation: {
        Args: { p_reservation_id: string }
        Returns: {
          created_at: string | null
          id: string
          match_id: string
          player_id: string
          price_millimes: number
          reference: string
          status: string
          updated_at: string | null
        }
        SetofOptions: {
          from: "*"
          to: "reservations"
          isOneToOne: true
          isSetofReturn: false
        }
      }
      create_match_reservation: {
        Args: { p_match_id: string }
        Returns: {
          created_at: string | null
          id: string
          match_id: string
          player_id: string
          price_millimes: number
          reference: string
          status: string
          updated_at: string | null
        }
        SetofOptions: {
          from: "*"
          to: "reservations"
          isOneToOne: true
          isSetofReturn: false
        }
      }
      delete_match_goal: { Args: { p_goal_id: string }; Returns: undefined }
      finish_match: { Args: { p_match_id: string }; Returns: undefined }
      get_match_organizers: {
        Args: { p_match_ids: string[] }
        Returns: {
          match_id: string
          organizer_name: string
        }[]
      }
      get_match_participants: {
        Args: { p_match_id: string }
        Returns: {
          avatar_path: string
          full_name: string
          id: string
        }[]
      }
      get_match_reservation_counts: {
        Args: { p_match_ids: string[] }
        Returns: {
          confirmed_count: number
          match_id: string
          waitlisted_count: number
        }[]
      }
      get_my_played_matches_count: {
        Args: Record<PropertyKey, never>
        Returns: number
      }
      get_my_player_reliability: {
        Args: Record<PropertyKey, never>
        Returns: {
          present_count: number
          absent_count: number
          evaluated_matches: number
          reliability_score: number | null
        }[]
      }
      organizer_owns_match: { Args: { p_match_id: string }; Returns: boolean }
      pause_match: { Args: { p_match_id: string }; Returns: undefined }
      resume_match: { Args: { p_match_id: string }; Returns: undefined }
      start_match: { Args: { p_match_id: string }; Returns: undefined }
      validate_match_player_qr: {
        Args: { p_match_id: string; p_player_id: string }
        Returns: {
          is_valid: boolean
          player_name: string
        }[]
      }
    }
    Enums: {
      [_ in never]: never
    }
    CompositeTypes: {
      [_ in never]: never
    }
  }
}

type DatabaseWithoutInternals = Omit<Database, "__InternalSupabase">

type DefaultSchema = DatabaseWithoutInternals[Extract<keyof Database, "public">]

export type Tables<
  DefaultSchemaTableNameOrOptions extends
    | keyof (DefaultSchema["Tables"] & DefaultSchema["Views"])
    | { schema: keyof DatabaseWithoutInternals },
  TableName extends (DefaultSchemaTableNameOrOptions extends {
    schema: keyof DatabaseWithoutInternals
  }
    ? keyof (DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Tables"] &
        DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Views"])
    : never) = never,
> = DefaultSchemaTableNameOrOptions extends {
  schema: keyof DatabaseWithoutInternals
}
  ? (DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Tables"] &
      DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Views"])[TableName] extends {
      Row: infer R
    }
    ? R
    : never
  : DefaultSchemaTableNameOrOptions extends keyof (DefaultSchema["Tables"] &
        DefaultSchema["Views"])
    ? (DefaultSchema["Tables"] &
        DefaultSchema["Views"])[DefaultSchemaTableNameOrOptions] extends {
        Row: infer R
      }
      ? R
      : never
    : never

export type TablesInsert<
  DefaultSchemaTableNameOrOptions extends
    | keyof DefaultSchema["Tables"]
    | { schema: keyof DatabaseWithoutInternals },
  TableName extends (DefaultSchemaTableNameOrOptions extends {
    schema: keyof DatabaseWithoutInternals
  }
    ? keyof DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Tables"]
    : never) = never,
> = DefaultSchemaTableNameOrOptions extends {
  schema: keyof DatabaseWithoutInternals
}
  ? DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Tables"][TableName] extends {
      Insert: infer I
    }
    ? I
    : never
  : DefaultSchemaTableNameOrOptions extends keyof DefaultSchema["Tables"]
    ? DefaultSchema["Tables"][DefaultSchemaTableNameOrOptions] extends {
        Insert: infer I
      }
      ? I
      : never
    : never

export type TablesUpdate<
  DefaultSchemaTableNameOrOptions extends
    | keyof DefaultSchema["Tables"]
    | { schema: keyof DatabaseWithoutInternals },
  TableName extends (DefaultSchemaTableNameOrOptions extends {
    schema: keyof DatabaseWithoutInternals
  }
    ? keyof DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Tables"]
    : never) = never,
> = DefaultSchemaTableNameOrOptions extends {
  schema: keyof DatabaseWithoutInternals
}
  ? DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Tables"][TableName] extends {
      Update: infer U
    }
    ? U
    : never
  : DefaultSchemaTableNameOrOptions extends keyof DefaultSchema["Tables"]
    ? DefaultSchema["Tables"][DefaultSchemaTableNameOrOptions] extends {
        Update: infer U
      }
      ? U
      : never
    : never

export type Enums<
  DefaultSchemaEnumNameOrOptions extends
    | keyof DefaultSchema["Enums"]
    | { schema: keyof DatabaseWithoutInternals },
  EnumName extends (DefaultSchemaEnumNameOrOptions extends {
    schema: keyof DatabaseWithoutInternals
  }
    ? keyof DatabaseWithoutInternals[DefaultSchemaEnumNameOrOptions["schema"]]["Enums"]
    : never) = never,
> = DefaultSchemaEnumNameOrOptions extends {
  schema: keyof DatabaseWithoutInternals
}
  ? DatabaseWithoutInternals[DefaultSchemaEnumNameOrOptions["schema"]]["Enums"][EnumName]
  : DefaultSchemaEnumNameOrOptions extends keyof DefaultSchema["Enums"]
    ? DefaultSchema["Enums"][DefaultSchemaEnumNameOrOptions]
    : never

export type CompositeTypes<
  PublicCompositeTypeNameOrOptions extends
    | keyof DefaultSchema["CompositeTypes"]
    | { schema: keyof DatabaseWithoutInternals },
  CompositeTypeName extends (PublicCompositeTypeNameOrOptions extends {
    schema: keyof DatabaseWithoutInternals
  }
    ? keyof DatabaseWithoutInternals[PublicCompositeTypeNameOrOptions["schema"]]["CompositeTypes"]
    : never) = never,
> = PublicCompositeTypeNameOrOptions extends {
  schema: keyof DatabaseWithoutInternals
}
  ? DatabaseWithoutInternals[PublicCompositeTypeNameOrOptions["schema"]]["CompositeTypes"][CompositeTypeName]
  : PublicCompositeTypeNameOrOptions extends keyof DefaultSchema["CompositeTypes"]
    ? DefaultSchema["CompositeTypes"][PublicCompositeTypeNameOrOptions]
    : never

export const Constants = {
  public: {
    Enums: {},
  },
} as const
