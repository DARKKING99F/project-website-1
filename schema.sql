-- SQLite 3.37+ schema. Store timestamps as ISO-8601 UTC text (for example 2026-12-08T10:30:00Z).
-- Store money as integer satang and leave quantities as integer half-day units.
-- PRAGMA foreign_keys must also be enabled on EVERY application connection.
PRAGMA foreign_keys = ON;
PRAGMA journal_mode = WAL;

CREATE TABLE IF NOT EXISTS schema_migrations (
  version INTEGER PRIMARY KEY,
  name TEXT NOT NULL,
  applied_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ','now'))
) STRICT;

CREATE TABLE IF NOT EXISTS departments (
  id INTEGER PRIMARY KEY,
  name TEXT NOT NULL UNIQUE,
  created_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ','now'))
) STRICT;

CREATE TABLE IF NOT EXISTS branches (
  id INTEGER PRIMARY KEY,
  name TEXT NOT NULL UNIQUE,
  address TEXT,
  latitude REAL CHECK(latitude IS NULL OR latitude BETWEEN -90 AND 90),
  longitude REAL CHECK(longitude IS NULL OR longitude BETWEEN -180 AND 180),
  created_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ','now'))
) STRICT;

CREATE TABLE IF NOT EXISTS positions (
  id INTEGER PRIMARY KEY,
  title TEXT NOT NULL UNIQUE,
  created_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ','now'))
) STRICT;

CREATE TABLE IF NOT EXISTS leave_types (
  id INTEGER PRIMARY KEY,
  code TEXT NOT NULL UNIQUE,
  name_th TEXT NOT NULL,
  requires_medical_certificate INTEGER NOT NULL DEFAULT 0 CHECK(requires_medical_certificate IN (0,1)),
  paid INTEGER NOT NULL DEFAULT 1 CHECK(paid IN (0,1)),
  active INTEGER NOT NULL DEFAULT 1 CHECK(active IN (0,1))
) STRICT;

CREATE TABLE IF NOT EXISTS document_types (
  id INTEGER PRIMARY KEY,
  code TEXT NOT NULL UNIQUE,
  name_th TEXT NOT NULL,
  retention_years INTEGER CHECK(retention_years IS NULL OR retention_years >= 0),
  active INTEGER NOT NULL DEFAULT 1 CHECK(active IN (0,1))
) STRICT;

CREATE TABLE IF NOT EXISTS employees (
  id INTEGER PRIMARY KEY,
  employee_code TEXT NOT NULL UNIQUE,
  first_name TEXT NOT NULL,
  last_name TEXT NOT NULL,
  first_name_en TEXT,
  last_name_en TEXT,
  nickname TEXT,
  email TEXT UNIQUE,
  phone TEXT,
  job_title TEXT NOT NULL,
  position_id INTEGER REFERENCES positions(id) ON DELETE SET NULL,
  department_id INTEGER REFERENCES departments(id) ON DELETE SET NULL,
  branch_id INTEGER REFERENCES branches(id) ON DELETE SET NULL,
  manager_id INTEGER REFERENCES employees(id) ON DELETE SET NULL,
  employment_type TEXT NOT NULL CHECK(employment_type IN ('full_time','part_time','contract','temporary','intern')),
  probation_end_date TEXT CHECK(probation_end_date IS NULL OR date(probation_end_date) IS NOT NULL),
  status TEXT NOT NULL DEFAULT 'active' CHECK(status IN ('active','on_leave','resigned','terminated')),
  start_date TEXT NOT NULL CHECK(date(start_date) IS NOT NULL),
  end_date TEXT CHECK(end_date IS NULL OR date(end_date) IS NOT NULL),
  base_salary_satang INTEGER NOT NULL DEFAULT 0 CHECK(base_salary_satang >= 0),
  created_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ','now')),
  updated_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ','now')),
  CHECK(manager_id IS NULL OR manager_id <> id),
  CHECK(end_date IS NULL OR end_date >= start_date)
) STRICT;

