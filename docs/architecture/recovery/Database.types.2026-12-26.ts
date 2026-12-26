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
    PostgrestVersion: "14.18"
  }
  abla_private: {
    Tables: {
      attendance_record_events: {
        Row: {
          actor_user_id: string
          attendance_record_id: string
          event_type: string
          id: string
          new_state: Json | null
          occurred_at: string
          previous_state: Json | null
          reason: string | null
        }
        ComputedFields: never
        Insert: {
          actor_user_id: string
          attendance_record_id: string
          event_type: string
          id?: string
          new_state?: Json | null
          occurred_at?: string
          previous_state?: Json | null
          reason?: string | null
        }
        Update: {
          actor_user_id?: string
          attendance_record_id?: string
          event_type?: string
          id?: string
          new_state?: Json | null
          occurred_at?: string
          previous_state?: Json | null
          reason?: string | null
        }
        Relationships: [
          {
            foreignKeyName: "attendance_record_events_attendance_record_id_fkey"
            columns: ["attendance_record_id"]
            isOneToOne: false
            referencedRelation: "attendance_records"
            referencedColumns: ["id"]
          },
        ]
      }
      attendance_records: {
        Row: {
          arrival_at: string | null
          arrival_manual_reason: string | null
          arrival_method: string | null
          arrival_recorded_by: string | null
          arrival_station_id: string | null
          attendance_status: string
          calendar_day_id: string
          classroom_class_name: string | null
          classroom_confirmed_at: string | null
          classroom_confirmed_by: string | null
          classroom_notes: string | null
          classroom_status: string | null
          created_at: string
          created_by: string
          departure_at: string | null
          departure_method: string | null
          departure_recorded_by: string | null
          departure_station_id: string | null
          early_departure: boolean
          early_departure_reason: string | null
          id: string
          record_reference: string
          student_id: string
          teacher_notes: string | null
          updated_at: string
        }
        ComputedFields: never
        Insert: {
          arrival_at?: string | null
          arrival_manual_reason?: string | null
          arrival_method?: string | null
          arrival_recorded_by?: string | null
          arrival_station_id?: string | null
          attendance_status: string
          calendar_day_id: string
          classroom_class_name?: string | null
          classroom_confirmed_at?: string | null
          classroom_confirmed_by?: string | null
          classroom_notes?: string | null
          classroom_status?: string | null
          created_at?: string
          created_by: string
          departure_at?: string | null
          departure_method?: string | null
          departure_recorded_by?: string | null
          departure_station_id?: string | null
          early_departure?: boolean
          early_departure_reason?: string | null
          id?: string
          record_reference?: string
          student_id: string
          teacher_notes?: string | null
          updated_at?: string
        }
        Update: {
          arrival_at?: string | null
          arrival_manual_reason?: string | null
          arrival_method?: string | null
          arrival_recorded_by?: string | null
          arrival_station_id?: string | null
          attendance_status?: string
          calendar_day_id?: string
          classroom_class_name?: string | null
          classroom_confirmed_at?: string | null
          classroom_confirmed_by?: string | null
          classroom_notes?: string | null
          classroom_status?: string | null
          created_at?: string
          created_by?: string
          departure_at?: string | null
          departure_method?: string | null
          departure_recorded_by?: string | null
          departure_station_id?: string | null
          early_departure?: boolean
          early_departure_reason?: string | null
          id?: string
          record_reference?: string
          student_id?: string
          teacher_notes?: string | null
          updated_at?: string
        }
        Relationships: [
          {
            foreignKeyName: "attendance_records_arrival_station_id_fkey"
            columns: ["arrival_station_id"]
            isOneToOne: false
            referencedRelation: "attendance_stations"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "attendance_records_departure_station_id_fkey"
            columns: ["departure_station_id"]
            isOneToOne: false
            referencedRelation: "attendance_stations"
            referencedColumns: ["id"]
          },
        ]
      }
      attendance_settings: {
        Row: {
          late_after_minutes: number
          school_day_end_time: string | null
          school_day_start_time: string | null
          setting_id: boolean
          updated_at: string
          updated_by: string
        }
        ComputedFields: never
        Insert: {
          late_after_minutes: number
          school_day_end_time?: string | null
          school_day_start_time?: string | null
          setting_id?: boolean
          updated_at?: string
          updated_by: string
        }
        Update: {
          late_after_minutes?: number
          school_day_end_time?: string | null
          school_day_start_time?: string | null
          setting_id?: boolean
          updated_at?: string
          updated_by?: string
        }
        Relationships: []
      }
      attendance_station_operators: {
        Row: {
          assigned_at: string
          assigned_by: string
          id: string
          revocation_reason: string | null
          revoked_at: string | null
          revoked_by: string | null
          staff_user_id: string
          station_id: string
        }
        ComputedFields: never
        Insert: {
          assigned_at?: string
          assigned_by: string
          id?: string
          revocation_reason?: string | null
          revoked_at?: string | null
          revoked_by?: string | null
          staff_user_id: string
          station_id: string
        }
        Update: {
          assigned_at?: string
          assigned_by?: string
          id?: string
          revocation_reason?: string | null
          revoked_at?: string | null
          revoked_by?: string | null
          staff_user_id?: string
          station_id?: string
        }
        Relationships: [
          {
            foreignKeyName: "attendance_station_operators_station_id_fkey"
            columns: ["station_id"]
            isOneToOne: false
            referencedRelation: "attendance_stations"
            referencedColumns: ["id"]
          },
        ]
      }
      attendance_stations: {
        Row: {
          assigned_staff_user_id: string
          created_at: string
          created_by: string
          deactivated_at: string | null
          id: string
          is_active: boolean
          station_name: string
        }
        ComputedFields: never
        Insert: {
          assigned_staff_user_id: string
          created_at?: string
          created_by: string
          deactivated_at?: string | null
          id?: string
          is_active?: boolean
          station_name: string
        }
        Update: {
          assigned_staff_user_id?: string
          created_at?: string
          created_by?: string
          deactivated_at?: string | null
          id?: string
          is_active?: boolean
          station_name?: string
        }
        Relationships: []
      }
      class_master: {
        Row: {
          class_level: string
          class_name: string
          created_at: string
          display_order: number
          id: string
          is_active: boolean
        }
        ComputedFields: never
        Insert: {
          class_level: string
          class_name: string
          created_at?: string
          display_order: number
          id?: string
          is_active?: boolean
        }
        Update: {
          class_level?: string
          class_name?: string
          created_at?: string
          display_order?: number
          id?: string
          is_active?: boolean
        }
        Relationships: []
      }
      class_teacher_assignments: {
        Row: {
          assigned_at: string
          assigned_by: string
          assignment_status: string
          class_name: string
          effective_from: string
          effective_to: string | null
          id: string
          revocation_reason: string | null
          revoked_at: string | null
          revoked_by: string | null
          staff_user_id: string
        }
        ComputedFields: never
        Insert: {
          assigned_at?: string
          assigned_by: string
          assignment_status?: string
          class_name: string
          effective_from: string
          effective_to?: string | null
          id?: string
          revocation_reason?: string | null
          revoked_at?: string | null
          revoked_by?: string | null
          staff_user_id: string
        }
        Update: {
          assigned_at?: string
          assigned_by?: string
          assignment_status?: string
          class_name?: string
          effective_from?: string
          effective_to?: string | null
          id?: string
          revocation_reason?: string | null
          revoked_at?: string | null
          revoked_by?: string | null
          staff_user_id?: string
        }
        Relationships: []
      }
      student_qr_credential_events: {
        Row: {
          actor_user_id: string | null
          created_at: string
          credential_id: string
          event_id: string
          event_type: string
          reason: string
          student_id: string
        }
        ComputedFields: never
        Insert: {
          actor_user_id?: string | null
          created_at?: string
          credential_id: string
          event_id?: string
          event_type: string
          reason: string
          student_id: string
        }
        Update: {
          actor_user_id?: string | null
          created_at?: string
          credential_id?: string
          event_id?: string
          event_type?: string
          reason?: string
          student_id?: string
        }
        Relationships: []
      }
      student_qr_credentials: {
        Row: {
          created_at: string
          created_by: string | null
          encrypted_token: string | null
          encryption_key_version: number
          encryption_nonce: string | null
          id: string
          revocation_reason: string | null
          revoked_at: string | null
          revoked_by: string | null
          student_id: string
          token_hash: string
          vault_secret_id: string | null
        }
        ComputedFields: never
        Insert: {
          created_at?: string
          created_by?: string | null
          encrypted_token?: string | null
          encryption_key_version?: number
          encryption_nonce?: string | null
          id?: string
          revocation_reason?: string | null
          revoked_at?: string | null
          revoked_by?: string | null
          student_id: string
          token_hash: string
          vault_secret_id?: string | null
        }
        Update: {
          created_at?: string
          created_by?: string | null
          encrypted_token?: string | null
          encryption_key_version?: number
          encryption_nonce?: string | null
          id?: string
          revocation_reason?: string | null
          revoked_at?: string | null
          revoked_by?: string | null
          student_id?: string
          token_hash?: string
          vault_secret_id?: string | null
        }
        Relationships: []
      }
    }
    Views: {
      [_ in never]: never
    }
    Functions: {
      staff_report_card_attendance_summary_v1: {
        Args: { p_academic_term_id: string; p_student_id: string }
        Returns: {
          attendance_register_complete: boolean
          days_present: number
          days_recorded: number
          total_school_days: number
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
  public: {
    Tables: {
      academic_assessment_configs: {
        Row: {
          academic_term_id: string
          created_at: string
          created_by: string | null
          education_stage: string
          exam_raw_max: number
          exam_weight: number
          id: string
          is_active: boolean
          sba_raw_max: number
          sba_weight: number
          updated_at: string
        }
        ComputedFields: never
        Insert: {
          academic_term_id: string
          created_at?: string
          created_by?: string | null
          education_stage?: string
          exam_raw_max?: number
          exam_weight?: number
          id?: string
          is_active?: boolean
          sba_raw_max?: number
          sba_weight?: number
          updated_at?: string
        }
        Update: {
          academic_term_id?: string
          created_at?: string
          created_by?: string | null
          education_stage?: string
          exam_raw_max?: number
          exam_weight?: number
          id?: string
          is_active?: boolean
          sba_raw_max?: number
          sba_weight?: number
          updated_at?: string
        }
        Relationships: [
          {
            foreignKeyName: "academic_assessment_configs_academic_term_id_fkey"
            columns: ["academic_term_id"]
            isOneToOne: false
            referencedRelation: "academic_terms"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "academic_assessment_configs_academic_term_id_fkey"
            columns: ["academic_term_id"]
            isOneToOne: false
            referencedRelation: "tuition_income_recognition_schedule"
            referencedColumns: ["academic_term_id"]
          },
        ]
      }
      academic_class_teacher_assignments: {
        Row: {
          academic_year: string
          assigned_by: string | null
          class_id: string
          created_at: string
          ends_on: string | null
          id: string
          is_active: boolean
          is_primary: boolean
          staff_profile_id: string
          starts_on: string | null
          updated_at: string
        }
        ComputedFields: never
        Insert: {
          academic_year: string
          assigned_by?: string | null
          class_id: string
          created_at?: string
          ends_on?: string | null
          id?: string
          is_active?: boolean
          is_primary?: boolean
          staff_profile_id: string
          starts_on?: string | null
          updated_at?: string
        }
        Update: {
          academic_year?: string
          assigned_by?: string | null
          class_id?: string
          created_at?: string
          ends_on?: string | null
          id?: string
          is_active?: boolean
          is_primary?: boolean
          staff_profile_id?: string
          starts_on?: string | null
          updated_at?: string
        }
        Relationships: [
          {
            foreignKeyName: "academic_class_teacher_assignments_class_id_fkey"
            columns: ["class_id"]
            isOneToOne: false
            referencedRelation: "academic_classes"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "academic_class_teacher_assignments_staff_profile_id_fkey"
            columns: ["staff_profile_id"]
            isOneToOne: false
            referencedRelation: "staff_profiles"
            referencedColumns: ["id"]
          },
        ]
      }
      academic_classes: {
        Row: {
          class_code: string
          class_name: string
          created_at: string
          created_by: string | null
          display_order: number
          education_stage: string
          id: string
          is_active: boolean
          stage_sequence: number
          updated_at: string
        }
        ComputedFields: never
        Insert: {
          class_code: string
          class_name: string
          created_at?: string
          created_by?: string | null
          display_order: number
          education_stage: string
          id?: string
          is_active?: boolean
          stage_sequence: number
          updated_at?: string
        }
        Update: {
          class_code?: string
          class_name?: string
          created_at?: string
          created_by?: string | null
          display_order?: number
          education_stage?: string
          id?: string
          is_active?: boolean
          stage_sequence?: number
          updated_at?: string
        }
        Relationships: []
      }
      academic_report_card_details: {
        Row: {
          academic_class_id: string
          academic_term_id: string
          attendance_calculated_at: string | null
          attendance_days_recorded: number | null
          attendance_register_complete: boolean | null
          class_teacher_comment: string
          created_at: string
          created_by: string
          days_present: number | null
          id: string
          promotion_outcome: string
          student_id: string
          total_school_days: number | null
          updated_at: string
          updated_by: string
        }
        ComputedFields: never
        Insert: {
          academic_class_id: string
          academic_term_id: string
          attendance_calculated_at?: string | null
          attendance_days_recorded?: number | null
          attendance_register_complete?: boolean | null
          class_teacher_comment?: string
          created_at?: string
          created_by?: string
          days_present?: number | null
          id?: string
          promotion_outcome?: string
          student_id: string
          total_school_days?: number | null
          updated_at?: string
          updated_by?: string
        }
        Update: {
          academic_class_id?: string
          academic_term_id?: string
          attendance_calculated_at?: string | null
          attendance_days_recorded?: number | null
          attendance_register_complete?: boolean | null
          class_teacher_comment?: string
          created_at?: string
          created_by?: string
          days_present?: number | null
          id?: string
          promotion_outcome?: string
          student_id?: string
          total_school_days?: number | null
          updated_at?: string
          updated_by?: string
        }
        Relationships: [
          {
            foreignKeyName: "academic_report_card_details_academic_class_id_fkey"
            columns: ["academic_class_id"]
            isOneToOne: false
            referencedRelation: "academic_classes"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "academic_report_card_details_academic_term_id_fkey"
            columns: ["academic_term_id"]
            isOneToOne: false
            referencedRelation: "academic_terms"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "academic_report_card_details_academic_term_id_fkey"
            columns: ["academic_term_id"]
            isOneToOne: false
            referencedRelation: "tuition_income_recognition_schedule"
            referencedColumns: ["academic_term_id"]
          },
          {
            foreignKeyName: "academic_report_card_details_student_id_fkey"
            columns: ["student_id"]
            isOneToOne: false
            referencedRelation: "student_financial_balances"
            referencedColumns: ["student_id"]
          },
          {
            foreignKeyName: "academic_report_card_details_student_id_fkey"
            columns: ["student_id"]
            isOneToOne: false
            referencedRelation: "students"
            referencedColumns: ["id"]
          },
        ]
      }
      academic_subject_results: {
        Row: {
          academic_term_id: string
          approved_at: string | null
          approved_by: string | null
          class_subject_id: string
          created_at: string
          created_by: string
          exam_raw_mark: number | null
          id: string
          published_at: string | null
          status: string
          student_id: string
          subject_remark_override: string | null
          task_1_class_test: number | null
          task_2_individual_test: number | null
          task_3_group_work: number | null
          task_4_project_work: number | null
          teacher_comment: string | null
          updated_at: string
        }
        ComputedFields: never
        Insert: {
          academic_term_id: string
          approved_at?: string | null
          approved_by?: string | null
          class_subject_id: string
          created_at?: string
          created_by: string
          exam_raw_mark?: number | null
          id?: string
          published_at?: string | null
          status?: string
          student_id: string
          subject_remark_override?: string | null
          task_1_class_test?: number | null
          task_2_individual_test?: number | null
          task_3_group_work?: number | null
          task_4_project_work?: number | null
          teacher_comment?: string | null
          updated_at?: string
        }
        Update: {
          academic_term_id?: string
          approved_at?: string | null
          approved_by?: string | null
          class_subject_id?: string
          created_at?: string
          created_by?: string
          exam_raw_mark?: number | null
          id?: string
          published_at?: string | null
          status?: string
          student_id?: string
          subject_remark_override?: string | null
          task_1_class_test?: number | null
          task_2_individual_test?: number | null
          task_3_group_work?: number | null
          task_4_project_work?: number | null
          teacher_comment?: string | null
          updated_at?: string
        }
        Relationships: [
          {
            foreignKeyName: "academic_subject_results_academic_term_id_fkey"
            columns: ["academic_term_id"]
            isOneToOne: false
            referencedRelation: "academic_terms"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "academic_subject_results_academic_term_id_fkey"
            columns: ["academic_term_id"]
            isOneToOne: false
            referencedRelation: "tuition_income_recognition_schedule"
            referencedColumns: ["academic_term_id"]
          },
          {
            foreignKeyName: "academic_subject_results_class_subject_id_fkey"
            columns: ["class_subject_id"]
            isOneToOne: false
            referencedRelation: "class_subjects"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "academic_subject_results_student_id_fkey"
            columns: ["student_id"]
            isOneToOne: false
            referencedRelation: "student_financial_balances"
            referencedColumns: ["student_id"]
          },
          {
            foreignKeyName: "academic_subject_results_student_id_fkey"
            columns: ["student_id"]
            isOneToOne: false
            referencedRelation: "students"
            referencedColumns: ["id"]
          },
        ]
      }
      academic_subject_teacher_assignments: {
        Row: {
          academic_year: string
          assigned_by: string | null
          class_subject_id: string
          created_at: string
          id: string
          is_active: boolean
          staff_profile_id: string
          updated_at: string
        }
        ComputedFields: never
        Insert: {
          academic_year: string
          assigned_by?: string | null
          class_subject_id: string
          created_at?: string
          id?: string
          is_active?: boolean
          staff_profile_id: string
          updated_at?: string
        }
        Update: {
          academic_year?: string
          assigned_by?: string | null
          class_subject_id?: string
          created_at?: string
          id?: string
          is_active?: boolean
          staff_profile_id?: string
          updated_at?: string
        }
        Relationships: [
          {
            foreignKeyName: "academic_subject_teacher_assignments_class_subject_id_fkey"
            columns: ["class_subject_id"]
            isOneToOne: false
            referencedRelation: "class_subjects"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "academic_subject_teacher_assignments_staff_profile_id_fkey"
            columns: ["staff_profile_id"]
            isOneToOne: false
            referencedRelation: "staff_profiles"
            referencedColumns: ["id"]
          },
        ]
      }
      academic_terms: {
        Row: {
          academic_year: string
          created_at: string
          created_by: string | null
          end_date: string
          id: string
          is_active: boolean
          is_current: boolean
          sequence_number: number
          start_date: string
          term_name: string
          updated_at: string
        }
        ComputedFields: never
        Insert: {
          academic_year: string
          created_at?: string
          created_by?: string | null
          end_date: string
          id?: string
          is_active?: boolean
          is_current?: boolean
          sequence_number: number
          start_date: string
          term_name: string
          updated_at?: string
        }
        Update: {
          academic_year?: string
          created_at?: string
          created_by?: string | null
          end_date?: string
          id?: string
          is_active?: boolean
          is_current?: boolean
          sequence_number?: number
          start_date?: string
          term_name?: string
          updated_at?: string
        }
        Relationships: []
      }
      accounting_event_queue: {
        Row: {
          attempts: number
          available_at: string
          created_at: string
          event_data: NonNullable<Json>
          event_type: string
          id: string
          journal_entry_id: string | null
          last_error: string | null
          locked_at: string | null
          locked_by: string | null
          processed_at: string | null
          source_record_id: string
          source_schema: string
          source_table: string
          status: string
        }
        ComputedFields: never
        Insert: {
          attempts?: number
          available_at?: string
          created_at?: string
          event_data?: NonNullable<Json>
          event_type: string
          id?: string
          journal_entry_id?: string | null
          last_error?: string | null
          locked_at?: string | null
          locked_by?: string | null
          processed_at?: string | null
          source_record_id: string
          source_schema?: string
          source_table: string
          status?: string
        }
        Update: {
          attempts?: number
          available_at?: string
          created_at?: string
          event_data?: NonNullable<Json>
          event_type?: string
          id?: string
          journal_entry_id?: string | null
          last_error?: string | null
          locked_at?: string | null
          locked_by?: string | null
          processed_at?: string | null
          source_record_id?: string
          source_schema?: string
          source_table?: string
          status?: string
        }
        Relationships: [
          {
            foreignKeyName: "accounting_event_queue_journal_entry_id_fkey"
            columns: ["journal_entry_id"]
            isOneToOne: false
            referencedRelation: "balance_sheet_account_activity"
            referencedColumns: ["journal_entry_id"]
          },
          {
            foreignKeyName: "accounting_event_queue_journal_entry_id_fkey"
            columns: ["journal_entry_id"]
            isOneToOne: false
            referencedRelation: "bank_reconciliation_statement_activity"
            referencedColumns: ["journal_entry_id"]
          },
          {
            foreignKeyName: "accounting_event_queue_journal_entry_id_fkey"
            columns: ["journal_entry_id"]
            isOneToOne: false
            referencedRelation: "bank_reconciliation_unmatched_cashbook"
            referencedColumns: ["journal_entry_id"]
          },
          {
            foreignKeyName: "accounting_event_queue_journal_entry_id_fkey"
            columns: ["journal_entry_id"]
            isOneToOne: false
            referencedRelation: "cashbook_account_activity"
            referencedColumns: ["journal_entry_id"]
          },
          {
            foreignKeyName: "accounting_event_queue_journal_entry_id_fkey"
            columns: ["journal_entry_id"]
            isOneToOne: false
            referencedRelation: "cashbook_running_balances"
            referencedColumns: ["journal_entry_id"]
          },
          {
            foreignKeyName: "accounting_event_queue_journal_entry_id_fkey"
            columns: ["journal_entry_id"]
            isOneToOne: false
            referencedRelation: "general_ledger_account_activity"
            referencedColumns: ["journal_entry_id"]
          },
          {
            foreignKeyName: "accounting_event_queue_journal_entry_id_fkey"
            columns: ["journal_entry_id"]
            isOneToOne: false
            referencedRelation: "income_statement_account_activity"
            referencedColumns: ["journal_entry_id"]
          },
          {
            foreignKeyName: "accounting_event_queue_journal_entry_id_fkey"
            columns: ["journal_entry_id"]
            isOneToOne: false
            referencedRelation: "journal_entries"
            referencedColumns: ["id"]
          },
        ]
      }
      accounting_periods: {
        Row: {
          academic_term_id: string | null
          accounting_year_id: string
          created_at: string
          created_by: string
          end_date: string
          id: string
          is_current: boolean
          period_code: string
          period_name: string
          start_date: string
          status: string
          updated_at: string
        }
        ComputedFields: never
        Insert: {
          academic_term_id?: string | null
          accounting_year_id: string
          created_at?: string
          created_by: string
          end_date: string
          id?: string
          is_current?: boolean
          period_code: string
          period_name: string
          start_date: string
          status?: string
          updated_at?: string
        }
        Update: {
          academic_term_id?: string | null
          accounting_year_id?: string
          created_at?: string
          created_by?: string
          end_date?: string
          id?: string
          is_current?: boolean
          period_code?: string
          period_name?: string
          start_date?: string
          status?: string
          updated_at?: string
        }
        Relationships: [
          {
            foreignKeyName: "accounting_periods_academic_term_id_fkey"
            columns: ["academic_term_id"]
            isOneToOne: false
            referencedRelation: "academic_terms"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "accounting_periods_academic_term_id_fkey"
            columns: ["academic_term_id"]
            isOneToOne: false
            referencedRelation: "tuition_income_recognition_schedule"
            referencedColumns: ["academic_term_id"]
          },
          {
            foreignKeyName: "accounting_periods_accounting_year_id_fkey"
            columns: ["accounting_year_id"]
            isOneToOne: false
            referencedRelation: "accounting_years"
            referencedColumns: ["id"]
          },
        ]
      }
      accounting_source_exclusions: {
        Row: {
          approved_by: string
          created_at: string
          created_by: string
          exclusion_reason: string
          id: string
          source_record_id: string
          source_schema: string
          source_table: string
        }
        ComputedFields: never
        Insert: {
          approved_by: string
          created_at?: string
          created_by: string
          exclusion_reason: string
          id?: string
          source_record_id: string
          source_schema?: string
          source_table: string
        }
        Update: {
          approved_by?: string
          created_at?: string
          created_by?: string
          exclusion_reason?: string
          id?: string
          source_record_id?: string
          source_schema?: string
          source_table?: string
        }
        Relationships: []
      }
      accounting_years: {
        Row: {
          closed_at: string | null
          closed_by: string | null
          created_at: string
          created_by: string
          end_date: string
          id: string
          is_current: boolean
          locked_at: string | null
          locked_by: string | null
          start_date: string
          status: string
          updated_at: string
          year_code: string
          year_name: string
        }
        ComputedFields: never
        Insert: {
          closed_at?: string | null
          closed_by?: string | null
          created_at?: string
          created_by: string
          end_date: string
          id?: string
          is_current?: boolean
          locked_at?: string | null
          locked_by?: string | null
          start_date: string
          status?: string
          updated_at?: string
          year_code: string
          year_name: string
        }
        Update: {
          closed_at?: string | null
          closed_by?: string | null
          created_at?: string
          created_by?: string
          end_date?: string
          id?: string
          is_current?: boolean
          locked_at?: string | null
          locked_by?: string | null
          start_date?: string
          status?: string
          updated_at?: string
          year_code?: string
          year_name?: string
        }
        Relationships: []
      }
      announcement_notification_attempts: {
        Row: {
          attempt_number: number
          attempted_at: string
          completed_at: string | null
          delivery_id: string
          error_message: string | null
          id: string
          provider_message_id: string | null
          provider_response_code: string | null
          status: string
        }
        ComputedFields: never
        Insert: {
          attempt_number: number
          attempted_at?: string
          completed_at?: string | null
          delivery_id: string
          error_message?: string | null
          id?: string
          provider_message_id?: string | null
          provider_response_code?: string | null
          status: string
        }
        Update: {
          attempt_number?: number
          attempted_at?: string
          completed_at?: string | null
          delivery_id?: string
          error_message?: string | null
          id?: string
          provider_message_id?: string | null
          provider_response_code?: string | null
          status?: string
        }
        Relationships: [
          {
            foreignKeyName: "announcement_notification_attempts_delivery_id_fkey"
            columns: ["delivery_id"]
            isOneToOne: false
            referencedRelation: "announcement_notification_deliveries"
            referencedColumns: ["id"]
          },
        ]
      }
      announcement_notification_deliveries: {
        Row: {
          announcement_id: string
          channel: string
          created_at: string
          created_by: string | null
          delivered_at: string | null
          error_message: string | null
          guardian_id: string
          id: string
          provider: string
          provider_message_id: string | null
          status: string
          submitted_at: string | null
        }
        ComputedFields: never
        Insert: {
          announcement_id: string
          channel: string
          created_at?: string
          created_by?: string | null
          delivered_at?: string | null
          error_message?: string | null
          guardian_id: string
          id?: string
          provider: string
          provider_message_id?: string | null
          status?: string
          submitted_at?: string | null
        }
        Update: {
          announcement_id?: string
          channel?: string
          created_at?: string
          created_by?: string | null
          delivered_at?: string | null
          error_message?: string | null
          guardian_id?: string
          id?: string
          provider?: string
          provider_message_id?: string | null
          status?: string
          submitted_at?: string | null
        }
        Relationships: [
          {
            foreignKeyName: "announcement_notification_deliveries_announcement_id_fkey"
            columns: ["announcement_id"]
            isOneToOne: false
            referencedRelation: "school_announcements"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "announcement_notification_deliveries_guardian_id_fkey"
            columns: ["guardian_id"]
            isOneToOne: false
            referencedRelation: "family_financial_balances"
            referencedColumns: ["guardian_id"]
          },
          {
            foreignKeyName: "announcement_notification_deliveries_guardian_id_fkey"
            columns: ["guardian_id"]
            isOneToOne: false
            referencedRelation: "guardians"
            referencedColumns: ["id"]
          },
        ]
      }
      announcement_recipients: {
        Row: {
          announcement_id: string
          guardian_id: string
        }
        ComputedFields: never
        Insert: {
          announcement_id: string
          guardian_id: string
        }
        Update: {
          announcement_id?: string
          guardian_id?: string
        }
        Relationships: [
          {
            foreignKeyName: "announcement_recipients_announcement_id_fkey"
            columns: ["announcement_id"]
            isOneToOne: false
            referencedRelation: "school_announcements"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "announcement_recipients_guardian_id_fkey"
            columns: ["guardian_id"]
            isOneToOne: false
            referencedRelation: "family_financial_balances"
            referencedColumns: ["guardian_id"]
          },
          {
            foreignKeyName: "announcement_recipients_guardian_id_fkey"
            columns: ["guardian_id"]
            isOneToOne: false
            referencedRelation: "guardians"
            referencedColumns: ["id"]
          },
        ]
      }
      audit_logs: {
        Row: {
          action: string
          actor_id: string | null
          created_at: string
          details: Json | null
          id: string
          record_id: string | null
          table_name: string
        }
        ComputedFields: never
        Insert: {
          action: string
          actor_id?: string | null
          created_at?: string
          details?: Json | null
          id?: string
          record_id?: string | null
          table_name: string
        }
        Update: {
          action?: string
          actor_id?: string | null
          created_at?: string
          details?: Json | null
          id?: string
          record_id?: string | null
          table_name?: string
        }
        Relationships: []
      }
      bank_reconciliation_matches: {
        Row: {
          id: string
          journal_line_id: string
          match_method: string
          matched_at: string
          matched_by: string
          notes: string | null
          statement_transaction_id: string
        }
        ComputedFields: never
        Insert: {
          id?: string
          journal_line_id: string
          match_method?: string
          matched_at?: string
          matched_by: string
          notes?: string | null
          statement_transaction_id: string
        }
        Update: {
          id?: string
          journal_line_id?: string
          match_method?: string
          matched_at?: string
          matched_by?: string
          notes?: string | null
          statement_transaction_id?: string
        }
        Relationships: [
          {
            foreignKeyName: "bank_reconciliation_matches_journal_line_id_fkey"
            columns: ["journal_line_id"]
            isOneToOne: true
            referencedRelation: "balance_sheet_account_activity"
            referencedColumns: ["journal_line_id"]
          },
          {
            foreignKeyName: "bank_reconciliation_matches_journal_line_id_fkey"
            columns: ["journal_line_id"]
            isOneToOne: true
            referencedRelation: "bank_reconciliation_statement_activity"
            referencedColumns: ["journal_line_id"]
          },
          {
            foreignKeyName: "bank_reconciliation_matches_journal_line_id_fkey"
            columns: ["journal_line_id"]
            isOneToOne: true
            referencedRelation: "bank_reconciliation_unmatched_cashbook"
            referencedColumns: ["journal_line_id"]
          },
          {
            foreignKeyName: "bank_reconciliation_matches_journal_line_id_fkey"
            columns: ["journal_line_id"]
            isOneToOne: true
            referencedRelation: "cashbook_account_activity"
            referencedColumns: ["journal_line_id"]
          },
          {
            foreignKeyName: "bank_reconciliation_matches_journal_line_id_fkey"
            columns: ["journal_line_id"]
            isOneToOne: true
            referencedRelation: "cashbook_running_balances"
            referencedColumns: ["journal_line_id"]
          },
          {
            foreignKeyName: "bank_reconciliation_matches_journal_line_id_fkey"
            columns: ["journal_line_id"]
            isOneToOne: true
            referencedRelation: "general_ledger_account_activity"
            referencedColumns: ["journal_line_id"]
          },
          {
            foreignKeyName: "bank_reconciliation_matches_journal_line_id_fkey"
            columns: ["journal_line_id"]
            isOneToOne: true
            referencedRelation: "income_statement_account_activity"
            referencedColumns: ["journal_line_id"]
          },
          {
            foreignKeyName: "bank_reconciliation_matches_journal_line_id_fkey"
            columns: ["journal_line_id"]
            isOneToOne: true
            referencedRelation: "journal_lines"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "bank_reconciliation_matches_statement_transaction_id_fkey"
            columns: ["statement_transaction_id"]
            isOneToOne: true
            referencedRelation: "bank_reconciliation_statement_activity"
            referencedColumns: ["statement_transaction_id"]
          },
          {
            foreignKeyName: "bank_reconciliation_matches_statement_transaction_id_fkey"
            columns: ["statement_transaction_id"]
            isOneToOne: true
            referencedRelation: "bank_statement_transactions"
            referencedColumns: ["id"]
          },
        ]
      }
      bank_statement_imports: {
        Row: {
          account_id: string
          closing_balance: number
          currency: string
          id: string
          imported_at: string
          imported_by: string
          opening_balance: number
          source_file_hash: string | null
          source_file_name: string
          statement_end_date: string
          statement_reference: string | null
          statement_start_date: string
        }
        ComputedFields: never
        Insert: {
          account_id: string
          closing_balance: number
          currency?: string
          id?: string
          imported_at?: string
          imported_by: string
          opening_balance: number
          source_file_hash?: string | null
          source_file_name: string
          statement_end_date: string
          statement_reference?: string | null
          statement_start_date: string
        }
        Update: {
          account_id?: string
          closing_balance?: number
          currency?: string
          id?: string
          imported_at?: string
          imported_by?: string
          opening_balance?: number
          source_file_hash?: string | null
          source_file_name?: string
          statement_end_date?: string
          statement_reference?: string | null
          statement_start_date?: string
        }
        Relationships: [
          {
            foreignKeyName: "bank_statement_imports_account_id_fkey"
            columns: ["account_id"]
            isOneToOne: false
            referencedRelation: "balance_sheet_account_activity"
            referencedColumns: ["account_id"]
          },
          {
            foreignKeyName: "bank_statement_imports_account_id_fkey"
            columns: ["account_id"]
            isOneToOne: false
            referencedRelation: "balance_sheet_account_summary"
            referencedColumns: ["account_id"]
          },
          {
            foreignKeyName: "bank_statement_imports_account_id_fkey"
            columns: ["account_id"]
            isOneToOne: false
            referencedRelation: "bank_reconciliation_unmatched_cashbook"
            referencedColumns: ["account_id"]
          },
          {
            foreignKeyName: "bank_statement_imports_account_id_fkey"
            columns: ["account_id"]
            isOneToOne: false
            referencedRelation: "cashbook_account_activity"
            referencedColumns: ["account_id"]
          },
          {
            foreignKeyName: "bank_statement_imports_account_id_fkey"
            columns: ["account_id"]
            isOneToOne: false
            referencedRelation: "cashbook_running_balances"
            referencedColumns: ["account_id"]
          },
          {
            foreignKeyName: "bank_statement_imports_account_id_fkey"
            columns: ["account_id"]
            isOneToOne: false
            referencedRelation: "chart_of_accounts"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "bank_statement_imports_account_id_fkey"
            columns: ["account_id"]
            isOneToOne: false
            referencedRelation: "general_ledger_account_activity"
            referencedColumns: ["account_id"]
          },
          {
            foreignKeyName: "bank_statement_imports_account_id_fkey"
            columns: ["account_id"]
            isOneToOne: false
            referencedRelation: "general_ledger_trial_balance"
            referencedColumns: ["account_id"]
          },
          {
            foreignKeyName: "bank_statement_imports_account_id_fkey"
            columns: ["account_id"]
            isOneToOne: false
            referencedRelation: "income_statement_account_activity"
            referencedColumns: ["account_id"]
          },
          {
            foreignKeyName: "bank_statement_imports_account_id_fkey"
            columns: ["account_id"]
            isOneToOne: false
            referencedRelation: "income_statement_summary"
            referencedColumns: ["account_id"]
          },
        ]
      }
      bank_statement_transactions: {
        Row: {
          description: string
          id: string
          imported_at: string
          line_number: number
          raw_statement_data: Json | null
          running_balance: number | null
          statement_credit: number
          statement_debit: number
          statement_import_id: string
          transaction_date: string
          transaction_reference: string | null
          value_date: string | null
        }
        ComputedFields: never
        Insert: {
          description: string
          id?: string
          imported_at?: string
          line_number: number
          raw_statement_data?: Json | null
          running_balance?: number | null
          statement_credit?: number
          statement_debit?: number
          statement_import_id: string
          transaction_date: string
          transaction_reference?: string | null
          value_date?: string | null
        }
        Update: {
          description?: string
          id?: string
          imported_at?: string
          line_number?: number
          raw_statement_data?: Json | null
          running_balance?: number | null
          statement_credit?: number
          statement_debit?: number
          statement_import_id?: string
          transaction_date?: string
          transaction_reference?: string | null
          value_date?: string | null
        }
        Relationships: [
          {
            foreignKeyName: "bank_statement_transactions_statement_import_id_fkey"
            columns: ["statement_import_id"]
            isOneToOne: false
            referencedRelation: "bank_reconciliation_statement_activity"
            referencedColumns: ["statement_import_id"]
          },
          {
            foreignKeyName: "bank_statement_transactions_statement_import_id_fkey"
            columns: ["statement_import_id"]
            isOneToOne: false
            referencedRelation: "bank_reconciliation_statement_summary"
            referencedColumns: ["statement_import_id"]
          },
          {
            foreignKeyName: "bank_statement_transactions_statement_import_id_fkey"
            columns: ["statement_import_id"]
            isOneToOne: false
            referencedRelation: "bank_statement_imports"
            referencedColumns: ["id"]
          },
        ]
      }
      chart_of_accounts: {
        Row: {
          account_code: string
          account_name: string
          account_subtype: string
          account_type: string
          created_at: string
          created_by: string
          description: string | null
          id: string
          is_active: boolean
          is_posting_account: boolean
          is_system_account: boolean
          normal_balance: string
          parent_account_id: string | null
          updated_at: string
        }
        ComputedFields: never
        Insert: {
          account_code: string
          account_name: string
          account_subtype: string
          account_type: string
          created_at?: string
          created_by: string
          description?: string | null
          id?: string
          is_active?: boolean
          is_posting_account?: boolean
          is_system_account?: boolean
          normal_balance: string
          parent_account_id?: string | null
          updated_at?: string
        }
        Update: {
          account_code?: string
          account_name?: string
          account_subtype?: string
          account_type?: string
          created_at?: string
          created_by?: string
          description?: string | null
          id?: string
          is_active?: boolean
          is_posting_account?: boolean
          is_system_account?: boolean
          normal_balance?: string
          parent_account_id?: string | null
          updated_at?: string
        }
        Relationships: [
          {
            foreignKeyName: "chart_of_accounts_parent_account_id_fkey"
            columns: ["parent_account_id"]
            isOneToOne: false
            referencedRelation: "balance_sheet_account_activity"
            referencedColumns: ["account_id"]
          },
          {
            foreignKeyName: "chart_of_accounts_parent_account_id_fkey"
            columns: ["parent_account_id"]
            isOneToOne: false
            referencedRelation: "balance_sheet_account_summary"
            referencedColumns: ["account_id"]
          },
          {
            foreignKeyName: "chart_of_accounts_parent_account_id_fkey"
            columns: ["parent_account_id"]
            isOneToOne: false
            referencedRelation: "bank_reconciliation_unmatched_cashbook"
            referencedColumns: ["account_id"]
          },
          {
            foreignKeyName: "chart_of_accounts_parent_account_id_fkey"
            columns: ["parent_account_id"]
            isOneToOne: false
            referencedRelation: "cashbook_account_activity"
            referencedColumns: ["account_id"]
          },
          {
            foreignKeyName: "chart_of_accounts_parent_account_id_fkey"
            columns: ["parent_account_id"]
            isOneToOne: false
            referencedRelation: "cashbook_running_balances"
            referencedColumns: ["account_id"]
          },
          {
            foreignKeyName: "chart_of_accounts_parent_account_id_fkey"
            columns: ["parent_account_id"]
            isOneToOne: false
            referencedRelation: "chart_of_accounts"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "chart_of_accounts_parent_account_id_fkey"
            columns: ["parent_account_id"]
            isOneToOne: false
            referencedRelation: "general_ledger_account_activity"
            referencedColumns: ["account_id"]
          },
          {
            foreignKeyName: "chart_of_accounts_parent_account_id_fkey"
            columns: ["parent_account_id"]
            isOneToOne: false
            referencedRelation: "general_ledger_trial_balance"
            referencedColumns: ["account_id"]
          },
          {
            foreignKeyName: "chart_of_accounts_parent_account_id_fkey"
            columns: ["parent_account_id"]
            isOneToOne: false
            referencedRelation: "income_statement_account_activity"
            referencedColumns: ["account_id"]
          },
          {
            foreignKeyName: "chart_of_accounts_parent_account_id_fkey"
            columns: ["parent_account_id"]
            isOneToOne: false
            referencedRelation: "income_statement_summary"
            referencedColumns: ["account_id"]
          },
        ]
      }
      class_subjects: {
        Row: {
          academic_year: string | null
          class_id: string
          created_at: string
          created_by: string | null
          display_order: number
          id: string
          is_active: boolean
          is_compulsory: boolean
          subject_id: string
          updated_at: string
        }
        ComputedFields: never
        Insert: {
          academic_year?: string | null
          class_id: string
          created_at?: string
          created_by?: string | null
          display_order?: number
          id?: string
          is_active?: boolean
          is_compulsory?: boolean
          subject_id: string
          updated_at?: string
        }
        Update: {
          academic_year?: string | null
          class_id?: string
          created_at?: string
          created_by?: string | null
          display_order?: number
          id?: string
          is_active?: boolean
          is_compulsory?: boolean
          subject_id?: string
          updated_at?: string
        }
        Relationships: [
          {
            foreignKeyName: "class_subjects_class_id_fkey"
            columns: ["class_id"]
            isOneToOne: false
            referencedRelation: "academic_classes"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "class_subjects_subject_id_fkey"
            columns: ["subject_id"]
            isOneToOne: false
            referencedRelation: "curriculum_subjects"
            referencedColumns: ["id"]
          },
        ]
      }
      class_timetable_entries: {
        Row: {
          class_subject_id: string
          class_teacher_assignment_id: string | null
          created_at: string
          created_by: string | null
          day_of_week: number
          id: string
          lesson_ends_at: string
          lesson_note: string | null
          lesson_starts_at: string
          period_id: string
          room_label: string | null
          teacher_assignment_id: string | null
          timetable_id: string
          updated_at: string
        }
        ComputedFields: never
        Insert: {
          class_subject_id: string
          class_teacher_assignment_id?: string | null
          created_at?: string
          created_by?: string | null
          day_of_week: number
          id?: string
          lesson_ends_at: string
          lesson_note?: string | null
          lesson_starts_at: string
          period_id: string
          room_label?: string | null
          teacher_assignment_id?: string | null
          timetable_id: string
          updated_at?: string
        }
        Update: {
          class_subject_id?: string
          class_teacher_assignment_id?: string | null
          created_at?: string
          created_by?: string | null
          day_of_week?: number
          id?: string
          lesson_ends_at?: string
          lesson_note?: string | null
          lesson_starts_at?: string
          period_id?: string
          room_label?: string | null
          teacher_assignment_id?: string | null
          timetable_id?: string
          updated_at?: string
        }
        Relationships: [
          {
            foreignKeyName: "class_timetable_entries_class_subject_id_fkey"
            columns: ["class_subject_id"]
            isOneToOne: false
            referencedRelation: "class_subjects"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "class_timetable_entries_class_teacher_assignment_id_fkey"
            columns: ["class_teacher_assignment_id"]
            isOneToOne: false
            referencedRelation: "academic_class_teacher_assignments"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "class_timetable_entries_period_id_fkey"
            columns: ["period_id"]
            isOneToOne: false
            referencedRelation: "school_timetable_periods"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "class_timetable_entries_teacher_assignment_id_fkey"
            columns: ["teacher_assignment_id"]
            isOneToOne: false
            referencedRelation: "academic_subject_teacher_assignments"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "class_timetable_entries_timetable_id_fkey"
            columns: ["timetable_id"]
            isOneToOne: false
            referencedRelation: "class_timetables"
            referencedColumns: ["id"]
          },
        ]
      }
      class_timetables: {
        Row: {
          academic_term_id: string
          academic_year: string
          class_id: string
          created_at: string
          created_by: string | null
          id: string
          published_at: string | null
          published_by: string | null
          status: string
          updated_at: string
          version_name: string
          version_number: number
        }
        ComputedFields: never
        Insert: {
          academic_term_id: string
          academic_year: string
          class_id: string
          created_at?: string
          created_by?: string | null
          id?: string
          published_at?: string | null
          published_by?: string | null
          status?: string
          updated_at?: string
          version_name?: string
          version_number?: number
        }
        Update: {
          academic_term_id?: string
          academic_year?: string
          class_id?: string
          created_at?: string
          created_by?: string | null
          id?: string
          published_at?: string | null
          published_by?: string | null
          status?: string
          updated_at?: string
          version_name?: string
          version_number?: number
        }
        Relationships: [
          {
            foreignKeyName: "class_timetables_academic_term_id_fkey"
            columns: ["academic_term_id"]
            isOneToOne: false
            referencedRelation: "academic_terms"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "class_timetables_academic_term_id_fkey"
            columns: ["academic_term_id"]
            isOneToOne: false
            referencedRelation: "tuition_income_recognition_schedule"
            referencedColumns: ["academic_term_id"]
          },
          {
            foreignKeyName: "class_timetables_class_id_fkey"
            columns: ["class_id"]
            isOneToOne: false
            referencedRelation: "academic_classes"
            referencedColumns: ["id"]
          },
        ]
      }
      combined_class_timetable_classes: {
        Row: {
          class_id: string
          created_at: string
          id: string
          session_id: string
        }
        ComputedFields: never
        Insert: {
          class_id: string
          created_at?: string
          id?: string
          session_id: string
        }
        Update: {
          class_id?: string
          created_at?: string
          id?: string
          session_id?: string
        }
        Relationships: [
          {
            foreignKeyName: "combined_class_timetable_classes_class_id_fkey"
            columns: ["class_id"]
            isOneToOne: false
            referencedRelation: "academic_classes"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "combined_class_timetable_classes_session_id_fkey"
            columns: ["session_id"]
            isOneToOne: false
            referencedRelation: "combined_class_timetable_sessions"
            referencedColumns: ["id"]
          },
        ]
      }
      combined_class_timetable_sessions: {
        Row: {
          academic_term_id: string
          academic_year: string
          created_at: string
          created_by: string | null
          day_of_week: number
          id: string
          lesson_ends_at: string
          lesson_note: string | null
          lesson_starts_at: string
          period_id: string
          published_at: string | null
          published_by: string | null
          room_label: string | null
          session_title: string
          staff_profile_id: string
          status: string
          updated_at: string
        }
        ComputedFields: never
        Insert: {
          academic_term_id: string
          academic_year: string
          created_at?: string
          created_by?: string | null
          day_of_week: number
          id?: string
          lesson_ends_at: string
          lesson_note?: string | null
          lesson_starts_at: string
          period_id: string
          published_at?: string | null
          published_by?: string | null
          room_label?: string | null
          session_title: string
          staff_profile_id: string
          status?: string
          updated_at?: string
        }
        Update: {
          academic_term_id?: string
          academic_year?: string
          created_at?: string
          created_by?: string | null
          day_of_week?: number
          id?: string
          lesson_ends_at?: string
          lesson_note?: string | null
          lesson_starts_at?: string
          period_id?: string
          published_at?: string | null
          published_by?: string | null
          room_label?: string | null
          session_title?: string
          staff_profile_id?: string
          status?: string
          updated_at?: string
        }
        Relationships: [
          {
            foreignKeyName: "combined_class_timetable_sessions_academic_term_id_fkey"
            columns: ["academic_term_id"]
            isOneToOne: false
            referencedRelation: "academic_terms"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "combined_class_timetable_sessions_academic_term_id_fkey"
            columns: ["academic_term_id"]
            isOneToOne: false
            referencedRelation: "tuition_income_recognition_schedule"
            referencedColumns: ["academic_term_id"]
          },
          {
            foreignKeyName: "combined_class_timetable_sessions_period_id_fkey"
            columns: ["period_id"]
            isOneToOne: false
            referencedRelation: "school_timetable_periods"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "combined_class_timetable_sessions_staff_profile_id_fkey"
            columns: ["staff_profile_id"]
            isOneToOne: false
            referencedRelation: "staff_profiles"
            referencedColumns: ["id"]
          },
        ]
      }
      curriculum_frameworks: {
        Row: {
          created_at: string
          created_by: string | null
          effective_from: string | null
          effective_to: string | null
          framework_code: string
          framework_name: string
          id: string
          jurisdiction: string
          notes: string | null
          source_reference: string | null
          status: string
          updated_at: string
          version_label: string
        }
        ComputedFields: never
        Insert: {
          created_at?: string
          created_by?: string | null
          effective_from?: string | null
          effective_to?: string | null
          framework_code: string
          framework_name: string
          id?: string
          jurisdiction?: string
          notes?: string | null
          source_reference?: string | null
          status?: string
          updated_at?: string
          version_label: string
        }
        Update: {
          created_at?: string
          created_by?: string | null
          effective_from?: string | null
          effective_to?: string | null
          framework_code?: string
          framework_name?: string
          id?: string
          jurisdiction?: string
          notes?: string | null
          source_reference?: string | null
          status?: string
          updated_at?: string
          version_label?: string
        }
        Relationships: []
      }
      curriculum_subjects: {
        Row: {
          created_at: string
          created_by: string | null
          curriculum_status: string
          description: string | null
          framework_id: string
          id: string
          is_active: boolean
          subject_code: string
          subject_name: string
          subject_type: string
          updated_at: string
        }
        ComputedFields: never
        Insert: {
          created_at?: string
          created_by?: string | null
          curriculum_status: string
          description?: string | null
          framework_id: string
          id?: string
          is_active?: boolean
          subject_code: string
          subject_name: string
          subject_type: string
          updated_at?: string
        }
        Update: {
          created_at?: string
          created_by?: string | null
          curriculum_status?: string
          description?: string | null
          framework_id?: string
          id?: string
          is_active?: boolean
          subject_code?: string
          subject_name?: string
          subject_type?: string
          updated_at?: string
        }
        Relationships: [
          {
            foreignKeyName: "curriculum_subjects_framework_id_fkey"
            columns: ["framework_id"]
            isOneToOne: false
            referencedRelation: "curriculum_frameworks"
            referencedColumns: ["id"]
          },
        ]
      }
      fee_charge_adjustments: {
        Row: {
          amount: number
          authorised_by: string
          charge_id: string
          created_at: string
          id: string
          reason: string
        }
        ComputedFields: never
        Insert: {
          amount: number
          authorised_by: string
          charge_id: string
          created_at?: string
          id?: string
          reason: string
        }
        Update: {
          amount?: number
          authorised_by?: string
          charge_id?: string
          created_at?: string
          id?: string
          reason?: string
        }
        Relationships: [
          {
            foreignKeyName: "fee_charge_adjustments_charge_id_fkey"
            columns: ["charge_id"]
            isOneToOne: false
            referencedRelation: "fee_charge_outstanding_details"
            referencedColumns: ["charge_id"]
          },
          {
            foreignKeyName: "fee_charge_adjustments_charge_id_fkey"
            columns: ["charge_id"]
            isOneToOne: false
            referencedRelation: "fee_charges"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "fee_charge_adjustments_charge_id_fkey"
            columns: ["charge_id"]
            isOneToOne: false
            referencedRelation: "tuition_income_recognition_schedule"
            referencedColumns: ["charge_id"]
          },
        ]
      }
      fee_charge_batches: {
        Row: {
          academic_year: string
          amount: number
          batch_reference: string
          charge_category: string
          created_at: string
          created_by: string | null
          description: string
          due_date: string | null
          id: string
          target_class: string | null
          target_type: string
          term: string
        }
        ComputedFields: never
        Insert: {
          academic_year: string
          amount: number
          batch_reference: string
          charge_category: string
          created_at?: string
          created_by?: string | null
          description: string
          due_date?: string | null
          id?: string
          target_class?: string | null
          target_type: string
          term: string
        }
        Update: {
          academic_year?: string
          amount?: number
          batch_reference?: string
          charge_category?: string
          created_at?: string
          created_by?: string | null
          description?: string
          due_date?: string | null
          id?: string
          target_class?: string | null
          target_type?: string
          term?: string
        }
        Relationships: []
      }
      fee_charges: {
        Row: {
          academic_year: string
          amount: number
          batch_id: string | null
          charge_category: string
          created_at: string
          created_by: string | null
          description: string
          due_date: string | null
          id: string
          student_id: string
          term: string
        }
        ComputedFields: never
        Insert: {
          academic_year: string
          amount: number
          batch_id?: string | null
          charge_category: string
          created_at?: string
          created_by?: string | null
          description: string
          due_date?: string | null
          id?: string
          student_id: string
          term: string
        }
        Update: {
          academic_year?: string
          amount?: number
          batch_id?: string | null
          charge_category?: string
          created_at?: string
          created_by?: string | null
          description?: string
          due_date?: string | null
          id?: string
          student_id?: string
          term?: string
        }
        Relationships: [
          {
            foreignKeyName: "fee_charges_batch_id_fkey"
            columns: ["batch_id"]
            isOneToOne: false
            referencedRelation: "fee_charge_batches"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "fee_charges_student_id_fkey"
            columns: ["student_id"]
            isOneToOne: false
            referencedRelation: "student_financial_balances"
            referencedColumns: ["student_id"]
          },
          {
            foreignKeyName: "fee_charges_student_id_fkey"
            columns: ["student_id"]
            isOneToOne: false
            referencedRelation: "students"
            referencedColumns: ["id"]
          },
        ]
      }
      financial_system_settings: {
        Row: {
          approved_at: string | null
          approved_by: string | null
          created_at: string
          created_by: string
          financial_commencement_date: string
          id: string
          notes: string | null
          singleton_key: boolean
          status: string
          updated_at: string
          updated_by: string | null
        }
        ComputedFields: never
        Insert: {
          approved_at?: string | null
          approved_by?: string | null
          created_at?: string
          created_by?: string
          financial_commencement_date: string
          id?: string
          notes?: string | null
          singleton_key?: boolean
          status?: string
          updated_at?: string
          updated_by?: string | null
        }
        Update: {
          approved_at?: string | null
          approved_by?: string | null
          created_at?: string
          created_by?: string
          financial_commencement_date?: string
          id?: string
          notes?: string | null
          singleton_key?: boolean
          status?: string
          updated_at?: string
          updated_by?: string | null
        }
        Relationships: []
      }
      guardian_accounts: {
        Row: {
          created_at: string
          created_by: string | null
          guardian_id: string
          id: string
          is_active: boolean
          user_id: string
        }
        ComputedFields: never
        Insert: {
          created_at?: string
          created_by?: string | null
          guardian_id: string
          id?: string
          is_active?: boolean
          user_id: string
        }
        Update: {
          created_at?: string
          created_by?: string | null
          guardian_id?: string
          id?: string
          is_active?: boolean
          user_id?: string
        }
        Relationships: [
          {
            foreignKeyName: "guardian_accounts_guardian_id_fkey"
            columns: ["guardian_id"]
            isOneToOne: true
            referencedRelation: "family_financial_balances"
            referencedColumns: ["guardian_id"]
          },
          {
            foreignKeyName: "guardian_accounts_guardian_id_fkey"
            columns: ["guardian_id"]
            isOneToOne: true
            referencedRelation: "guardians"
            referencedColumns: ["id"]
          },
        ]
      }
      guardian_notification_consent_events: {
        Row: {
          action: string
          channel: string
          created_at: string
          evidence_note: string | null
          guardian_id: string
          id: string
          method: string
          recorded_by: string | null
        }
        ComputedFields: never
        Insert: {
          action: string
          channel: string
          created_at?: string
          evidence_note?: string | null
          guardian_id: string
          id?: string
          method: string
          recorded_by?: string | null
        }
        Update: {
          action?: string
          channel?: string
          created_at?: string
          evidence_note?: string | null
          guardian_id?: string
          id?: string
          method?: string
          recorded_by?: string | null
        }
        Relationships: [
          {
            foreignKeyName: "guardian_notification_consent_events_guardian_id_fkey"
            columns: ["guardian_id"]
            isOneToOne: false
            referencedRelation: "family_financial_balances"
            referencedColumns: ["guardian_id"]
          },
          {
            foreignKeyName: "guardian_notification_consent_events_guardian_id_fkey"
            columns: ["guardian_id"]
            isOneToOne: false
            referencedRelation: "guardians"
            referencedColumns: ["id"]
          },
        ]
      }
      guardian_notification_preferences: {
        Row: {
          created_at: string
          guardian_id: string
          sms_opt_in: boolean
          updated_at: string
          updated_by: string | null
          whatsapp_opt_in: boolean
        }
        ComputedFields: never
        Insert: {
          created_at?: string
          guardian_id: string
          sms_opt_in?: boolean
          updated_at?: string
          updated_by?: string | null
          whatsapp_opt_in?: boolean
        }
        Update: {
          created_at?: string
          guardian_id?: string
          sms_opt_in?: boolean
          updated_at?: string
          updated_by?: string | null
          whatsapp_opt_in?: boolean
        }
        Relationships: [
          {
            foreignKeyName: "guardian_notification_preferences_guardian_id_fkey"
            columns: ["guardian_id"]
            isOneToOne: true
            referencedRelation: "family_financial_balances"
            referencedColumns: ["guardian_id"]
          },
          {
            foreignKeyName: "guardian_notification_preferences_guardian_id_fkey"
            columns: ["guardian_id"]
            isOneToOne: true
            referencedRelation: "guardians"
            referencedColumns: ["id"]
          },
        ]
      }
      guardians: {
        Row: {
          address: string | null
          alternative_phone: string | null
          created_at: string
          email: string | null
          full_name: string
          id: string
          phone: string | null
          relationship: string | null
          updated_at: string
        }
        ComputedFields: never
        Insert: {
          address?: string | null
          alternative_phone?: string | null
          created_at?: string
          email?: string | null
          full_name: string
          id?: string
          phone?: string | null
          relationship?: string | null
          updated_at?: string
        }
        Update: {
          address?: string | null
          alternative_phone?: string | null
          created_at?: string
          email?: string | null
          full_name?: string
          id?: string
          phone?: string | null
          relationship?: string | null
          updated_at?: string
        }
        Relationships: []
      }
      invoice_items: {
        Row: {
          created_at: string
          fee_charge_id: string
          id: string
          invoice_id: string
        }
        ComputedFields: never
        Insert: {
          created_at?: string
          fee_charge_id: string
          id?: string
          invoice_id: string
        }
        Update: {
          created_at?: string
          fee_charge_id?: string
          id?: string
          invoice_id?: string
        }
        Relationships: [
          {
            foreignKeyName: "invoice_items_fee_charge_id_fkey"
            columns: ["fee_charge_id"]
            isOneToOne: true
            referencedRelation: "fee_charge_outstanding_details"
            referencedColumns: ["charge_id"]
          },
          {
            foreignKeyName: "invoice_items_fee_charge_id_fkey"
            columns: ["fee_charge_id"]
            isOneToOne: true
            referencedRelation: "fee_charges"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "invoice_items_fee_charge_id_fkey"
            columns: ["fee_charge_id"]
            isOneToOne: true
            referencedRelation: "tuition_income_recognition_schedule"
            referencedColumns: ["charge_id"]
          },
          {
            foreignKeyName: "invoice_items_invoice_id_fkey"
            columns: ["invoice_id"]
            isOneToOne: false
            referencedRelation: "invoice_financial_details"
            referencedColumns: ["invoice_id"]
          },
          {
            foreignKeyName: "invoice_items_invoice_id_fkey"
            columns: ["invoice_id"]
            isOneToOne: false
            referencedRelation: "invoices"
            referencedColumns: ["id"]
          },
        ]
      }
      invoices: {
        Row: {
          academic_year: string
          created_at: string
          created_by: string | null
          due_date: string | null
          id: string
          invoice_number: string
          issue_date: string
          student_id: string
          term: string
        }
        ComputedFields: never
        Insert: {
          academic_year: string
          created_at?: string
          created_by?: string | null
          due_date?: string | null
          id?: string
          invoice_number?: string
          issue_date?: string
          student_id: string
          term: string
        }
        Update: {
          academic_year?: string
          created_at?: string
          created_by?: string | null
          due_date?: string | null
          id?: string
          invoice_number?: string
          issue_date?: string
          student_id?: string
          term?: string
        }
        Relationships: [
          {
            foreignKeyName: "invoices_student_id_fkey"
            columns: ["student_id"]
            isOneToOne: false
            referencedRelation: "student_financial_balances"
            referencedColumns: ["student_id"]
          },
          {
            foreignKeyName: "invoices_student_id_fkey"
            columns: ["student_id"]
            isOneToOne: false
            referencedRelation: "students"
            referencedColumns: ["id"]
          },
        ]
      }
      journal_entries: {
        Row: {
          accounting_period_id: string
          accounting_year_id: string
          created_at: string
          created_by: string
          description: string
          id: string
          journal_date: string
          journal_number: string
          posted_at: string | null
          posted_by: string | null
          reversal_of_journal_id: string | null
          reversal_reason: string | null
          source_record_id: string | null
          source_schema: string | null
          source_table: string | null
          status: string
          updated_at: string
        }
        ComputedFields: never
        Insert: {
          accounting_period_id: string
          accounting_year_id: string
          created_at?: string
          created_by: string
          description: string
          id?: string
          journal_date: string
          journal_number?: string
          posted_at?: string | null
          posted_by?: string | null
          reversal_of_journal_id?: string | null
          reversal_reason?: string | null
          source_record_id?: string | null
          source_schema?: string | null
          source_table?: string | null
          status?: string
          updated_at?: string
        }
        Update: {
          accounting_period_id?: string
          accounting_year_id?: string
          created_at?: string
          created_by?: string
          description?: string
          id?: string
          journal_date?: string
          journal_number?: string
          posted_at?: string | null
          posted_by?: string | null
          reversal_of_journal_id?: string | null
          reversal_reason?: string | null
          source_record_id?: string | null
          source_schema?: string | null
          source_table?: string | null
          status?: string
          updated_at?: string
        }
        Relationships: [
          {
            foreignKeyName: "journal_entries_accounting_period_id_fkey"
            columns: ["accounting_period_id"]
            isOneToOne: false
            referencedRelation: "accounting_periods"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "journal_entries_accounting_year_id_fkey"
            columns: ["accounting_year_id"]
            isOneToOne: false
            referencedRelation: "accounting_years"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "journal_entries_reversal_of_journal_id_fkey"
            columns: ["reversal_of_journal_id"]
            isOneToOne: false
            referencedRelation: "balance_sheet_account_activity"
            referencedColumns: ["journal_entry_id"]
          },
          {
            foreignKeyName: "journal_entries_reversal_of_journal_id_fkey"
            columns: ["reversal_of_journal_id"]
            isOneToOne: false
            referencedRelation: "bank_reconciliation_statement_activity"
            referencedColumns: ["journal_entry_id"]
          },
          {
            foreignKeyName: "journal_entries_reversal_of_journal_id_fkey"
            columns: ["reversal_of_journal_id"]
            isOneToOne: false
            referencedRelation: "bank_reconciliation_unmatched_cashbook"
            referencedColumns: ["journal_entry_id"]
          },
          {
            foreignKeyName: "journal_entries_reversal_of_journal_id_fkey"
            columns: ["reversal_of_journal_id"]
            isOneToOne: false
            referencedRelation: "cashbook_account_activity"
            referencedColumns: ["journal_entry_id"]
          },
          {
            foreignKeyName: "journal_entries_reversal_of_journal_id_fkey"
            columns: ["reversal_of_journal_id"]
            isOneToOne: false
            referencedRelation: "cashbook_running_balances"
            referencedColumns: ["journal_entry_id"]
          },
          {
            foreignKeyName: "journal_entries_reversal_of_journal_id_fkey"
            columns: ["reversal_of_journal_id"]
            isOneToOne: false
            referencedRelation: "general_ledger_account_activity"
            referencedColumns: ["journal_entry_id"]
          },
          {
            foreignKeyName: "journal_entries_reversal_of_journal_id_fkey"
            columns: ["reversal_of_journal_id"]
            isOneToOne: false
            referencedRelation: "income_statement_account_activity"
            referencedColumns: ["journal_entry_id"]
          },
          {
            foreignKeyName: "journal_entries_reversal_of_journal_id_fkey"
            columns: ["reversal_of_journal_id"]
            isOneToOne: false
            referencedRelation: "journal_entries"
            referencedColumns: ["id"]
          },
        ]
      }
      journal_lines: {
        Row: {
          account_id: string
          created_at: string
          credit: number
          debit: number
          description: string | null
          id: string
          journal_entry_id: string
          line_number: number
        }
        ComputedFields: never
        Insert: {
          account_id: string
          created_at?: string
          credit?: number
          debit?: number
          description?: string | null
          id?: string
          journal_entry_id: string
          line_number: number
        }
        Update: {
          account_id?: string
          created_at?: string
          credit?: number
          debit?: number
          description?: string | null
          id?: string
          journal_entry_id?: string
          line_number?: number
        }
        Relationships: [
          {
            foreignKeyName: "journal_lines_account_id_fkey"
            columns: ["account_id"]
            isOneToOne: false
            referencedRelation: "balance_sheet_account_activity"
            referencedColumns: ["account_id"]
          },
          {
            foreignKeyName: "journal_lines_account_id_fkey"
            columns: ["account_id"]
            isOneToOne: false
            referencedRelation: "balance_sheet_account_summary"
            referencedColumns: ["account_id"]
          },
          {
            foreignKeyName: "journal_lines_account_id_fkey"
            columns: ["account_id"]
            isOneToOne: false
            referencedRelation: "bank_reconciliation_unmatched_cashbook"
            referencedColumns: ["account_id"]
          },
          {
            foreignKeyName: "journal_lines_account_id_fkey"
            columns: ["account_id"]
            isOneToOne: false
            referencedRelation: "cashbook_account_activity"
            referencedColumns: ["account_id"]
          },
          {
            foreignKeyName: "journal_lines_account_id_fkey"
            columns: ["account_id"]
            isOneToOne: false
            referencedRelation: "cashbook_running_balances"
            referencedColumns: ["account_id"]
          },
          {
            foreignKeyName: "journal_lines_account_id_fkey"
            columns: ["account_id"]
            isOneToOne: false
            referencedRelation: "chart_of_accounts"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "journal_lines_account_id_fkey"
            columns: ["account_id"]
            isOneToOne: false
            referencedRelation: "general_ledger_account_activity"
            referencedColumns: ["account_id"]
          },
          {
            foreignKeyName: "journal_lines_account_id_fkey"
            columns: ["account_id"]
            isOneToOne: false
            referencedRelation: "general_ledger_trial_balance"
            referencedColumns: ["account_id"]
          },
          {
            foreignKeyName: "journal_lines_account_id_fkey"
            columns: ["account_id"]
            isOneToOne: false
            referencedRelation: "income_statement_account_activity"
            referencedColumns: ["account_id"]
          },
          {
            foreignKeyName: "journal_lines_account_id_fkey"
            columns: ["account_id"]
            isOneToOne: false
            referencedRelation: "income_statement_summary"
            referencedColumns: ["account_id"]
          },
          {
            foreignKeyName: "journal_lines_journal_entry_id_fkey"
            columns: ["journal_entry_id"]
            isOneToOne: false
            referencedRelation: "balance_sheet_account_activity"
            referencedColumns: ["journal_entry_id"]
          },
          {
            foreignKeyName: "journal_lines_journal_entry_id_fkey"
            columns: ["journal_entry_id"]
            isOneToOne: false
            referencedRelation: "bank_reconciliation_statement_activity"
            referencedColumns: ["journal_entry_id"]
          },
          {
            foreignKeyName: "journal_lines_journal_entry_id_fkey"
            columns: ["journal_entry_id"]
            isOneToOne: false
            referencedRelation: "bank_reconciliation_unmatched_cashbook"
            referencedColumns: ["journal_entry_id"]
          },
          {
            foreignKeyName: "journal_lines_journal_entry_id_fkey"
            columns: ["journal_entry_id"]
            isOneToOne: false
            referencedRelation: "cashbook_account_activity"
            referencedColumns: ["journal_entry_id"]
          },
          {
            foreignKeyName: "journal_lines_journal_entry_id_fkey"
            columns: ["journal_entry_id"]
            isOneToOne: false
            referencedRelation: "cashbook_running_balances"
            referencedColumns: ["journal_entry_id"]
          },
          {
            foreignKeyName: "journal_lines_journal_entry_id_fkey"
            columns: ["journal_entry_id"]
            isOneToOne: false
            referencedRelation: "general_ledger_account_activity"
            referencedColumns: ["journal_entry_id"]
          },
          {
            foreignKeyName: "journal_lines_journal_entry_id_fkey"
            columns: ["journal_entry_id"]
            isOneToOne: false
            referencedRelation: "income_statement_account_activity"
            referencedColumns: ["journal_entry_id"]
          },
          {
            foreignKeyName: "journal_lines_journal_entry_id_fkey"
            columns: ["journal_entry_id"]
            isOneToOne: false
            referencedRelation: "journal_entries"
            referencedColumns: ["id"]
          },
        ]
      }
      lesson_plan_reviews: {
        Row: {
          created_at: string
          decision: string
          feedback: string | null
          id: string
          lesson_plan_id: string
          reviewer_staff_profile_id: string
        }
        ComputedFields: never
        Insert: {
          created_at?: string
          decision: string
          feedback?: string | null
          id?: string
          lesson_plan_id: string
          reviewer_staff_profile_id: string
        }
        Update: {
          created_at?: string
          decision?: string
          feedback?: string | null
          id?: string
          lesson_plan_id?: string
          reviewer_staff_profile_id?: string
        }
        Relationships: [
          {
            foreignKeyName: "lesson_plan_reviews_lesson_plan_id_fkey"
            columns: ["lesson_plan_id"]
            isOneToOne: false
            referencedRelation: "lesson_plans"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "lesson_plan_reviews_reviewer_staff_profile_id_fkey"
            columns: ["reviewer_staff_profile_id"]
            isOneToOne: false
            referencedRelation: "staff_profiles"
            referencedColumns: ["id"]
          },
        ]
      }
      lesson_plans: {
        Row: {
          academic_term_id: string
          academic_year: string
          assessment_evaluation: string | null
          author_staff_profile_id: string
          class_id: string | null
          class_subject_id: string | null
          combined_session_id: string | null
          conclusion_homework: string | null
          content_standard: string | null
          core_competencies: string | null
          created_at: string
          differentiation_inclusion: string | null
          id: string
          introduction: string | null
          learning_indicator: string | null
          learning_objectives: string
          lesson_date: string | null
          prior_knowledge: string | null
          reviewed_at: string | null
          reviewed_by: string | null
          status: string
          strand: string | null
          sub_strand: string | null
          submitted_at: string | null
          teacher_reflection: string | null
          teaching_learning_activities: string
          teaching_resources: string | null
          timetable_entry_id: string | null
          topic: string
          updated_at: string
          week_number: number | null
        }
        ComputedFields: never
        Insert: {
          academic_term_id: string
          academic_year: string
          assessment_evaluation?: string | null
          author_staff_profile_id: string
          class_id?: string | null
          class_subject_id?: string | null
          combined_session_id?: string | null
          conclusion_homework?: string | null
          content_standard?: string | null
          core_competencies?: string | null
          created_at?: string
          differentiation_inclusion?: string | null
          id?: string
          introduction?: string | null
          learning_indicator?: string | null
          learning_objectives: string
          lesson_date?: string | null
          prior_knowledge?: string | null
          reviewed_at?: string | null
          reviewed_by?: string | null
          status?: string
          strand?: string | null
          sub_strand?: string | null
          submitted_at?: string | null
          teacher_reflection?: string | null
          teaching_learning_activities: string
          teaching_resources?: string | null
          timetable_entry_id?: string | null
          topic: string
          updated_at?: string
          week_number?: number | null
        }
        Update: {
          academic_term_id?: string
          academic_year?: string
          assessment_evaluation?: string | null
          author_staff_profile_id?: string
          class_id?: string | null
          class_subject_id?: string | null
          combined_session_id?: string | null
          conclusion_homework?: string | null
          content_standard?: string | null
          core_competencies?: string | null
          created_at?: string
          differentiation_inclusion?: string | null
          id?: string
          introduction?: string | null
          learning_indicator?: string | null
          learning_objectives?: string
          lesson_date?: string | null
          prior_knowledge?: string | null
          reviewed_at?: string | null
          reviewed_by?: string | null
          status?: string
          strand?: string | null
          sub_strand?: string | null
          submitted_at?: string | null
          teacher_reflection?: string | null
          teaching_learning_activities?: string
          teaching_resources?: string | null
          timetable_entry_id?: string | null
          topic?: string
          updated_at?: string
          week_number?: number | null
        }
        Relationships: [
          {
            foreignKeyName: "lesson_plans_academic_term_id_fkey"
            columns: ["academic_term_id"]
            isOneToOne: false
            referencedRelation: "academic_terms"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "lesson_plans_academic_term_id_fkey"
            columns: ["academic_term_id"]
            isOneToOne: false
            referencedRelation: "tuition_income_recognition_schedule"
            referencedColumns: ["academic_term_id"]
          },
          {
            foreignKeyName: "lesson_plans_author_staff_profile_id_fkey"
            columns: ["author_staff_profile_id"]
            isOneToOne: false
            referencedRelation: "staff_profiles"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "lesson_plans_class_id_fkey"
            columns: ["class_id"]
            isOneToOne: false
            referencedRelation: "academic_classes"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "lesson_plans_class_subject_id_fkey"
            columns: ["class_subject_id"]
            isOneToOne: false
            referencedRelation: "class_subjects"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "lesson_plans_combined_session_id_fkey"
            columns: ["combined_session_id"]
            isOneToOne: false
            referencedRelation: "combined_class_timetable_sessions"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "lesson_plans_reviewed_by_fkey"
            columns: ["reviewed_by"]
            isOneToOne: false
            referencedRelation: "staff_profiles"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "lesson_plans_timetable_entry_id_fkey"
            columns: ["timetable_entry_id"]
            isOneToOne: false
            referencedRelation: "class_timetable_entries"
            referencedColumns: ["id"]
          },
        ]
      }
      live_desk_management_messages: {
        Row: {
          audience: string
          created_at: string
          created_by: string | null
          expires_at: string
          id: string
          is_enabled: boolean
          message_text: string
          priority: number
          starts_at: string
          title: string
          updated_at: string
          updated_by: string | null
        }
        ComputedFields: never
        Insert: {
          audience?: string
          created_at?: string
          created_by?: string | null
          expires_at: string
          id?: string
          is_enabled?: boolean
          message_text: string
          priority?: number
          starts_at?: string
          title: string
          updated_at?: string
          updated_by?: string | null
        }
        Update: {
          audience?: string
          created_at?: string
          created_by?: string | null
          expires_at?: string
          id?: string
          is_enabled?: boolean
          message_text?: string
          priority?: number
          starts_at?: string
          title?: string
          updated_at?: string
          updated_by?: string | null
        }
        Relationships: []
      }
      live_desk_system_messages: {
        Row: {
          created_at: string
          created_by: string | null
          display_order: number
          id: string
          is_active: boolean
          message_text: string
          updated_at: string
        }
        ComputedFields: never
        Insert: {
          created_at?: string
          created_by?: string | null
          display_order?: number
          id?: string
          is_active?: boolean
          message_text: string
          updated_at?: string
        }
        Update: {
          created_at?: string
          created_by?: string | null
          display_order?: number
          id?: string
          is_active?: boolean
          message_text?: string
          updated_at?: string
        }
        Relationships: []
      }
      parent_announcement_reads: {
        Row: {
          announcement_id: string
          guardian_id: string
          read_at: string
        }
        ComputedFields: never
        Insert: {
          announcement_id: string
          guardian_id: string
          read_at?: string
        }
        Update: {
          announcement_id?: string
          guardian_id?: string
          read_at?: string
        }
        Relationships: [
          {
            foreignKeyName: "parent_announcement_reads_announcement_id_fkey"
            columns: ["announcement_id"]
            isOneToOne: false
            referencedRelation: "school_announcements"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "parent_announcement_reads_guardian_id_fkey"
            columns: ["guardian_id"]
            isOneToOne: false
            referencedRelation: "family_financial_balances"
            referencedColumns: ["guardian_id"]
          },
          {
            foreignKeyName: "parent_announcement_reads_guardian_id_fkey"
            columns: ["guardian_id"]
            isOneToOne: false
            referencedRelation: "guardians"
            referencedColumns: ["id"]
          },
        ]
      }
      parent_message_reads: {
        Row: {
          message_id: string
          read_at: string
          user_id: string
        }
        ComputedFields: never
        Insert: {
          message_id: string
          read_at?: string
          user_id: string
        }
        Update: {
          message_id?: string
          read_at?: string
          user_id?: string
        }
        Relationships: [
          {
            foreignKeyName: "parent_message_reads_message_id_fkey"
            columns: ["message_id"]
            isOneToOne: false
            referencedRelation: "parent_messages"
            referencedColumns: ["id"]
          },
        ]
      }
      parent_message_threads: {
        Row: {
          created_at: string
          created_by: string | null
          guardian_id: string
          id: string
          status: string
          subject: string
          updated_at: string
        }
        ComputedFields: never
        Insert: {
          created_at?: string
          created_by?: string | null
          guardian_id: string
          id?: string
          status?: string
          subject: string
          updated_at?: string
        }
        Update: {
          created_at?: string
          created_by?: string | null
          guardian_id?: string
          id?: string
          status?: string
          subject?: string
          updated_at?: string
        }
        Relationships: [
          {
            foreignKeyName: "parent_message_threads_guardian_id_fkey"
            columns: ["guardian_id"]
            isOneToOne: false
            referencedRelation: "family_financial_balances"
            referencedColumns: ["guardian_id"]
          },
          {
            foreignKeyName: "parent_message_threads_guardian_id_fkey"
            columns: ["guardian_id"]
            isOneToOne: false
            referencedRelation: "guardians"
            referencedColumns: ["id"]
          },
        ]
      }
      parent_messages: {
        Row: {
          id: string
          message_body: string
          sender_type: string
          sender_user_id: string
          sent_at: string
          thread_id: string
        }
        ComputedFields: never
        Insert: {
          id?: string
          message_body: string
          sender_type: string
          sender_user_id: string
          sent_at?: string
          thread_id: string
        }
        Update: {
          id?: string
          message_body?: string
          sender_type?: string
          sender_user_id?: string
          sent_at?: string
          thread_id?: string
        }
        Relationships: [
          {
            foreignKeyName: "parent_messages_thread_id_fkey"
            columns: ["thread_id"]
            isOneToOne: false
            referencedRelation: "parent_message_threads"
            referencedColumns: ["id"]
          },
        ]
      }
      payment_allocation_reversals: {
        Row: {
          allocation_id: string
          amount: number
          authorised_by: string
          created_at: string
          id: string
          reason: string
        }
        ComputedFields: never
        Insert: {
          allocation_id: string
          amount: number
          authorised_by: string
          created_at?: string
          id?: string
          reason: string
        }
        Update: {
          allocation_id?: string
          amount?: number
          authorised_by?: string
          created_at?: string
          id?: string
          reason?: string
        }
        Relationships: [
          {
            foreignKeyName: "payment_allocation_reversals_allocation_id_fkey"
            columns: ["allocation_id"]
            isOneToOne: false
            referencedRelation: "payment_allocations"
            referencedColumns: ["id"]
          },
        ]
      }
      payment_allocations: {
        Row: {
          amount: number
          charge_id: string
          created_at: string
          id: string
          payment_id: string
        }
        ComputedFields: never
        Insert: {
          amount: number
          charge_id: string
          created_at?: string
          id?: string
          payment_id: string
        }
        Update: {
          amount?: number
          charge_id?: string
          created_at?: string
          id?: string
          payment_id?: string
        }
        Relationships: [
          {
            foreignKeyName: "payment_allocations_charge_id_fkey"
            columns: ["charge_id"]
            isOneToOne: false
            referencedRelation: "fee_charge_outstanding_details"
            referencedColumns: ["charge_id"]
          },
          {
            foreignKeyName: "payment_allocations_charge_id_fkey"
            columns: ["charge_id"]
            isOneToOne: false
            referencedRelation: "fee_charges"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "payment_allocations_charge_id_fkey"
            columns: ["charge_id"]
            isOneToOne: false
            referencedRelation: "tuition_income_recognition_schedule"
            referencedColumns: ["charge_id"]
          },
          {
            foreignKeyName: "payment_allocations_payment_id_fkey"
            columns: ["payment_id"]
            isOneToOne: false
            referencedRelation: "payments"
            referencedColumns: ["id"]
          },
        ]
      }
      payment_reversals: {
        Row: {
          amount: number
          authorised_by: string
          created_at: string
          id: string
          payment_id: string
          reason: string
          reversal_type: string
        }
        ComputedFields: never
        Insert: {
          amount: number
          authorised_by: string
          created_at?: string
          id?: string
          payment_id: string
          reason: string
          reversal_type: string
        }
        Update: {
          amount?: number
          authorised_by?: string
          created_at?: string
          id?: string
          payment_id?: string
          reason?: string
          reversal_type?: string
        }
        Relationships: [
          {
            foreignKeyName: "payment_reversals_payment_id_fkey"
            columns: ["payment_id"]
            isOneToOne: false
            referencedRelation: "payments"
            referencedColumns: ["id"]
          },
        ]
      }
      payments: {
        Row: {
          amount: number
          created_at: string
          deposit_account_id: string | null
          guardian_id: string | null
          id: string
          payer_name: string
          payment_method: string
          payment_purpose: string | null
          receipt_number: string
          received_at: string
          recorded_by: string | null
          transaction_reference: string | null
        }
        ComputedFields: never
        Insert: {
          amount: number
          created_at?: string
          deposit_account_id?: string | null
          guardian_id?: string | null
          id?: string
          payer_name: string
          payment_method: string
          payment_purpose?: string | null
          receipt_number: string
          received_at?: string
          recorded_by?: string | null
          transaction_reference?: string | null
        }
        Update: {
          amount?: number
          created_at?: string
          deposit_account_id?: string | null
          guardian_id?: string | null
          id?: string
          payer_name?: string
          payment_method?: string
          payment_purpose?: string | null
          receipt_number?: string
          received_at?: string
          recorded_by?: string | null
          transaction_reference?: string | null
        }
        Relationships: [
          {
            foreignKeyName: "payments_deposit_account_id_fkey"
            columns: ["deposit_account_id"]
            isOneToOne: false
            referencedRelation: "balance_sheet_account_activity"
            referencedColumns: ["account_id"]
          },
          {
            foreignKeyName: "payments_deposit_account_id_fkey"
            columns: ["deposit_account_id"]
            isOneToOne: false
            referencedRelation: "balance_sheet_account_summary"
            referencedColumns: ["account_id"]
          },
          {
            foreignKeyName: "payments_deposit_account_id_fkey"
            columns: ["deposit_account_id"]
            isOneToOne: false
            referencedRelation: "bank_reconciliation_unmatched_cashbook"
            referencedColumns: ["account_id"]
          },
          {
            foreignKeyName: "payments_deposit_account_id_fkey"
            columns: ["deposit_account_id"]
            isOneToOne: false
            referencedRelation: "cashbook_account_activity"
            referencedColumns: ["account_id"]
          },
          {
            foreignKeyName: "payments_deposit_account_id_fkey"
            columns: ["deposit_account_id"]
            isOneToOne: false
            referencedRelation: "cashbook_running_balances"
            referencedColumns: ["account_id"]
          },
          {
            foreignKeyName: "payments_deposit_account_id_fkey"
            columns: ["deposit_account_id"]
            isOneToOne: false
            referencedRelation: "chart_of_accounts"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "payments_deposit_account_id_fkey"
            columns: ["deposit_account_id"]
            isOneToOne: false
            referencedRelation: "general_ledger_account_activity"
            referencedColumns: ["account_id"]
          },
          {
            foreignKeyName: "payments_deposit_account_id_fkey"
            columns: ["deposit_account_id"]
            isOneToOne: false
            referencedRelation: "general_ledger_trial_balance"
            referencedColumns: ["account_id"]
          },
          {
            foreignKeyName: "payments_deposit_account_id_fkey"
            columns: ["deposit_account_id"]
            isOneToOne: false
            referencedRelation: "income_statement_account_activity"
            referencedColumns: ["account_id"]
          },
          {
            foreignKeyName: "payments_deposit_account_id_fkey"
            columns: ["deposit_account_id"]
            isOneToOne: false
            referencedRelation: "income_statement_summary"
            referencedColumns: ["account_id"]
          },
          {
            foreignKeyName: "payments_guardian_id_fkey"
            columns: ["guardian_id"]
            isOneToOne: false
            referencedRelation: "family_financial_balances"
            referencedColumns: ["guardian_id"]
          },
          {
            foreignKeyName: "payments_guardian_id_fkey"
            columns: ["guardian_id"]
            isOneToOne: false
            referencedRelation: "guardians"
            referencedColumns: ["id"]
          },
        ]
      }
      school_announcements: {
        Row: {
          audience: string
          body: string
          created_at: string
          created_by: string | null
          id: string
          published_at: string | null
          status: string
          title: string
          updated_at: string
        }
        ComputedFields: never
        Insert: {
          audience?: string
          body: string
          created_at?: string
          created_by?: string | null
          id?: string
          published_at?: string | null
          status?: string
          title: string
          updated_at?: string
        }
        Update: {
          audience?: string
          body?: string
          created_at?: string
          created_by?: string | null
          id?: string
          published_at?: string | null
          status?: string
          title?: string
          updated_at?: string
        }
        Relationships: []
      }
      school_calendar_day_confirmations: {
        Row: {
          calendar_day_id: string
          id: string
          report_notes: string | null
          review_notes: string | null
          review_status: string
          reviewed_at: string | null
          reviewed_by: string | null
          submitted_at: string
          submitted_by: string
          teaching_report: string
        }
        ComputedFields: never
        Insert: {
          calendar_day_id: string
          id?: string
          report_notes?: string | null
          review_notes?: string | null
          review_status?: string
          reviewed_at?: string | null
          reviewed_by?: string | null
          submitted_at?: string
          submitted_by: string
          teaching_report: string
        }
        Update: {
          calendar_day_id?: string
          id?: string
          report_notes?: string | null
          review_notes?: string | null
          review_status?: string
          reviewed_at?: string | null
          reviewed_by?: string | null
          submitted_at?: string
          submitted_by?: string
          teaching_report?: string
        }
        Relationships: [
          {
            foreignKeyName: "school_calendar_day_confirmations_calendar_day_id_fkey"
            columns: ["calendar_day_id"]
            isOneToOne: false
            referencedRelation: "school_calendar_approved_instructional_days"
            referencedColumns: ["calendar_day_id"]
          },
          {
            foreignKeyName: "school_calendar_day_confirmations_calendar_day_id_fkey"
            columns: ["calendar_day_id"]
            isOneToOne: false
            referencedRelation: "school_calendar_days"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "school_calendar_day_confirmations_calendar_day_id_fkey"
            columns: ["calendar_day_id"]
            isOneToOne: false
            referencedRelation: "tuition_income_recognition_schedule"
            referencedColumns: ["calendar_day_id"]
          },
        ]
      }
      school_calendar_days: {
        Row: {
          academic_term_id: string | null
          calendar_date: string
          created_at: string
          created_by: string
          day_type: string
          description: string | null
          id: string
          planned_instructional: boolean
          updated_at: string
        }
        ComputedFields: never
        Insert: {
          academic_term_id?: string | null
          calendar_date: string
          created_at?: string
          created_by: string
          day_type: string
          description?: string | null
          id?: string
          planned_instructional?: boolean
          updated_at?: string
        }
        Update: {
          academic_term_id?: string | null
          calendar_date?: string
          created_at?: string
          created_by?: string
          day_type?: string
          description?: string | null
          id?: string
          planned_instructional?: boolean
          updated_at?: string
        }
        Relationships: [
          {
            foreignKeyName: "school_calendar_days_academic_term_id_fkey"
            columns: ["academic_term_id"]
            isOneToOne: false
            referencedRelation: "academic_terms"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "school_calendar_days_academic_term_id_fkey"
            columns: ["academic_term_id"]
            isOneToOne: false
            referencedRelation: "tuition_income_recognition_schedule"
            referencedColumns: ["academic_term_id"]
          },
        ]
      }
      school_calendar_events: {
        Row: {
          all_day: boolean
          approved_at: string | null
          approved_by: string | null
          created_at: string
          created_by: string
          description: string | null
          ends_at: string
          event_category: string
          id: string
          internal_notes: string | null
          is_parent_visible: boolean
          starts_at: string
          status: string
          title: string
          updated_at: string
          updated_by: string | null
          venue: string | null
        }
        ComputedFields: never
        Insert: {
          all_day?: boolean
          approved_at?: string | null
          approved_by?: string | null
          created_at?: string
          created_by: string
          description?: string | null
          ends_at: string
          event_category: string
          id?: string
          internal_notes?: string | null
          is_parent_visible?: boolean
          starts_at: string
          status?: string
          title: string
          updated_at?: string
          updated_by?: string | null
          venue?: string | null
        }
        Update: {
          all_day?: boolean
          approved_at?: string | null
          approved_by?: string | null
          created_at?: string
          created_by?: string
          description?: string | null
          ends_at?: string
          event_category?: string
          id?: string
          internal_notes?: string | null
          is_parent_visible?: boolean
          starts_at?: string
          status?: string
          title?: string
          updated_at?: string
          updated_by?: string | null
          venue?: string | null
        }
        Relationships: []
      }
      school_expenses: {
        Row: {
          amount: number
          category: string
          created_at: string
          description: string
          expense_account_id: string
          expense_date: string
          id: string
          paid_from_account_id: string
          payee: string | null
          payment_method: string
          receipt_reference: string | null
          recorded_by: string | null
          transaction_reference: string | null
        }
        ComputedFields: never
        Insert: {
          amount: number
          category: string
          created_at?: string
          description: string
          expense_account_id: string
          expense_date?: string
          id?: string
          paid_from_account_id: string
          payee?: string | null
          payment_method: string
          receipt_reference?: string | null
          recorded_by?: string | null
          transaction_reference?: string | null
        }
        Update: {
          amount?: number
          category?: string
          created_at?: string
          description?: string
          expense_account_id?: string
          expense_date?: string
          id?: string
          paid_from_account_id?: string
          payee?: string | null
          payment_method?: string
          receipt_reference?: string | null
          recorded_by?: string | null
          transaction_reference?: string | null
        }
        Relationships: [
          {
            foreignKeyName: "school_expenses_expense_account_fkey"
            columns: ["expense_account_id"]
            isOneToOne: false
            referencedRelation: "balance_sheet_account_activity"
            referencedColumns: ["account_id"]
          },
          {
            foreignKeyName: "school_expenses_expense_account_fkey"
            columns: ["expense_account_id"]
            isOneToOne: false
            referencedRelation: "balance_sheet_account_summary"
            referencedColumns: ["account_id"]
          },
          {
            foreignKeyName: "school_expenses_expense_account_fkey"
            columns: ["expense_account_id"]
            isOneToOne: false
            referencedRelation: "bank_reconciliation_unmatched_cashbook"
            referencedColumns: ["account_id"]
          },
          {
            foreignKeyName: "school_expenses_expense_account_fkey"
            columns: ["expense_account_id"]
            isOneToOne: false
            referencedRelation: "cashbook_account_activity"
            referencedColumns: ["account_id"]
          },
          {
            foreignKeyName: "school_expenses_expense_account_fkey"
            columns: ["expense_account_id"]
            isOneToOne: false
            referencedRelation: "cashbook_running_balances"
            referencedColumns: ["account_id"]
          },
          {
            foreignKeyName: "school_expenses_expense_account_fkey"
            columns: ["expense_account_id"]
            isOneToOne: false
            referencedRelation: "chart_of_accounts"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "school_expenses_expense_account_fkey"
            columns: ["expense_account_id"]
            isOneToOne: false
            referencedRelation: "general_ledger_account_activity"
            referencedColumns: ["account_id"]
          },
          {
            foreignKeyName: "school_expenses_expense_account_fkey"
            columns: ["expense_account_id"]
            isOneToOne: false
            referencedRelation: "general_ledger_trial_balance"
            referencedColumns: ["account_id"]
          },
          {
            foreignKeyName: "school_expenses_expense_account_fkey"
            columns: ["expense_account_id"]
            isOneToOne: false
            referencedRelation: "income_statement_account_activity"
            referencedColumns: ["account_id"]
          },
          {
            foreignKeyName: "school_expenses_expense_account_fkey"
            columns: ["expense_account_id"]
            isOneToOne: false
            referencedRelation: "income_statement_summary"
            referencedColumns: ["account_id"]
          },
          {
            foreignKeyName: "school_expenses_paid_from_account_fkey"
            columns: ["paid_from_account_id"]
            isOneToOne: false
            referencedRelation: "balance_sheet_account_activity"
            referencedColumns: ["account_id"]
          },
          {
            foreignKeyName: "school_expenses_paid_from_account_fkey"
            columns: ["paid_from_account_id"]
            isOneToOne: false
            referencedRelation: "balance_sheet_account_summary"
            referencedColumns: ["account_id"]
          },
          {
            foreignKeyName: "school_expenses_paid_from_account_fkey"
            columns: ["paid_from_account_id"]
            isOneToOne: false
            referencedRelation: "bank_reconciliation_unmatched_cashbook"
            referencedColumns: ["account_id"]
          },
          {
            foreignKeyName: "school_expenses_paid_from_account_fkey"
            columns: ["paid_from_account_id"]
            isOneToOne: false
            referencedRelation: "cashbook_account_activity"
            referencedColumns: ["account_id"]
          },
          {
            foreignKeyName: "school_expenses_paid_from_account_fkey"
            columns: ["paid_from_account_id"]
            isOneToOne: false
            referencedRelation: "cashbook_running_balances"
            referencedColumns: ["account_id"]
          },
          {
            foreignKeyName: "school_expenses_paid_from_account_fkey"
            columns: ["paid_from_account_id"]
            isOneToOne: false
            referencedRelation: "chart_of_accounts"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "school_expenses_paid_from_account_fkey"
            columns: ["paid_from_account_id"]
            isOneToOne: false
            referencedRelation: "general_ledger_account_activity"
            referencedColumns: ["account_id"]
          },
          {
            foreignKeyName: "school_expenses_paid_from_account_fkey"
            columns: ["paid_from_account_id"]
            isOneToOne: false
            referencedRelation: "general_ledger_trial_balance"
            referencedColumns: ["account_id"]
          },
          {
            foreignKeyName: "school_expenses_paid_from_account_fkey"
            columns: ["paid_from_account_id"]
            isOneToOne: false
            referencedRelation: "income_statement_account_activity"
            referencedColumns: ["account_id"]
          },
          {
            foreignKeyName: "school_expenses_paid_from_account_fkey"
            columns: ["paid_from_account_id"]
            isOneToOne: false
            referencedRelation: "income_statement_summary"
            referencedColumns: ["account_id"]
          },
        ]
      }
      school_timetable_periods: {
        Row: {
          academic_year: string
          created_at: string
          created_by: string | null
          days_of_week: number[]
          ends_at: string
          id: string
          is_active: boolean
          period_code: string
          period_name: string
          period_order: number
          period_type: string
          starts_at: string
          updated_at: string
        }
        ComputedFields: never
        Insert: {
          academic_year: string
          created_at?: string
          created_by?: string | null
          days_of_week?: number[]
          ends_at: string
          id?: string
          is_active?: boolean
          period_code: string
          period_name: string
          period_order: number
          period_type?: string
          starts_at: string
          updated_at?: string
        }
        Update: {
          academic_year?: string
          created_at?: string
          created_by?: string | null
          days_of_week?: number[]
          ends_at?: string
          id?: string
          is_active?: boolean
          period_code?: string
          period_name?: string
          period_order?: number
          period_type?: string
          starts_at?: string
          updated_at?: string
        }
        Relationships: []
      }
      staff_profiles: {
        Row: {
          created_at: string
          full_name: string
          id: string
          is_active: boolean
          role: string
          updated_at: string
          user_id: string
        }
        ComputedFields: never
        Insert: {
          created_at?: string
          full_name: string
          id?: string
          is_active?: boolean
          role: string
          updated_at?: string
          user_id: string
        }
        Update: {
          created_at?: string
          full_name?: string
          id?: string
          is_active?: boolean
          role?: string
          updated_at?: string
          user_id?: string
        }
        Relationships: []
      }
      student_guardians: {
        Row: {
          created_at: string
          guardian_id: string
          id: string
          is_primary: boolean
          student_id: string
        }
        ComputedFields: never
        Insert: {
          created_at?: string
          guardian_id: string
          id?: string
          is_primary?: boolean
          student_id: string
        }
        Update: {
          created_at?: string
          guardian_id?: string
          id?: string
          is_primary?: boolean
          student_id?: string
        }
        Relationships: [
          {
            foreignKeyName: "student_guardians_guardian_id_fkey"
            columns: ["guardian_id"]
            isOneToOne: false
            referencedRelation: "family_financial_balances"
            referencedColumns: ["guardian_id"]
          },
          {
            foreignKeyName: "student_guardians_guardian_id_fkey"
            columns: ["guardian_id"]
            isOneToOne: false
            referencedRelation: "guardians"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "student_guardians_student_id_fkey"
            columns: ["student_id"]
            isOneToOne: false
            referencedRelation: "student_financial_balances"
            referencedColumns: ["student_id"]
          },
          {
            foreignKeyName: "student_guardians_student_id_fkey"
            columns: ["student_id"]
            isOneToOne: false
            referencedRelation: "students"
            referencedColumns: ["id"]
          },
        ]
      }
      students: {
        Row: {
          academic_class_id: string | null
          admission_date: string | null
          admission_number: string
          aspirations: string | null
          class_name: string | null
          conduct_development_notes: string | null
          created_at: string
          date_of_birth: string | null
          enrolment_status: string
          favourite_subject_activity: string | null
          full_name: string
          gender: string | null
          hobbies: string | null
          id: string
          interests: string | null
          learning_preferences: string | null
          other_notes: string | null
          photo_path: string | null
          positive_character_observations: string | null
          talents: string | null
          updated_at: string
        }
        ComputedFields: never
        Insert: {
          academic_class_id?: string | null
          admission_date?: string | null
          admission_number: string
          aspirations?: string | null
          class_name?: string | null
          conduct_development_notes?: string | null
          created_at?: string
          date_of_birth?: string | null
          enrolment_status?: string
          favourite_subject_activity?: string | null
          full_name: string
          gender?: string | null
          hobbies?: string | null
          id?: string
          interests?: string | null
          learning_preferences?: string | null
          other_notes?: string | null
          photo_path?: string | null
          positive_character_observations?: string | null
          talents?: string | null
          updated_at?: string
        }
        Update: {
          academic_class_id?: string | null
          admission_date?: string | null
          admission_number?: string
          aspirations?: string | null
          class_name?: string | null
          conduct_development_notes?: string | null
          created_at?: string
          date_of_birth?: string | null
          enrolment_status?: string
          favourite_subject_activity?: string | null
          full_name?: string
          gender?: string | null
          hobbies?: string | null
          id?: string
          interests?: string | null
          learning_preferences?: string | null
          other_notes?: string | null
          photo_path?: string | null
          positive_character_observations?: string | null
          talents?: string | null
          updated_at?: string
        }
        Relationships: [
          {
            foreignKeyName: "students_academic_class_id_fkey"
            columns: ["academic_class_id"]
            isOneToOne: false
            referencedRelation: "academic_classes"
            referencedColumns: ["id"]
          },
        ]
      }
      tuition_income_recognition_ledger: {
        Row: {
          academic_term_id: string
          amount: number
          calendar_day_id: string
          charge_id: string
          confirmation_id: string
          created_at: string
          created_by: string
          id: string
          journal_entry_id: string | null
          recognition_date: string
        }
        ComputedFields: never
        Insert: {
          academic_term_id: string
          amount: number
          calendar_day_id: string
          charge_id: string
          confirmation_id: string
          created_at?: string
          created_by: string
          id?: string
          journal_entry_id?: string | null
          recognition_date: string
        }
        Update: {
          academic_term_id?: string
          amount?: number
          calendar_day_id?: string
          charge_id?: string
          confirmation_id?: string
          created_at?: string
          created_by?: string
          id?: string
          journal_entry_id?: string | null
          recognition_date?: string
        }
        Relationships: [
          {
            foreignKeyName: "tuition_income_recognition_ledger_academic_term_id_fkey"
            columns: ["academic_term_id"]
            isOneToOne: false
            referencedRelation: "academic_terms"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "tuition_income_recognition_ledger_academic_term_id_fkey"
            columns: ["academic_term_id"]
            isOneToOne: false
            referencedRelation: "tuition_income_recognition_schedule"
            referencedColumns: ["academic_term_id"]
          },
          {
            foreignKeyName: "tuition_income_recognition_ledger_calendar_day_id_fkey"
            columns: ["calendar_day_id"]
            isOneToOne: false
            referencedRelation: "school_calendar_approved_instructional_days"
            referencedColumns: ["calendar_day_id"]
          },
          {
            foreignKeyName: "tuition_income_recognition_ledger_calendar_day_id_fkey"
            columns: ["calendar_day_id"]
            isOneToOne: false
            referencedRelation: "school_calendar_days"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "tuition_income_recognition_ledger_calendar_day_id_fkey"
            columns: ["calendar_day_id"]
            isOneToOne: false
            referencedRelation: "tuition_income_recognition_schedule"
            referencedColumns: ["calendar_day_id"]
          },
          {
            foreignKeyName: "tuition_income_recognition_ledger_charge_id_fkey"
            columns: ["charge_id"]
            isOneToOne: false
            referencedRelation: "fee_charge_outstanding_details"
            referencedColumns: ["charge_id"]
          },
          {
            foreignKeyName: "tuition_income_recognition_ledger_charge_id_fkey"
            columns: ["charge_id"]
            isOneToOne: false
            referencedRelation: "fee_charges"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "tuition_income_recognition_ledger_charge_id_fkey"
            columns: ["charge_id"]
            isOneToOne: false
            referencedRelation: "tuition_income_recognition_schedule"
            referencedColumns: ["charge_id"]
          },
          {
            foreignKeyName: "tuition_income_recognition_ledger_confirmation_id_fkey"
            columns: ["confirmation_id"]
            isOneToOne: false
            referencedRelation: "school_calendar_approved_instructional_days"
            referencedColumns: ["confirmation_id"]
          },
          {
            foreignKeyName: "tuition_income_recognition_ledger_confirmation_id_fkey"
            columns: ["confirmation_id"]
            isOneToOne: false
            referencedRelation: "school_calendar_day_confirmations"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "tuition_income_recognition_ledger_confirmation_id_fkey"
            columns: ["confirmation_id"]
            isOneToOne: false
            referencedRelation: "tuition_income_recognition_schedule"
            referencedColumns: ["confirmation_id"]
          },
          {
            foreignKeyName: "tuition_income_recognition_ledger_journal_entry_id_fkey"
            columns: ["journal_entry_id"]
            isOneToOne: true
            referencedRelation: "balance_sheet_account_activity"
            referencedColumns: ["journal_entry_id"]
          },
          {
            foreignKeyName: "tuition_income_recognition_ledger_journal_entry_id_fkey"
            columns: ["journal_entry_id"]
            isOneToOne: true
            referencedRelation: "bank_reconciliation_statement_activity"
            referencedColumns: ["journal_entry_id"]
          },
          {
            foreignKeyName: "tuition_income_recognition_ledger_journal_entry_id_fkey"
            columns: ["journal_entry_id"]
            isOneToOne: true
            referencedRelation: "bank_reconciliation_unmatched_cashbook"
            referencedColumns: ["journal_entry_id"]
          },
          {
            foreignKeyName: "tuition_income_recognition_ledger_journal_entry_id_fkey"
            columns: ["journal_entry_id"]
            isOneToOne: true
            referencedRelation: "cashbook_account_activity"
            referencedColumns: ["journal_entry_id"]
          },
          {
            foreignKeyName: "tuition_income_recognition_ledger_journal_entry_id_fkey"
            columns: ["journal_entry_id"]
            isOneToOne: true
            referencedRelation: "cashbook_running_balances"
            referencedColumns: ["journal_entry_id"]
          },
          {
            foreignKeyName: "tuition_income_recognition_ledger_journal_entry_id_fkey"
            columns: ["journal_entry_id"]
            isOneToOne: true
            referencedRelation: "general_ledger_account_activity"
            referencedColumns: ["journal_entry_id"]
          },
          {
            foreignKeyName: "tuition_income_recognition_ledger_journal_entry_id_fkey"
            columns: ["journal_entry_id"]
            isOneToOne: true
            referencedRelation: "income_statement_account_activity"
            referencedColumns: ["journal_entry_id"]
          },
          {
            foreignKeyName: "tuition_income_recognition_ledger_journal_entry_id_fkey"
            columns: ["journal_entry_id"]
            isOneToOne: true
            referencedRelation: "journal_entries"
            referencedColumns: ["id"]
          },
        ]
      }
      tuition_income_recognition_snapshots: {
        Row: {
          academic_term_id: string
          amount: number
          basis_charge_amount: number
          calendar_day_id: string
          charge_id: string
          confirmation_id: string
          created_at: string
          created_by: string
          id: string
          rate_basis_adjustment_id: string | null
          recognition_date: string
          remaining_balance_before: number
          remaining_days_before: number
        }
        ComputedFields: never
        Insert: {
          academic_term_id: string
          amount: number
          basis_charge_amount: number
          calendar_day_id: string
          charge_id: string
          confirmation_id: string
          created_at?: string
          created_by: string
          id?: string
          rate_basis_adjustment_id?: string | null
          recognition_date: string
          remaining_balance_before: number
          remaining_days_before: number
        }
        Update: {
          academic_term_id?: string
          amount?: number
          basis_charge_amount?: number
          calendar_day_id?: string
          charge_id?: string
          confirmation_id?: string
          created_at?: string
          created_by?: string
          id?: string
          rate_basis_adjustment_id?: string | null
          recognition_date?: string
          remaining_balance_before?: number
          remaining_days_before?: number
        }
        Relationships: [
          {
            foreignKeyName: "tuition_income_recognition_snapsh_rate_basis_adjustment_id_fkey"
            columns: ["rate_basis_adjustment_id"]
            isOneToOne: false
            referencedRelation: "fee_charge_adjustments"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "tuition_income_recognition_snapshots_academic_term_id_fkey"
            columns: ["academic_term_id"]
            isOneToOne: false
            referencedRelation: "academic_terms"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "tuition_income_recognition_snapshots_academic_term_id_fkey"
            columns: ["academic_term_id"]
            isOneToOne: false
            referencedRelation: "tuition_income_recognition_schedule"
            referencedColumns: ["academic_term_id"]
          },
          {
            foreignKeyName: "tuition_income_recognition_snapshots_calendar_day_id_fkey"
            columns: ["calendar_day_id"]
            isOneToOne: false
            referencedRelation: "school_calendar_approved_instructional_days"
            referencedColumns: ["calendar_day_id"]
          },
          {
            foreignKeyName: "tuition_income_recognition_snapshots_calendar_day_id_fkey"
            columns: ["calendar_day_id"]
            isOneToOne: false
            referencedRelation: "school_calendar_days"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "tuition_income_recognition_snapshots_calendar_day_id_fkey"
            columns: ["calendar_day_id"]
            isOneToOne: false
            referencedRelation: "tuition_income_recognition_schedule"
            referencedColumns: ["calendar_day_id"]
          },
          {
            foreignKeyName: "tuition_income_recognition_snapshots_charge_id_fkey"
            columns: ["charge_id"]
            isOneToOne: false
            referencedRelation: "fee_charge_outstanding_details"
            referencedColumns: ["charge_id"]
          },
          {
            foreignKeyName: "tuition_income_recognition_snapshots_charge_id_fkey"
            columns: ["charge_id"]
            isOneToOne: false
            referencedRelation: "fee_charges"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "tuition_income_recognition_snapshots_charge_id_fkey"
            columns: ["charge_id"]
            isOneToOne: false
            referencedRelation: "tuition_income_recognition_schedule"
            referencedColumns: ["charge_id"]
          },
          {
            foreignKeyName: "tuition_income_recognition_snapshots_confirmation_id_fkey"
            columns: ["confirmation_id"]
            isOneToOne: false
            referencedRelation: "school_calendar_approved_instructional_days"
            referencedColumns: ["confirmation_id"]
          },
          {
            foreignKeyName: "tuition_income_recognition_snapshots_confirmation_id_fkey"
            columns: ["confirmation_id"]
            isOneToOne: false
            referencedRelation: "school_calendar_day_confirmations"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "tuition_income_recognition_snapshots_confirmation_id_fkey"
            columns: ["confirmation_id"]
            isOneToOne: false
            referencedRelation: "tuition_income_recognition_schedule"
            referencedColumns: ["confirmation_id"]
          },
        ]
      }
    }
    Views: {
      balance_sheet_account_activity: {
        Row: {
          account_code: string | null
          account_id: string | null
          account_name: string | null
          account_subtype: string | null
          account_type: string | null
          accounting_period_id: string | null
          accounting_year_id: string | null
          credit: number | null
          debit: number | null
          journal_date: string | null
          journal_description: string | null
          journal_entry_id: string | null
          journal_line_id: string | null
          journal_number: string | null
          line_description: string | null
          line_number: number | null
          normal_balance: string | null
          period_code: string | null
          period_name: string | null
          posted_at: string | null
          posted_by: string | null
          signed_amount: number | null
          source_record_id: string | null
          source_schema: string | null
          source_table: string | null
          year_code: string | null
        }
        ComputedFields: never
        Relationships: [
          {
            foreignKeyName: "journal_entries_accounting_period_id_fkey"
            columns: ["accounting_period_id"]
            isOneToOne: false
            referencedRelation: "accounting_periods"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "journal_entries_accounting_year_id_fkey"
            columns: ["accounting_year_id"]
            isOneToOne: false
            referencedRelation: "accounting_years"
            referencedColumns: ["id"]
          },
        ]
      }
      balance_sheet_account_summary: {
        Row: {
          account_code: string | null
          account_id: string | null
          account_name: string | null
          account_subtype: string | null
          account_type: string | null
          first_transaction_date: string | null
          journal_count: number | null
          last_transaction_date: string | null
          net_balance: number | null
          normal_balance: string | null
          total_credits: number | null
          total_debits: number | null
          transaction_line_count: number | null
        }
        ComputedFields: never
        Relationships: []
      }
      bank_reconciliation_statement_activity: {
        Row: {
          account_id: string | null
          cash_paid: number | null
          cash_received: number | null
          closing_balance: number | null
          description: string | null
          journal_date: string | null
          journal_entry_id: string | null
          journal_line_id: string | null
          journal_number: string | null
          line_description: string | null
          line_number: number | null
          match_method: string | null
          matched_at: string | null
          matched_by: string | null
          net_movement: number | null
          opening_balance: number | null
          reconciliation_match_id: string | null
          reconciliation_status: string | null
          statement_credit: number | null
          statement_debit: number | null
          statement_end_date: string | null
          statement_import_id: string | null
          statement_reference: string | null
          statement_running_balance: number | null
          statement_start_date: string | null
          statement_transaction_id: string | null
          transaction_date: string | null
          transaction_reference: string | null
          value_date: string | null
        }
        ComputedFields: never
        Relationships: [
          {
            foreignKeyName: "bank_statement_imports_account_id_fkey"
            columns: ["account_id"]
            isOneToOne: false
            referencedRelation: "balance_sheet_account_activity"
            referencedColumns: ["account_id"]
          },
          {
            foreignKeyName: "bank_statement_imports_account_id_fkey"
            columns: ["account_id"]
            isOneToOne: false
            referencedRelation: "balance_sheet_account_summary"
            referencedColumns: ["account_id"]
          },
          {
            foreignKeyName: "bank_statement_imports_account_id_fkey"
            columns: ["account_id"]
            isOneToOne: false
            referencedRelation: "bank_reconciliation_unmatched_cashbook"
            referencedColumns: ["account_id"]
          },
          {
            foreignKeyName: "bank_statement_imports_account_id_fkey"
            columns: ["account_id"]
            isOneToOne: false
            referencedRelation: "cashbook_account_activity"
            referencedColumns: ["account_id"]
          },
          {
            foreignKeyName: "bank_statement_imports_account_id_fkey"
            columns: ["account_id"]
            isOneToOne: false
            referencedRelation: "cashbook_running_balances"
            referencedColumns: ["account_id"]
          },
          {
            foreignKeyName: "bank_statement_imports_account_id_fkey"
            columns: ["account_id"]
            isOneToOne: false
            referencedRelation: "chart_of_accounts"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "bank_statement_imports_account_id_fkey"
            columns: ["account_id"]
            isOneToOne: false
            referencedRelation: "general_ledger_account_activity"
            referencedColumns: ["account_id"]
          },
          {
            foreignKeyName: "bank_statement_imports_account_id_fkey"
            columns: ["account_id"]
            isOneToOne: false
            referencedRelation: "general_ledger_trial_balance"
            referencedColumns: ["account_id"]
          },
          {
            foreignKeyName: "bank_statement_imports_account_id_fkey"
            columns: ["account_id"]
            isOneToOne: false
            referencedRelation: "income_statement_account_activity"
            referencedColumns: ["account_id"]
          },
          {
            foreignKeyName: "bank_statement_imports_account_id_fkey"
            columns: ["account_id"]
            isOneToOne: false
            referencedRelation: "income_statement_summary"
            referencedColumns: ["account_id"]
          },
        ]
      }
      bank_reconciliation_statement_summary: {
        Row: {
          account_code: string | null
          account_id: string | null
          account_name: string | null
          calculated_closing_balance: number | null
          closing_balance: number | null
          currency: string | null
          imported_at: string | null
          matched_statement_credits: number | null
          matched_statement_debits: number | null
          matched_transaction_count: number | null
          opening_balance: number | null
          reconciliation_status: string | null
          statement_balance_check_difference: number | null
          statement_end_date: string | null
          statement_import_id: string | null
          statement_reference: string | null
          statement_start_date: string | null
          total_statement_credits: number | null
          total_statement_debits: number | null
          transaction_count: number | null
          unmatched_cashbook_line_count: number | null
          unmatched_cashbook_payments: number | null
          unmatched_cashbook_receipts: number | null
          unmatched_statement_credits: number | null
          unmatched_statement_debits: number | null
          unmatched_transaction_count: number | null
        }
        ComputedFields: never
        Relationships: [
          {
            foreignKeyName: "bank_statement_imports_account_id_fkey"
            columns: ["account_id"]
            isOneToOne: false
            referencedRelation: "balance_sheet_account_activity"
            referencedColumns: ["account_id"]
          },
          {
            foreignKeyName: "bank_statement_imports_account_id_fkey"
            columns: ["account_id"]
            isOneToOne: false
            referencedRelation: "balance_sheet_account_summary"
            referencedColumns: ["account_id"]
          },
          {
            foreignKeyName: "bank_statement_imports_account_id_fkey"
            columns: ["account_id"]
            isOneToOne: false
            referencedRelation: "bank_reconciliation_unmatched_cashbook"
            referencedColumns: ["account_id"]
          },
          {
            foreignKeyName: "bank_statement_imports_account_id_fkey"
            columns: ["account_id"]
            isOneToOne: false
            referencedRelation: "cashbook_account_activity"
            referencedColumns: ["account_id"]
          },
          {
            foreignKeyName: "bank_statement_imports_account_id_fkey"
            columns: ["account_id"]
            isOneToOne: false
            referencedRelation: "cashbook_running_balances"
            referencedColumns: ["account_id"]
          },
          {
            foreignKeyName: "bank_statement_imports_account_id_fkey"
            columns: ["account_id"]
            isOneToOne: false
            referencedRelation: "chart_of_accounts"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "bank_statement_imports_account_id_fkey"
            columns: ["account_id"]
            isOneToOne: false
            referencedRelation: "general_ledger_account_activity"
            referencedColumns: ["account_id"]
          },
          {
            foreignKeyName: "bank_statement_imports_account_id_fkey"
            columns: ["account_id"]
            isOneToOne: false
            referencedRelation: "general_ledger_trial_balance"
            referencedColumns: ["account_id"]
          },
          {
            foreignKeyName: "bank_statement_imports_account_id_fkey"
            columns: ["account_id"]
            isOneToOne: false
            referencedRelation: "income_statement_account_activity"
            referencedColumns: ["account_id"]
          },
          {
            foreignKeyName: "bank_statement_imports_account_id_fkey"
            columns: ["account_id"]
            isOneToOne: false
            referencedRelation: "income_statement_summary"
            referencedColumns: ["account_id"]
          },
        ]
      }
      bank_reconciliation_unmatched_cashbook: {
        Row: {
          account_code: string | null
          account_id: string | null
          account_name: string | null
          cash_paid: number | null
          cash_received: number | null
          journal_date: string | null
          journal_description: string | null
          journal_entry_id: string | null
          journal_line_id: string | null
          journal_number: string | null
          line_description: string | null
          line_number: number | null
          movement_type: string | null
          net_movement: number | null
          posted_at: string | null
          posted_by: string | null
          source_record_id: string | null
          source_schema: string | null
          source_table: string | null
        }
        ComputedFields: never
        Relationships: []
      }
      cashbook_account_activity: {
        Row: {
          account_code: string | null
          account_id: string | null
          account_name: string | null
          accounting_period_id: string | null
          accounting_year_id: string | null
          cash_paid: number | null
          cash_received: number | null
          journal_date: string | null
          journal_description: string | null
          journal_entry_id: string | null
          journal_line_id: string | null
          journal_number: string | null
          line_description: string | null
          line_number: number | null
          movement_type: string | null
          net_movement: number | null
          period_code: string | null
          period_name: string | null
          posted_at: string | null
          posted_by: string | null
          source_record_id: string | null
          source_schema: string | null
          source_table: string | null
          year_code: string | null
        }
        ComputedFields: never
        Relationships: [
          {
            foreignKeyName: "journal_entries_accounting_period_id_fkey"
            columns: ["accounting_period_id"]
            isOneToOne: false
            referencedRelation: "accounting_periods"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "journal_entries_accounting_year_id_fkey"
            columns: ["accounting_year_id"]
            isOneToOne: false
            referencedRelation: "accounting_years"
            referencedColumns: ["id"]
          },
        ]
      }
      cashbook_running_balances: {
        Row: {
          account_code: string | null
          account_id: string | null
          account_name: string | null
          accounting_period_id: string | null
          accounting_year_id: string | null
          cash_paid: number | null
          cash_received: number | null
          journal_date: string | null
          journal_description: string | null
          journal_entry_id: string | null
          journal_line_id: string | null
          journal_number: string | null
          line_description: string | null
          line_number: number | null
          movement_type: string | null
          net_movement: number | null
          period_code: string | null
          period_name: string | null
          posted_at: string | null
          posted_by: string | null
          running_balance: number | null
          source_record_id: string | null
          source_schema: string | null
          source_table: string | null
          year_code: string | null
        }
        ComputedFields: never
        Relationships: [
          {
            foreignKeyName: "journal_entries_accounting_period_id_fkey"
            columns: ["accounting_period_id"]
            isOneToOne: false
            referencedRelation: "accounting_periods"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "journal_entries_accounting_year_id_fkey"
            columns: ["accounting_year_id"]
            isOneToOne: false
            referencedRelation: "accounting_years"
            referencedColumns: ["id"]
          },
        ]
      }
      family_financial_balances: {
        Row: {
          children_names: string | null
          family_outstanding_balance: number | null
          family_total_charges: number | null
          family_total_paid: number | null
          guardian_id: string | null
          guardian_name: string | null
          number_of_children: number | null
        }
        ComputedFields: never
        Relationships: []
      }
      fee_charge_outstanding_details: {
        Row: {
          academic_year: string | null
          adjusted_charge_amount: number | null
          adjustment_amount: number | null
          admission_number: string | null
          charge_category: string | null
          charge_id: string | null
          class_name: string | null
          created_at: string | null
          description: string | null
          net_allocated: number | null
          original_amount: number | null
          outstanding_amount: number | null
          student_id: string | null
          student_name: string | null
          term: string | null
        }
        ComputedFields: never
        Relationships: [
          {
            foreignKeyName: "fee_charges_student_id_fkey"
            columns: ["student_id"]
            isOneToOne: false
            referencedRelation: "student_financial_balances"
            referencedColumns: ["student_id"]
          },
          {
            foreignKeyName: "fee_charges_student_id_fkey"
            columns: ["student_id"]
            isOneToOne: false
            referencedRelation: "students"
            referencedColumns: ["id"]
          },
        ]
      }
      general_ledger_account_activity: {
        Row: {
          account_code: string | null
          account_id: string | null
          account_name: string | null
          account_type: string | null
          accounting_period_id: string | null
          accounting_year_id: string | null
          credit: number | null
          debit: number | null
          journal_date: string | null
          journal_description: string | null
          journal_entry_id: string | null
          journal_line_id: string | null
          journal_number: string | null
          journal_status: string | null
          line_description: string | null
          line_number: number | null
          normal_balance: string | null
          posted_at: string | null
          posted_by: string | null
          running_balance: number | null
          signed_movement: number | null
          source_record_id: string | null
          source_schema: string | null
          source_table: string | null
        }
        ComputedFields: never
        Relationships: [
          {
            foreignKeyName: "journal_entries_accounting_period_id_fkey"
            columns: ["accounting_period_id"]
            isOneToOne: false
            referencedRelation: "accounting_periods"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "journal_entries_accounting_year_id_fkey"
            columns: ["accounting_year_id"]
            isOneToOne: false
            referencedRelation: "accounting_years"
            referencedColumns: ["id"]
          },
        ]
      }
      general_ledger_trial_balance: {
        Row: {
          account_code: string | null
          account_id: string | null
          account_name: string | null
          account_subtype: string | null
          account_type: string | null
          credit_balance: number | null
          debit_balance: number | null
          is_active: boolean | null
          net_balance: number | null
          normal_balance: string | null
          total_credits: number | null
          total_debits: number | null
        }
        ComputedFields: never
        Relationships: []
      }
      general_ledger_trial_balance_summary: {
        Row: {
          accounts_with_activity: number | null
          difference: number | null
          has_posted_activity: boolean | null
          is_balanced: boolean | null
          posted_journal_count: number | null
          posting_account_count: number | null
          total_credits: number | null
          total_debits: number | null
        }
        ComputedFields: never
        Relationships: []
      }
      income_statement_account_activity: {
        Row: {
          account_code: string | null
          account_id: string | null
          account_name: string | null
          account_subtype: string | null
          account_type: string | null
          accounting_period_id: string | null
          accounting_year_id: string | null
          credit: number | null
          debit: number | null
          journal_date: string | null
          journal_description: string | null
          journal_entry_id: string | null
          journal_line_id: string | null
          journal_number: string | null
          line_description: string | null
          line_number: number | null
          normal_balance: string | null
          period_code: string | null
          period_name: string | null
          posted_at: string | null
          posted_by: string | null
          signed_amount: number | null
          source_record_id: string | null
          source_schema: string | null
          source_table: string | null
          year_code: string | null
        }
        ComputedFields: never
        Relationships: [
          {
            foreignKeyName: "journal_entries_accounting_period_id_fkey"
            columns: ["accounting_period_id"]
            isOneToOne: false
            referencedRelation: "accounting_periods"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "journal_entries_accounting_year_id_fkey"
            columns: ["accounting_year_id"]
            isOneToOne: false
            referencedRelation: "accounting_years"
            referencedColumns: ["id"]
          },
        ]
      }
      income_statement_summary: {
        Row: {
          account_code: string | null
          account_id: string | null
          account_name: string | null
          account_subtype: string | null
          account_type: string | null
          first_transaction_date: string | null
          journal_count: number | null
          last_transaction_date: string | null
          net_amount: number | null
          normal_balance: string | null
          total_credits: number | null
          total_debits: number | null
          transaction_line_count: number | null
        }
        ComputedFields: never
        Relationships: []
      }
      invoice_financial_details: {
        Row: {
          academic_year: string | null
          admission_number: string | null
          class_name: string | null
          created_at: string | null
          due_date: string | null
          invoice_id: string | null
          invoice_items: Json | null
          invoice_number: string | null
          invoice_total: number | null
          issue_date: string | null
          item_count: number | null
          original_invoice_amount: number | null
          outstanding_balance: number | null
          payment_status: string | null
          student_id: string | null
          student_name: string | null
          term: string | null
          total_adjustments: number | null
          total_paid: number | null
        }
        ComputedFields: never
        Relationships: [
          {
            foreignKeyName: "invoices_student_id_fkey"
            columns: ["student_id"]
            isOneToOne: false
            referencedRelation: "student_financial_balances"
            referencedColumns: ["student_id"]
          },
          {
            foreignKeyName: "invoices_student_id_fkey"
            columns: ["student_id"]
            isOneToOne: false
            referencedRelation: "students"
            referencedColumns: ["id"]
          },
        ]
      }
      school_calendar_approved_instructional_days: {
        Row: {
          academic_term_id: string | null
          calendar_date: string | null
          calendar_day_id: string | null
          confirmation_id: string | null
          day_type: string | null
          reviewed_at: string | null
          reviewed_by: string | null
          teaching_report: string | null
        }
        ComputedFields: never
        Relationships: [
          {
            foreignKeyName: "school_calendar_days_academic_term_id_fkey"
            columns: ["academic_term_id"]
            isOneToOne: false
            referencedRelation: "academic_terms"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "school_calendar_days_academic_term_id_fkey"
            columns: ["academic_term_id"]
            isOneToOne: false
            referencedRelation: "tuition_income_recognition_schedule"
            referencedColumns: ["academic_term_id"]
          },
        ]
      }
      school_calendar_parent_events: {
        Row: {
          all_day: boolean | null
          description: string | null
          ends_at: string | null
          event_category: string | null
          id: string | null
          starts_at: string | null
          title: string | null
          updated_at: string | null
          venue: string | null
        }
        ComputedFields: never
        Insert: {
          all_day?: boolean | null
          description?: string | null
          ends_at?: string | null
          event_category?: string | null
          id?: string | null
          starts_at?: string | null
          title?: string | null
          updated_at?: string | null
          venue?: string | null
        }
        Update: {
          all_day?: boolean | null
          description?: string | null
          ends_at?: string | null
          event_category?: string | null
          id?: string | null
          starts_at?: string | null
          title?: string | null
          updated_at?: string | null
          venue?: string | null
        }
        Relationships: []
      }
      school_daily_collections: {
        Row: {
          collection_date: string | null
          number_of_payments: number | null
          payment_method: string | null
          total_received: number | null
        }
        ComputedFields: never
        Relationships: []
      }
      school_expense_category_summary: {
        Row: {
          category: string | null
          number_of_expenses: number | null
          total_spent: number | null
        }
        ComputedFields: never
        Relationships: []
      }
      school_expense_summary: {
        Row: {
          average_expense: number | null
          number_of_expenses: number | null
          total_expenditure: number | null
        }
        ComputedFields: never
        Relationships: []
      }
      school_fee_financial_summary: {
        Row: {
          payment_count: number | null
          students_with_charges: number | null
          total_allocated: number | null
          total_charges: number | null
          total_outstanding_fees: number | null
          total_received: number | null
          unallocated_payments: number | null
        }
        ComputedFields: never
        Relationships: []
      }
      school_monthly_expense_reports: {
        Row: {
          category: string | null
          expense_month: string | null
          number_of_expenses: number | null
          total_spent: number | null
        }
        ComputedFields: never
        Relationships: []
      }
      school_termly_fee_reports: {
        Row: {
          academic_year: string | null
          charge_category: string | null
          number_of_charges: number | null
          students_charged: number | null
          term: string | null
          total_charged: number | null
        }
        ComputedFields: never
        Relationships: []
      }
      student_financial_balances: {
        Row: {
          admission_number: string | null
          class_name: string | null
          full_name: string | null
          outstanding_balance: number | null
          student_id: string | null
          total_charges: number | null
          total_paid: number | null
        }
        ComputedFields: never
        Relationships: []
      }
      tuition_income_recognition_schedule: {
        Row: {
          academic_term_id: string | null
          academic_year: string | null
          adjusted_charge_amount: number | null
          adjustment_amount: number | null
          admission_number: string | null
          calendar_date: string | null
          calendar_day_id: string | null
          charge_id: string | null
          class_name: string | null
          confirmation_id: string | null
          daily_tuition_income: number | null
          original_amount: number | null
          planned_instructional_days: number | null
          reviewed_at: string | null
          student_id: string | null
          student_name: string | null
          teaching_report: string | null
          term: string | null
        }
        ComputedFields: never
        Relationships: [
          {
            foreignKeyName: "fee_charges_student_id_fkey"
            columns: ["student_id"]
            isOneToOne: false
            referencedRelation: "student_financial_balances"
            referencedColumns: ["student_id"]
          },
          {
            foreignKeyName: "fee_charges_student_id_fkey"
            columns: ["student_id"]
            isOneToOne: false
            referencedRelation: "students"
            referencedColumns: ["id"]
          },
        ]
      }
    }
    Functions: {
      activate_financial_commencement_date: {
        Args: { p_financial_commencement_date: string; p_notes?: string }
        Returns: string
      }
      can_view_class_timetable: {
        Args: { p_timetable_id: string }
        Returns: boolean
      }
      can_view_class_timetable_entry: {
        Args: { p_entry_id: string }
        Returns: boolean
      }
      can_view_combined_class_session: {
        Args: { p_session_id: string }
        Returns: boolean
      }
      create_abla_invoice: {
        Args: {
          p_academic_year: string
          p_due_date?: string
          p_fee_charge_ids: string[]
          p_issue_date?: string
          p_student_id: string
          p_term: string
        }
        Returns: Json
      }
      create_accounting_year_with_monthly_periods: {
        Args: {
          p_end_date: string
          p_start_date: string
          p_year_code: string
          p_year_name: string
        }
        Returns: Json
      }
      create_combined_class_timetable_session: {
        Args: {
          p_academic_term_id: string
          p_class_ids: string[]
          p_day_of_week: number
          p_lesson_ends_at: string
          p_lesson_note?: string
          p_lesson_starts_at: string
          p_period_id: string
          p_room_label?: string
          p_session_title: string
          p_staff_profile_id: string
        }
        Returns: string
      }
      create_fee_charge_batch: {
        Args: {
          p_academic_year: string
          p_amount: number
          p_batch_reference: string
          p_charge_category: string
          p_description: string
          p_due_date?: string
          p_target_class?: string
          p_target_student_ids?: string[]
          p_target_type: string
          p_term: string
        }
        Returns: Json
      }
      generate_abla_invoice_number: {
        Args: Record<PropertyKey, never>
        Returns: string
      }
      get_balance_sheet_as_at: {
        Args: { p_as_of_date: string }
        Returns: {
          account_code: string
          account_id: string
          account_name: string
          account_subtype: string
          account_type: string
          balance: number
          financial_year_code: string
          is_current_year_result: boolean
          reporting_date: string
        }[]
      }
      get_fee_account_mapping: {
        Args: { p_charge_category: string }
        Returns: {
          deferred_income_account_code: string
          income_account_code: string
          receivable_account_code: string
        }[]
      }
      get_payment_purpose_liability_account_code: {
        Args: { p_payment_purpose: string }
        Returns: string
      }
      has_prior_unprocessed_payment_event: {
        Args: { p_event_id: string; p_payment_id: string }
        Returns: boolean
      }
      has_staff_role: { Args: { required_roles: string[] }; Returns: boolean }
      is_accounting_source_excluded: {
        Args: { p_source_record_id: string; p_source_table: string }
        Returns: boolean
      }
      link_parent_account: {
        Args: { p_guardian_id: string; p_user_id: string }
        Returns: string
      }
      parent_portal_family_financial_summary: {
        Args: Record<PropertyKey, never>
        Returns: {
          admission_number: string
          class_name: string
          outstanding_balance: number
          student_id: string
          student_name: string
          total_charges: number
          total_paid: number
        }[]
      }
      parent_portal_mark_announcement_read: {
        Args: { p_announcement_id: string }
        Returns: boolean
      }
      parent_portal_my_announcements: {
        Args: Record<PropertyKey, never>
        Returns: {
          announcement_id: string
          body: string
          is_read: boolean
          published_at: string
          title: string
        }[]
      }
      parent_portal_my_children: {
        Args: Record<PropertyKey, never>
        Returns: {
          admission_number: string
          class_name: string
          date_of_birth: string
          enrolment_status: string
          full_name: string
          student_id: string
        }[]
      }
      parent_portal_my_invoices: {
        Args: Record<PropertyKey, never>
        Returns: {
          academic_year: string
          admission_number: string
          class_name: string
          due_date: string
          invoice_id: string
          invoice_items: Json
          invoice_number: string
          invoice_total: number
          issue_date: string
          outstanding_balance: number
          payment_status: string
          student_id: string
          student_name: string
          term: string
          total_paid: number
        }[]
      }
      parent_portal_my_message_threads: {
        Args: Record<PropertyKey, never>
        Returns: {
          last_message: string
          last_message_at: string
          status: string
          subject: string
          thread_id: string
          unread_count: number
          updated_at: string
        }[]
      }
      parent_portal_my_messages: {
        Args: { p_thread_id: string }
        Returns: {
          is_read: boolean
          message_body: string
          message_id: string
          sender_name: string
          sender_type: string
          sent_at: string
        }[]
      }
      parent_portal_my_notification_preferences: {
        Args: Record<PropertyKey, never>
        Returns: {
          sms_opt_in: boolean
          whatsapp_opt_in: boolean
        }[]
      }
      parent_portal_my_receipts: {
        Args: Record<PropertyKey, never>
        Returns: {
          children_and_allocations: Json
          net_payment: number
          original_amount: number
          payer_name: string
          payment_id: string
          payment_method: string
          receipt_number: string
          received_at: string
          refund_history: Json
          total_refunded: number
          transaction_reference: string
        }[]
      }
      parent_portal_send_message: {
        Args: { p_message_body: string; p_thread_id: string }
        Returns: string
      }
      parent_portal_set_notification_consent: {
        Args: { p_channel: string; p_opt_in: boolean }
        Returns: string
      }
      payment_reversal_total: {
        Args: { p_payment_id: string }
        Returns: number
      }
      post_journal_entry: {
        Args: { p_journal_entry_id: string }
        Returns: Json
      }
      process_accounting_allocation_reversals: {
        Args: { p_limit?: number }
        Returns: Json
      }
      process_accounting_fee_adjustments: {
        Args: { p_limit?: number }
        Returns: Json
      }
      process_accounting_fee_charges: {
        Args: { p_limit?: number }
        Returns: Json
      }
      process_accounting_payment_allocations: {
        Args: { p_limit?: number }
        Returns: Json
      }
      process_accounting_payment_receipts: {
        Args: { p_limit?: number }
        Returns: Json
      }
      process_accounting_payment_reversals: {
        Args: { p_limit?: number }
        Returns: Json
      }
      process_accounting_school_expenses: {
        Args: { p_limit?: number }
        Returns: Json
      }
      process_payment_correction: {
        Args: {
          p_allocation_id: string
          p_allocation_reversal_amount: number
          p_payment_id: string
          p_payment_reversal_amount: number
          p_reason: string
          p_reversal_type: string
        }
        Returns: Json
      }
      process_tuition_income_recognition_batch: {
        Args: { p_limit?: number }
        Returns: Json
      }
      process_tuition_income_recognition_snapshot: {
        Args: { p_snapshot_id: string }
        Returns: Json
      }
      record_fee_charge_adjustment: {
        Args: { p_amount: number; p_charge_id: string; p_reason: string }
        Returns: string
      }
      recover_stale_accounting_events: {
        Args: { p_limit?: number }
        Returns: Json
      }
      reverse_posted_journal: {
        Args: {
          p_original_journal_id: string
          p_reason: string
          p_reversal_date: string
          p_reversal_period_id: string
        }
        Returns: Json
      }
      review_lesson_plan: {
        Args: {
          p_decision: string
          p_feedback?: string
          p_lesson_plan_id: string
        }
        Returns: undefined
      }
      set_combined_class_timetable_session_status: {
        Args: { p_session_id: string; p_status: string }
        Returns: undefined
      }
      set_current_academic_term: { Args: { p_term_id: string }; Returns: Json }
      setup_fy2026_accounting_structure: {
        Args: Record<PropertyKey, never>
        Returns: Json
      }
      staff_attendance_check_in_manual: {
        Args: {
          p_calendar_day_id: string
          p_reason: string
          p_student_id: string
        }
        Returns: Json
      }
      staff_attendance_check_in_manual_gate_v1: {
        Args: {
          p_calendar_day_id: string
          p_reason: string
          p_station_id: string
          p_student_id: string
        }
        Returns: Json
      }
      staff_attendance_check_in_qr: {
        Args: { p_station_id: string; p_token_hash: string }
        Returns: Json
      }
      staff_attendance_check_out: {
        Args: { p_attendance_record_id: string; p_reason?: string }
        Returns: Json
      }
      staff_attendance_check_out_manual_gate_v1: {
        Args: {
          p_attendance_record_id: string
          p_reason?: string
          p_station_id: string
        }
        Returns: Json
      }
      staff_attendance_check_out_qr: {
        Args: { p_reason?: string; p_station_id: string; p_token_hash: string }
        Returns: Json
      }
      staff_attendance_dashboard_summary_v1: {
        Args: Record<PropertyKey, never>
        Returns: {
          active_pupils: number
          attendance_date: string
          classroom_absent: number
          classroom_confirmed: number
          classroom_other: number
          classroom_present: number
          departures: number
          gate_arrivals: number
          gate_late_arrivals: number
          instructional_day: boolean
        }[]
      }
      staff_attendance_discrepancy_report_v1: {
        Args: { p_end_date?: string; p_start_date?: string }
        Returns: {
          admission_number: string
          arrival_at: string
          arrival_method: string
          attendance_date: string
          attendance_record_id: string
          attendance_status: string
          class_name: string
          classroom_confirmed_at: string
          classroom_notes: string
          classroom_status: string
          classroom_teacher: string
          departure_at: string
          departure_method: string
          departure_operator: string
          discrepancy_description: string
          discrepancy_type: string
          gate_operator: string
          pupil_name: string
          record_reference: string
        }[]
      }
      staff_attendance_gate_departure_list_v1: {
        Args: { p_search?: string; p_station_id: string }
        Returns: {
          admission_number: string
          arrival_at: string
          attendance_record_id: string
          class_name: string
          pupil_name: string
        }[]
      }
      staff_attendance_station_operator_assign_v1: {
        Args: { p_staff_user_id: string; p_station_id: string }
        Returns: Json
      }
      staff_attendance_station_operator_revoke_v1: {
        Args: { p_assignment_id: string; p_reason: string }
        Returns: Json
      }
      staff_attendance_station_operators_list_v1: {
        Args: { p_station_id: string }
        Returns: {
          assigned_at: string
          assigned_by_name: string
          assignment_id: string
          revocation_reason: string
          revoked_at: string
          revoked_by_name: string
          staff_active: boolean
          staff_name: string
          staff_role: string
          staff_user_id: string
          station_id: string
          station_name: string
        }[]
      }
      staff_class_assignment_create_v1: {
        Args: {
          p_class_name: string
          p_effective_from: string
          p_effective_to?: string
          p_staff_user_id: string
        }
        Returns: Json
      }
      staff_class_assignment_revoke_v1: {
        Args: { p_assignment_id: string; p_reason: string }
        Returns: Json
      }
      staff_class_assignments_list_v1: {
        Args: { p_include_history?: boolean }
        Returns: {
          assigned_at: string
          assigned_by_name: string
          assignment_id: string
          assignment_status: string
          class_name: string
          effective_from: string
          effective_to: string
          revocation_reason: string
          revoked_at: string
          revoked_by_name: string
          staff_is_active: boolean
          staff_name: string
          staff_role: string
          staff_user_id: string
        }[]
      }
      staff_class_attendance_confirm_v1: {
        Args: {
          p_classroom_notes?: string
          p_classroom_status: string
          p_reason?: string
          p_student_id: string
        }
        Returns: Json
      }
      staff_class_attendance_roster_v1: {
        Args: Record<PropertyKey, never>
        Returns: {
          admission_number: string
          attendance_record_id: string
          attendance_status: string
          class_name: string
          classroom_confirmed_at: string
          classroom_notes: string
          classroom_status: string
          gate_arrival_at: string
          gate_arrival_method: string
          student_id: string
          student_name: string
        }[]
      }
      staff_get_attendance_settings: {
        Args: Record<PropertyKey, never>
        Returns: Json
      }
      staff_get_student_qr_credential_ciphertext: {
        Args: { p_student_id: string }
        Returns: {
          credential_id: string
          encrypted_token: string
          encryption_key_version: number
          encryption_nonce: string
          issued_at: string
          pupil_id: string
          token_hash: string
        }[]
      }
      staff_issue_student_qr_credential: {
        Args: { p_student_id: string }
        Returns: {
          credential_id: string
          issued_at: string
          pupil_id: string
          qr_token: string
        }[]
      }
      staff_link_guardian_to_student: {
        Args: {
          p_guardian: Json
          p_guardian_id: string
          p_is_primary: boolean
          p_student_id: string
        }
        Returns: Json
      }
      staff_portal_announcement_history: {
        Args: Record<PropertyKey, never>
        Returns: {
          announcement_id: string
          audience: string
          body: string
          published_at: string
          read_count: number
          recipient_count: number
          title: string
          unread_count: number
        }[]
      }
      staff_portal_announcement_readership: {
        Args: { p_announcement_id: string }
        Returns: {
          announcement_id: string
          guardian_id: string
          is_read: boolean
          parent_name: string
          parent_phone: string
          read_at: string
        }[]
      }
      staff_portal_message_inbox: {
        Args: Record<PropertyKey, never>
        Returns: {
          guardian_id: string
          last_message: string
          last_message_at: string
          parent_name: string
          parent_phone: string
          status: string
          subject: string
          thread_id: string
          updated_at: string
        }[]
      }
      staff_portal_my_messages: {
        Args: { p_thread_id: string }
        Returns: {
          is_read: boolean
          message_body: string
          message_id: string
          sender_name: string
          sender_type: string
          sent_at: string
        }[]
      }
      staff_portal_parent_directory: {
        Args: Record<PropertyKey, never>
        Returns: {
          guardian_id: string
          parent_name: string
          parent_phone: string
        }[]
      }
      staff_portal_preview_announcement_notifications: {
        Args: { p_announcement_id: string; p_channels?: string[] }
        Returns: {
          channel: string
          consented_without_phone: number
          eligible: number
          not_consented: number
          opted_in: number
          total_recipients: number
        }[]
      }
      staff_portal_publish_announcement: {
        Args: {
          p_audience?: string
          p_body: string
          p_guardian_ids?: string[]
          p_title: string
        }
        Returns: string
      }
      staff_portal_queue_announcement_notifications: {
        Args: { p_announcement_id: string; p_channels?: string[] }
        Returns: {
          cancelled: number
          channel: string
          delivered: number
          failed: number
          queued: number
          skipped: number
          submitted: number
          total_records: number
        }[]
      }
      staff_portal_record_notification_consent: {
        Args: {
          p_channel: string
          p_evidence_note: string
          p_guardian_id: string
          p_opt_in: boolean
        }
        Returns: string
      }
      staff_portal_send_message: {
        Args: { p_message_body: string; p_thread_id: string }
        Returns: string
      }
      staff_portal_start_parent_thread: {
        Args: {
          p_guardian_id: string
          p_message_body: string
          p_subject: string
        }
        Returns: string
      }
      staff_register_attendance_station: {
        Args: { p_assigned_staff_user_id: string; p_station_name: string }
        Returns: {
          assigned_staff_user_id: string
          registered_at: string
          station_id: string
          station_name: string
        }[]
      }
      staff_replace_student_qr_credential: {
        Args: { p_reason: string; p_student_id: string }
        Returns: {
          credential_id: string
          issued_at: string
          pupil_id: string
          qr_token: string
        }[]
      }
      staff_replace_student_qr_credential_encrypted: {
        Args: {
          p_encrypted_token: string
          p_encryption_nonce: string
          p_reason: string
          p_student_id: string
          p_token_hash: string
        }
        Returns: {
          credential_id: string
          issued_at: string
          pupil_id: string
        }[]
      }
      staff_report_card_attendance_summary_v1: {
        Args: { p_academic_term_id: string; p_student_id: string }
        Returns: {
          attendance_register_complete: boolean
          days_present: number
          days_recorded: number
          total_school_days: number
        }[]
      }
      staff_revoke_student_qr_credential: {
        Args: { p_reason: string; p_student_id: string }
        Returns: number
      }
      staff_save_student_registration: {
        Args: {
          p_guardian?: Json
          p_guardian_id?: string
          p_student: Json
          p_student_id?: string
        }
        Returns: Json
      }
      staff_save_student_registration_two_parents: {
        Args: {
          p_father?: Json
          p_father_id?: string
          p_mother?: Json
          p_mother_id?: string
          p_student: Json
          p_student_id?: string
        }
        Returns: Json
      }
      staff_store_student_qr_credential: {
        Args: {
          p_encrypted_token: string
          p_encryption_nonce: string
          p_student_id: string
          p_token_hash: string
        }
        Returns: {
          credential_id: string
          issued_at: string
          pupil_id: string
        }[]
      }
      staff_update_attendance_settings: {
        Args: {
          p_end_time: string
          p_late_after_minutes: number
          p_start_time: string
        }
        Returns: Json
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
  abla_private: {
    Enums: {},
  },
  public: {
    Enums: {},
  },
} as const
