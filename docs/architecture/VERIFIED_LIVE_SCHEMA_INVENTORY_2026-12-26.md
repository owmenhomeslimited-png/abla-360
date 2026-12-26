# ABLA 360 verified live schema inventory — 26 December 2026

## Purpose and limits

This is a read-only catalogue snapshot of the live Supabase project, prepared to support recovery of historical migration sources. It is **not** a replacement for the missing historical SQL, not an executable baseline, and not proof of the exact order in which objects were created.

Project: `ffpxqqwtxfffmvmacweo` (ABLA 360 production).

## Catalogue totals

| Object | Count |
|---|---:|
| Tables in `public` and `abla_private` | 70 |
| Tables with row-level security enabled | 70 |
| RLS policies | 118 |
| Non-internal triggers | 101 |
| Table constraints | 481 |
| Functions in `public` | 129 |
| Functions in `abla_private` | 3 |
| Applied Supabase migration records | 36 |
| SQL migration files on repository `main` at snapshot | 16 |

Counts are from read-only catalogue queries and the Supabase migration list. The schema list call also returned column definitions, primary keys and foreign-key relationships. No production records or schema were changed.

## Objects relevant to the unrecovered migration areas

### Attendance and gate

- `abla_private.attendance_stations`
- `abla_private.attendance_records`
- `abla_private.attendance_record_events`
- `abla_private.attendance_settings`
- `abla_private.attendance_station_operators`
- `abla_private.class_teacher_assignments`
- `abla_private.class_master`

### Live Desk / communications

- `public.live_desk_system_messages`
- `public.live_desk_management_messages`
- `public.parent_message_threads`
- `public.parent_messages`
- `public.parent_message_reads`

### Academic foundations and curriculum

- `public.academic_terms`
- `public.academic_classes`
- `public.curriculum_frameworks`
- `public.curriculum_subjects`
- `public.class_subjects`
- `public.academic_class_teacher_assignments`
- `public.academic_subject_teacher_assignments`

### Timetable and combined classes

- `public.school_timetable_periods`
- `public.class_timetables`
- `public.class_timetable_entries`
- `public.combined_class_timetable_sessions`
- `public.combined_class_timetable_classes`

### Lesson planning

- `public.lesson_plans`
- `public.lesson_plan_reviews`

### Primary assessment/report cards (present in later recovered repository migrations)

- `public.academic_assessment_configs`
- `public.academic_subject_results`
- `public.academic_report_card_details`

The list above is a focused subset of the 70 live tables; it does not purport to be a complete schema dump.

## Recovery interpretation

The catalogue confirms that the missing migration families have live schema objects in production. It does **not** reveal the exact historical SQL, original object definitions at creation time, migration transaction boundaries, comments, grants, policies as they existed at each historical step, or whether a later migration altered an object.

A valid recovery process still needs original migration files or a carefully reviewed baseline derived from a complete schema export. The inventory here can help scope that work but must not be used to fabricate historical migrations.

## Safety

- Read-only queries only; no schema or data writes were performed.
- No migration repair, push, reset, or ledger edits were performed.
- No additional Supabase branch or paid resource was created.
- Do not use this inventory as a substitute for an isolated rebuild and schema-diff validation.