CREATE TABLE IF NOT EXISTS users (
  id INTEGER PRIMARY KEY,
  employee_id INTEGER NOT NULL UNIQUE REFERENCES employees(id) ON DELETE RESTRICT,
  email TEXT NOT NULL UNIQUE,
  password_hash TEXT NOT NULL,
  role TEXT NOT NULL CHECK(role IN ('admin','hr','manager','employee')),
  is_active INTEGER NOT NULL DEFAULT 1 CHECK(is_active IN (0,1)),
  last_login_at TEXT,
  failed_login_count INTEGER NOT NULL DEFAULT 0 CHECK(failed_login_count >= 0),
  locked_until TEXT,
  must_change_password INTEGER NOT NULL DEFAULT 0 CHECK(must_change_password IN (0,1)),
  mfa_enabled INTEGER NOT NULL DEFAULT 0 CHECK(mfa_enabled IN (0,1)),
  created_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ','now'))
) STRICT;

CREATE TABLE IF NOT EXISTS employee_emergency_contacts (
  id INTEGER PRIMARY KEY,
  employee_id INTEGER NOT NULL REFERENCES employees(id) ON DELETE RESTRICT,
  name TEXT NOT NULL,
  relationship TEXT NOT NULL,
  phone TEXT NOT NULL,
  created_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ','now'))
) STRICT;

CREATE TABLE IF NOT EXISTS salary_history (
  id INTEGER PRIMARY KEY,
  employee_id INTEGER NOT NULL REFERENCES employees(id) ON DELETE RESTRICT,
  salary_satang INTEGER NOT NULL CHECK(salary_satang >= 0),
  effective_from TEXT NOT NULL CHECK(date(effective_from) IS NOT NULL),
  reason TEXT NOT NULL,
  changed_by INTEGER REFERENCES users(id) ON DELETE SET NULL,
  created_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ','now')),
  UNIQUE(employee_id, effective_from)
) STRICT;

CREATE TABLE IF NOT EXISTS employee_documents (
  id INTEGER PRIMARY KEY,
  employee_id INTEGER NOT NULL REFERENCES employees(id) ON DELETE RESTRICT,
  document_type_id INTEGER NOT NULL REFERENCES document_types(id) ON DELETE RESTRICT,
  storage_key TEXT NOT NULL,
  expires_on TEXT CHECK(expires_on IS NULL OR date(expires_on) IS NOT NULL),
  uploaded_by INTEGER REFERENCES users(id) ON DELETE SET NULL,
  created_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ','now')),
  deleted_at TEXT,
  deletion_reason TEXT
) STRICT;

CREATE TABLE IF NOT EXISTS shifts (
  id INTEGER PRIMARY KEY,
  name TEXT NOT NULL UNIQUE,
  start_time TEXT NOT NULL CHECK(time(start_time) IS NOT NULL),
  end_time TEXT NOT NULL CHECK(time(end_time) IS NOT NULL),
  active INTEGER NOT NULL DEFAULT 1 CHECK(active IN (0,1))
) STRICT;

CREATE TABLE IF NOT EXISTS employee_shifts (
  id INTEGER PRIMARY KEY,
  employee_id INTEGER NOT NULL REFERENCES employees(id) ON DELETE RESTRICT,
  shift_id INTEGER NOT NULL REFERENCES shifts(id) ON DELETE RESTRICT,
  effective_from TEXT NOT NULL CHECK(date(effective_from) IS NOT NULL),
  effective_to TEXT CHECK(effective_to IS NULL OR date(effective_to) IS NOT NULL),
  CHECK(effective_to IS NULL OR effective_to >= effective_from)
) STRICT;

CREATE TABLE IF NOT EXISTS holidays (
  holiday_date TEXT PRIMARY KEY CHECK(date(holiday_date) IS NOT NULL),
  name TEXT NOT NULL,
  branch_id INTEGER REFERENCES branches(id) ON DELETE CASCADE
) STRICT;

CREATE TABLE IF NOT EXISTS time_punches (
  id INTEGER PRIMARY KEY,
  employee_id INTEGER NOT NULL REFERENCES employees(id) ON DELETE RESTRICT,
  punched_at TEXT NOT NULL CHECK(strftime('%Y-%m-%dT%H:%M:%fZ',punched_at) IS NOT NULL),
  punch_type TEXT NOT NULL CHECK(punch_type IN ('in','out','break_start','break_end')),
  source TEXT NOT NULL CHECK(source IN ('device','gps','manual','import')),
  branch_id INTEGER REFERENCES branches(id) ON DELETE SET NULL,
  latitude REAL CHECK(latitude IS NULL OR latitude BETWEEN -90 AND 90),
  longitude REAL CHECK(longitude IS NULL OR longitude BETWEEN -180 AND 180),
  recorded_by INTEGER REFERENCES users(id) ON DELETE SET NULL,
  created_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ','now'))
) STRICT;

