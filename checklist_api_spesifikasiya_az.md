# Checklist Uyğunluq API Spesifikasiyası (Azərbaycan dili)

## Məqsəd
Bu sənəd əvvəlki sistem (SETS) ilə inteqrasiya üçün iki API-ni və onların relational DB tərəfində tələb olunan cədvəl strukturunu təsvir edir.

İnteqrasiya axını:
1. İstifadəçi mobil tətbiqdə checklist doldurur.
2. Sizin backend həmin checklist nəticəsini SETS tərəfinin qəbul API-sinə göndərir.
3. Analitika paneli üçün sizin backend SETS tərəfinin analitika API-sindən məlumat çəkir.

## API 1: Checklist Göndərmə (Ingestion API)

### Endpoint
`POST /api/v1/checklists/submissions`

### Məqsəd
Tamamlanmış checklist submission-u qəbul etmək.

### Header-lar
- `Authorization: Bearer <token>`
- `X-Idempotency-Key: <unikal-açar>`
- `X-Request-Id: <izləmə-id>`
- `Content-Type: application/json`

### Request Body (nümunə)
```json
{
  "submission_id": "2f0b9f83-5f6f-4ec8-a8da-9a857f1da4df",
  "organization_id": "org_001",
  "site_id": "site_istanbul_01",
  "template_code": "hse_daily_safety",
  "template_version": "3",
  "submitted_at_utc": "2026-04-08T09:30:00Z",
  "submitted_by_user_id": "user_245",
  "status": "completed",
  "total_score": 83,
  "max_score": 100,
  "answers": [
    {
      "question_code": "fire_extinguisher_check",
      "answer_type": "boolean",
      "answer_value": true,
      "score": 5,
      "is_non_compliant": false,
      "comment": "Yoxlama normaldır",
      "evidence_urls": [
        "https://cdn.example.com/evidence/abc123.jpg"
      ]
    },
    {
      "question_code": "ppe_usage",
      "answer_type": "choice",
      "answer_value": "partial",
      "score": 2,
      "is_non_compliant": true,
      "comment": "2 işçidə PPE tam deyildi"
    }
  ]
}
```

### Response
- `201 Created` – yeni submission qəbul edildi
- `200 OK` + `duplicate=true` – eyni `X-Idempotency-Key` artıq emal olunub
- `400 Bad Request` – validasiya xətası
- `401/403` – autentifikasiya/avtorizasiya xətası

### Biznes qaydaları
- `template_code + template_version` tanınmırsa reject edilməlidir.
- Bütün tarixlər UTC formatında saxlanmalıdır.
- Idempotency mütləqdir (təkrar göndərmələrdə duplicate yaratmamaq üçün).

---

## API 2: Analitika Məlumatı Oxuma (Read API)

### Endpoint
`GET /api/v1/analytics/checklists`

### Məqsəd
Dashboard üçün agregasiya olunmuş checklist metriklərini qaytarmaq.

### Query Parametrlər
- `from_utc` (məs: `2026-04-01T00:00:00Z`)
- `to_utc` (məs: `2026-04-30T23:59:59Z`)
- `organization_id`
- `site_id` (optional)
- `template_code` (optional)
- `group_by` (`day | week | month | site | template`)
- `page_size` və `cursor` (böyük dataset üçün)

### Response (nümunə)
```json
{
  "from_utc": "2026-04-01T00:00:00Z",
  "to_utc": "2026-04-30T23:59:59Z",
  "group_by": "day",
  "rows": [
    {
      "period_start_utc": "2026-04-08T00:00:00Z",
      "period_end_utc": "2026-04-08T23:59:59Z",
      "submitted_count": 124,
      "completed_count": 120,
      "non_compliant_count": 19,
      "compliance_rate": 0.846,
      "avg_score": 81.7
    }
  ],
  "next_cursor": null
}
```

### Tövsiyə olunan əlavə endpoint
`GET /api/v1/checklists/submissions?updated_since_utc=...&cursor=...`

Bu endpoint xam (raw) məlumatı incremental sinxronizasiya üçün faydalıdır.

---

## DB tərəfində yaradılmalı cədvəllər (SETS tərəfi)

### 1) `checklist_templates`
- `id` (PK)
- `template_code` (UNIQUE)
- `name`
- `is_active`
- `created_at_utc`

### 2) `checklist_template_versions`
- `id` (PK)
- `template_id` (FK -> checklist_templates.id)
- `version_number`
- `schema_json` (sual strukturu)
- `published_at_utc`
- UNIQUE (`template_id`, `version_number`)

### 3) `checklist_submissions`
- `id` (PK)
- `external_submission_id` (UNIQUE) — sizin sistemdən gələn `submission_id`
- `organization_id`
- `site_id`
- `template_id` (FK)
- `template_version_id` (FK)
- `submitted_by_user_id`
- `submitted_at_utc`
- `status`
- `total_score`
- `max_score`
- `idempotency_key` (UNIQUE)
- `created_at_utc`
- `updated_at_utc`

### 4) `checklist_submission_answers`
- `id` (PK)
- `submission_id` (FK -> checklist_submissions.id)
- `question_code`
- `answer_type`
- `answer_value_text`
- `answer_value_numeric`
- `answer_value_boolean`
- `answer_value_json`
- `score`
- `is_non_compliant`
- `comment`
- `created_at_utc`

### 5) `checklist_answer_evidence` (optional)
- `id` (PK)
- `answer_id` (FK -> checklist_submission_answers.id)
- `file_url`
- `file_type`
- `created_at_utc`

### İndekslər
- `checklist_submissions(submitted_at_utc)`
- `checklist_submissions(organization_id, site_id, submitted_at_utc)`
- `checklist_submissions(template_id, submitted_at_utc)`
- `checklist_submission_answers(submission_id)`
- UNIQUE: `external_submission_id`
- UNIQUE: `idempotency_key`

---

## Təhlükəsizlik və Windows Defender qeydi

Əgər onlar Windows server istifadə edirlərsə:
- TLS 1.2+ məcburi olsun.
- API autentifikasiyası üçün OAuth2 (Client Credentials) və ya rotasiya olunan API Key istifadə edilsin.
- Windows Defender Firewall-da yalnız lazımi portlar açılsın.
- Mümkünsə Microsoft Defender for Endpoint aktiv edilsin.
- İnternetə açıq servislər API Gateway/WAF arxasında olsun.
- Rate limiting, IP allowlist və audit log tətbiq olunsun.
- DB və backup-lar şifrələnmiş saxlanılsın.

Qeyd: Windows Defender tək başına API təhlükəsizliyi üçün kifayət deyil; gateway/WAF və güclü auth siyasəti mütləqdir.

---

## Qeyri-funksional tələblər
- API versiyalama: `/api/v1`
- Idempotent ingestion
- Paginasiya və cursor-based oxuma
- UTC timezone standartı
- SLA hədəfi (məsələn, analytics endpoint üçün P95 < 500ms)
- Retention siyasəti (məsələn, 3-5 il checklist tarixçəsi)

---

## Qısa inteqrasiya müqaviləsi
- Sizin sistem `POST /checklists/submissions` endpoint-ə yazır.
- Sizin sistem `GET /analytics/checklists` endpoint-dən oxuyur.
- SETS tərəfi relational DB-də yuxarıdakı cədvəlləri saxlayır.
- Hər iki tərəf request/response schema və error kodlarını əvvəlcədən razılaşdırır.