CREATE TABLE IF NOT EXISTS attendance (
  id INTEGER PRIMARY KEY,
  employee_id INTEGER NOT NULL REFERENCES employees(id) ON DELETE RESTRICT,
  work_date TEXT NOT NULL CHECK(date(work_date) IS NOT NULL),
  clock_in TEXT CHECK(clock_in IS NULL OR strftime('%Y-%m-%dT%H:%M:%fZ',clock_in) IS NOT NULL),
  clock_out TEXT CHECK(clock_out IS NULL OR strftime('%Y-%m-%dT%H:%M:%fZ',clock_out) IS NOT NULL),
  branch_id INTEGER REFERENCES branches(id) ON DELETE SET NULL,
  late_minutes INTEGER NOT NULL DEFAULT 0 CHECK(late_minutes >= 0),
  overtime_minutes INTEGER NOT NULL DEFAULT 0 CHECK(overtime_minutes >= 0),
  overtime_status TEXT NOT NULL DEFAULT 'not_submitted' CHECK(overtime_status IN ('not_submitted','pending','approved','rejected')),
  correction_reason TEXT,
  corrected_by INTEGER REFERENCES users(id) ON DELETE SET NULL,
  created_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ','now')),
  updated_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ','now')),
  UNIQUE(employee_id, work_date),
  CHECK(clock_in IS NULL OR clock_out IS NULL OR julianday(clock_out) > julianday(clock_in))
) STRICT;

CREATE TABLE IF NOT EXISTS attendance_corrections (
  id INTEGER PRIMARY KEY,
  attendance_id INTEGER NOT NULL REFERENCES attendance(id) ON DELETE RESTRICT,
  old_clock_in TEXT,
  old_clock_out TEXT,
  new_clock_in TEXT,
  new_clock_out TEXT,
  reason TEXT NOT NULL,
  changed_by INTEGER REFERENCES users(id) ON DELETE SET NULL,
  created_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ','now'))
) STRICT;

CREATE TABLE IF NOT EXISTS leave_balances (
  id INTEGER PRIMARY KEY,
  employee_id INTEGER NOT NULL REFERENCES employees(id) ON DELETE RESTRICT,
  leave_type_id INTEGER NOT NULL REFERENCES leave_types(id) ON DELETE RESTRICT,
  leave_year INTEGER NOT NULL CHECK(leave_year BETWEEN 1900 AND 2200),
  entitled_half_days INTEGER NOT NULL DEFAULT 0 CHECK(entitled_half_days >= 0),
  UNIQUE(employee_id, leave_type_id, leave_year)
) STRICT;

CREATE TABLE IF NOT EXISTS leave_requests (
  id INTEGER PRIMARY KEY,
  employee_id INTEGER NOT NULL REFERENCES employees(id) ON DELETE RESTRICT,
  leave_type_id INTEGER NOT NULL REFERENCES leave_types(id) ON DELETE RESTRICT,
  start_date TEXT NOT NULL CHECK(date(start_date) IS NOT NULL),
  end_date TEXT NOT NULL CHECK(date(end_date) IS NOT NULL AND end_date >= start_date),
  half_day INTEGER NOT NULL DEFAULT 0 CHECK(half_day IN (0,1)),
  half_day_period TEXT CHECK(half_day_period IS NULL OR half_day_period IN ('morning','afternoon')),
  reason TEXT,
  status TEXT NOT NULL DEFAULT 'pending' CHECK(status IN ('pending','approved','rejected','cancelled')),
  reviewed_by INTEGER REFERENCES users(id) ON DELETE SET NULL,
  reviewed_at TEXT,
  manager_comment TEXT,
  created_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ','now')),
  CHECK((half_day=0 AND half_day_period IS NULL) OR (half_day=1 AND start_date=end_date AND half_day_period IS NOT NULL))
) STRICT;

CREATE TABLE IF NOT EXISTS leave_request_year_allocations (
  leave_request_id INTEGER NOT NULL REFERENCES leave_requests(id) ON DELETE CASCADE,
  leave_year INTEGER NOT NULL CHECK(leave_year BETWEEN 1900 AND 2200),
  half_days INTEGER NOT NULL CHECK(half_days > 0),
  PRIMARY KEY(leave_request_id, leave_year)
) STRICT;

CREATE TABLE IF NOT EXISTS leave_attachments (
  id INTEGER PRIMARY KEY,
  leave_request_id INTEGER NOT NULL REFERENCES leave_requests(id) ON DELETE RESTRICT,
  storage_key TEXT NOT NULL,
  uploaded_by INTEGER REFERENCES users(id) ON DELETE SET NULL,
  created_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ','now'))
) STRICT;

CREATE TABLE IF NOT EXISTS payroll_runs (
  id INTEGER PRIMARY KEY,
  period TEXT NOT NULL UNIQUE CHECK(length(period)=7 AND substr(period,5,1)='-' AND substr(period,1,4) GLOB '[0-9][0-9][0-9][0-9]' AND substr(period,6,2) BETWEEN '01' AND '12'),
  status TEXT NOT NULL DEFAULT 'draft' CHECK(status IN ('draft','review','approved','released','void')),
  released_at TEXT CHECK(released_at IS NULL OR strftime('%Y-%m-%dT%H:%M:%fZ',released_at) IS NOT NULL),
  created_by INTEGER REFERENCES users(id) ON DELETE SET NULL,
  created_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ','now')),
  CHECK((status='released' AND released_at IS NOT NULL) OR (status<>'released' AND released_at IS NULL))
) STRICT;

CREATE TABLE IF NOT EXISTS payslips (
  id INTEGER PRIMARY KEY,
  payroll_run_id INTEGER NOT NULL REFERENCES payroll_runs(id) ON DELETE RESTRICT,
  employee_id INTEGER NOT NULL REFERENCES employees(id) ON DELETE RESTRICT,
  base_salary_satang INTEGER NOT NULL CHECK(base_salary_satang >= 0),
  overtime_pay_satang INTEGER NOT NULL DEFAULT 0 CHECK(overtime_pay_satang >= 0),
  commission_satang INTEGER NOT NULL DEFAULT 0 CHECK(commission_satang >= 0),
  allowances_satang INTEGER NOT NULL DEFAULT 0 CHECK(allowances_satang >= 0),
  deductions_satang INTEGER NOT NULL DEFAULT 0 CHECK(deductions_satang >= 0),
  net_pay_satang INTEGER NOT NULL CHECK(net_pay_satang >= 0),
  UNIQUE(payroll_run_id, employee_id),
  CHECK(net_pay_satang = base_salary_satang + overtime_pay_satang + commission_satang + allowances_satang - deductions_satang)
) STRICT;

CREATE TABLE IF NOT EXISTS payslip_items (
  id INTEGER PRIMARY KEY,
  payslip_id INTEGER NOT NULL REFERENCES payslips(id) ON DELETE RESTRICT,
  item_type TEXT NOT NULL CHECK(item_type IN ('earning','deduction')),
  code TEXT NOT NULL,
  description TEXT NOT NULL,
  amount_satang INTEGER NOT NULL CHECK(amount_satang > 0),
  created_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ','now'))
) STRICT;

CREATE TABLE IF NOT EXISTS issues (
  id INTEGER PRIMARY KEY,
  reporter_id INTEGER REFERENCES employees(id) ON DELETE SET NULL,
  branch_id INTEGER REFERENCES branches(id) ON DELETE SET NULL,
  category TEXT NOT NULL,
  title TEXT NOT NULL,
  description TEXT,
  priority TEXT NOT NULL DEFAULT 'medium' CHECK(priority IN ('low','medium','high','urgent')),
  status TEXT NOT NULL DEFAULT 'submitted' CHECK(status IN ('submitted','acknowledged','in_progress','resolved','closed')),
  confidential INTEGER NOT NULL DEFAULT 0 CHECK(confidential IN (0,1)),
  assignee_id INTEGER REFERENCES users(id) ON DELETE SET NULL,
  resolution_notes TEXT,
  created_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ','now')),
  resolved_at TEXT CHECK(resolved_at IS NULL OR strftime('%Y-%m-%dT%H:%M:%fZ',resolved_at) IS NOT NULL),
  CHECK((status IN ('resolved','closed') AND resolved_at IS NOT NULL) OR (status NOT IN ('resolved','closed') AND resolved_at IS NULL))
) STRICT;

CREATE TABLE IF NOT EXISTS issue_comments (
  id INTEGER PRIMARY KEY,
  issue_id INTEGER NOT NULL REFERENCES issues(id) ON DELETE RESTRICT,
  author_user_id INTEGER REFERENCES users(id) ON DELETE SET NULL,
  author_snapshot TEXT NOT NULL,
  comment TEXT NOT NULL,
  confidential INTEGER NOT NULL DEFAULT 0 CHECK(confidential IN (0,1)),
  created_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ','now'))
) STRICT;

CREATE TABLE IF NOT EXISTS issue_status_history (
  id INTEGER PRIMARY KEY,
  issue_id INTEGER NOT NULL REFERENCES issues(id) ON DELETE RESTRICT,
  old_status TEXT CHECK(old_status IS NULL OR old_status IN ('submitted','acknowledged','in_progress','resolved','closed')),
  new_status TEXT NOT NULL CHECK(new_status IN ('submitted','acknowledged','in_progress','resolved','closed')),
  changed_by INTEGER REFERENCES users(id) ON DELETE SET NULL,
  changed_by_snapshot TEXT NOT NULL,
  note TEXT,
  created_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ','now'))
) STRICT;

CREATE TABLE IF NOT EXISTS audit_logs (
  id INTEGER PRIMARY KEY,
  actor_user_id INTEGER REFERENCES users(id) ON DELETE SET NULL,
  actor_email TEXT NOT NULL,
  action TEXT NOT NULL,
  entity_type TEXT NOT NULL,
  entity_id TEXT,
  old_value_json TEXT,
  new_value_json TEXT,
  metadata_json TEXT,
  ip_address TEXT,
  created_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ','now'))
) STRICT;

-- Refuse overlapping requests for the same employee; approvals and pending requests both reserve the dates.
CREATE TRIGGER IF NOT EXISTS trg_leave_requests_no_overlap_insert
BEFORE INSERT ON leave_requests
WHEN NEW.status IN ('pending','approved') AND EXISTS (
  SELECT 1 FROM leave_requests r
  WHERE r.employee_id=NEW.employee_id AND r.status IN ('pending','approved')
    AND NEW.start_date <= r.end_date AND NEW.end_date >= r.start_date
)
BEGIN SELECT RAISE(ABORT,'overlapping leave request'); END;

CREATE TRIGGER IF NOT EXISTS trg_leave_requests_no_overlap_update
BEFORE UPDATE OF employee_id,start_date,end_date,status ON leave_requests
WHEN NEW.status IN ('pending','approved') AND EXISTS (
  SELECT 1 FROM leave_requests r
  WHERE r.employee_id=NEW.employee_id AND r.id<>NEW.id AND r.status IN ('pending','approved')
    AND NEW.start_date <= r.end_date AND NEW.end_date >= r.start_date
)
BEGIN SELECT RAISE(ABORT,'overlapping leave request'); END;

-- A released payroll run and its payslips are immutable. Corrections belong in a later run.
CREATE TRIGGER IF NOT EXISTS trg_payslips_no_update_after_release
BEFORE UPDATE ON payslips
WHEN EXISTS (SELECT 1 FROM payroll_runs r WHERE r.id=OLD.payroll_run_id AND r.released_at IS NOT NULL)
BEGIN SELECT RAISE(ABORT,'released payslip is immutable'); END;
CREATE TRIGGER IF NOT EXISTS trg_payslips_no_delete_after_release
BEFORE DELETE ON payslips
WHEN EXISTS (SELECT 1 FROM payroll_runs r WHERE r.id=OLD.payroll_run_id AND r.released_at IS NOT NULL)
BEGIN SELECT RAISE(ABORT,'released payslip is immutable'); END;
CREATE TRIGGER IF NOT EXISTS trg_payslip_items_no_insert_after_release
BEFORE INSERT ON payslip_items
WHEN EXISTS (SELECT 1 FROM payslips p JOIN payroll_runs r ON r.id=p.payroll_run_id WHERE p.id=NEW.payslip_id AND r.released_at IS NOT NULL)
BEGIN SELECT RAISE(ABORT,'released payslip is immutable'); END;
CREATE TRIGGER IF NOT EXISTS trg_payslip_items_no_update_after_release
BEFORE UPDATE ON payslip_items
WHEN EXISTS (SELECT 1 FROM payslips p JOIN payroll_runs r ON r.id=p.payroll_run_id WHERE p.id=OLD.payslip_id AND r.released_at IS NOT NULL)
BEGIN SELECT RAISE(ABORT,'released payslip is immutable'); END;
CREATE TRIGGER IF NOT EXISTS trg_payslip_items_no_delete_after_release
BEFORE DELETE ON payslip_items
WHEN EXISTS (SELECT 1 FROM payslips p JOIN payroll_runs r ON r.id=p.payroll_run_id WHERE p.id=OLD.payslip_id AND r.released_at IS NOT NULL)
BEGIN SELECT RAISE(ABORT,'released payslip is immutable'); END;
CREATE TRIGGER IF NOT EXISTS trg_released_run_no_unrelease
BEFORE UPDATE OF released_at ON payroll_runs
WHEN OLD.released_at IS NOT NULL AND NEW.released_at IS NULL
BEGIN SELECT RAISE(ABORT,'released payroll run cannot be reopened'); END;
CREATE TRIGGER IF NOT EXISTS trg_released_run_no_delete
BEFORE DELETE ON payroll_runs
WHEN OLD.released_at IS NOT NULL
BEGIN SELECT RAISE(ABORT,'released payroll run cannot be deleted'); END;

-- Audit records are append-only; retain actor_email even if an account is later deactivated or removed.
CREATE TRIGGER IF NOT EXISTS trg_audit_logs_no_update
BEFORE UPDATE ON audit_logs BEGIN SELECT RAISE(ABORT,'audit logs are immutable'); END;
CREATE TRIGGER IF NOT EXISTS trg_audit_logs_no_delete
BEFORE DELETE ON audit_logs BEGIN SELECT RAISE(ABORT,'audit logs are immutable'); END;

-- Keep updated_at current for direct SQL updates as well as application updates.
CREATE TRIGGER IF NOT EXISTS trg_employees_updated_at
AFTER UPDATE ON employees WHEN NEW.updated_at=OLD.updated_at
BEGIN UPDATE employees SET updated_at=strftime('%Y-%m-%dT%H:%M:%fZ','now') WHERE id=NEW.id; END;
CREATE TRIGGER IF NOT EXISTS trg_attendance_updated_at
AFTER UPDATE ON attendance WHEN NEW.updated_at=OLD.updated_at
BEGIN UPDATE attendance SET updated_at=strftime('%Y-%m-%dT%H:%M:%fZ','now') WHERE id=NEW.id; END;

-- Foreign-key and lookup indexes (UNIQUE(employee_id,work_date) already covers attendance employee lookups).
CREATE INDEX IF NOT EXISTS idx_employees_department ON employees(department_id);
CREATE INDEX IF NOT EXISTS idx_employees_branch ON employees(branch_id);
CREATE INDEX IF NOT EXISTS idx_employees_manager ON employees(manager_id);
CREATE INDEX IF NOT EXISTS idx_documents_employee ON employee_documents(employee_id);
CREATE INDEX IF NOT EXISTS idx_documents_expiry ON employee_documents(expires_on) WHERE deleted_at IS NULL;
CREATE INDEX IF NOT EXISTS idx_attendance_date ON attendance(work_date);
CREATE INDEX IF NOT EXISTS idx_punches_employee_time ON time_punches(employee_id,punched_at);
CREATE INDEX IF NOT EXISTS idx_leave_status ON leave_requests(status,start_date);
CREATE INDEX IF NOT EXISTS idx_leave_employee_dates ON leave_requests(employee_id,start_date,end_date);
CREATE INDEX IF NOT EXISTS idx_payslips_employee ON payslips(employee_id);
CREATE INDEX IF NOT EXISTS idx_issues_status ON issues(status,priority);
CREATE INDEX IF NOT EXISTS idx_issues_assignee ON issues(assignee_id);
CREATE INDEX IF NOT EXISTS idx_issues_reporter ON issues(reporter_id);
CREATE INDEX IF NOT EXISTS idx_issue_comments_issue ON issue_comments(issue_id,created_at);
CREATE INDEX IF NOT EXISTS idx_issue_history_issue ON issue_status_history(issue_id,created_at);
CREATE INDEX IF NOT EXISTS idx_audit_entity ON audit_logs(entity_type,entity_id,created_at);
CREATE INDEX IF NOT EXISTS idx_audit_actor ON audit_logs(actor_user_id,created_at);

-- Seed leave/document reference types here or insert them through a versioned migration.
