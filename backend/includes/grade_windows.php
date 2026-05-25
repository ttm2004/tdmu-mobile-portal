<?php

function ensureGradeInputWindowSchema(mysqli $conn): void
{
    $conn->query("CREATE TABLE IF NOT EXISTS `grade_input_windows` (
        `id` INT AUTO_INCREMENT PRIMARY KEY,
        `course_section_id` INT NOT NULL,
        `mode` ENUM('auto','open','closed') NOT NULL DEFAULT 'auto',
        `open_from` DATETIME NULL,
        `open_until` DATETIME NULL,
        `note` VARCHAR(255) NULL,
        `updated_by` INT NULL,
        `updated_at` TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
        `data_mode` ENUM('system','test') NOT NULL DEFAULT 'system',
        `demo_batch_id` VARCHAR(64) NULL,
        UNIQUE KEY `uq_grade_input_window_section` (`course_section_id`),
        INDEX (`mode`),
        INDEX (`open_from`),
        INDEX (`open_until`)
    ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4");
}

function gradeInputAutoWindow(?string $sectionEndDate): array
{
    if (empty($sectionEndDate)) {
        return ['open_from' => null, 'open_until' => null];
    }
    $end = new DateTimeImmutable(date('Y-m-d', strtotime($sectionEndDate)) . ' 23:59:59');
    $openFrom = $end->modify('+7 days')->setTime(0, 0, 0);
    $openUntil = $openFrom->modify('+7 days')->setTime(23, 59, 59);
    return [
        'open_from' => $openFrom->format('Y-m-d H:i:s'),
        'open_until' => $openUntil->format('Y-m-d H:i:s'),
    ];
}

function gradeInputWindowIsOpenByRange(?string $openFrom, ?string $openUntil): bool
{
    if (empty($openFrom) || empty($openUntil)) return false;
    $now = time();
    return $now >= strtotime($openFrom) && $now <= strtotime($openUntil);
}

function isGradeInputWindowOpen(?string $sectionEndDate, ?string $gradeDeadline = null): bool
{
    $auto = gradeInputAutoWindow($sectionEndDate);
    return gradeInputWindowIsOpenByRange($auto['open_from'], $auto['open_until']);
}

function gradeInputWindowMessage(array $row): string
{
    if (($row['grade_window_mode'] ?? 'auto') === 'closed') {
        return 'Phòng Đào tạo đã khóa nhập điểm lớp học phần này.';
    }

    $openFrom = $row['effective_open_from'] ?? null;
    $openUntil = $row['effective_open_until'] ?? null;

    if (empty($row['section_end_date'])) {
        return 'Lớp học phần chưa có ngày kết thúc, nên chưa mở nhập điểm.';
    }

    if (!empty($openFrom) && time() < strtotime($openFrom)) {
        return 'Chưa đến thời gian nhập điểm. Dự kiến mở từ '
            . date('d/m/Y H:i', strtotime($openFrom)) . '.';
    }

    if (!empty($openUntil) && time() > strtotime($openUntil)) {
        return 'Đã quá hạn nhập điểm ngày ' . date('d/m/Y H:i', strtotime($openUntil))
            . '. Vui lòng liên hệ Phòng Đào tạo nếu cần mở lại.';
    }

    return 'Ngoài thời gian nhập điểm do Phòng Đào tạo mở.';
}

function hydrateGradeInputWindowState(mysqli $conn, array $row): array
{
    ensureGradeInputWindowSchema($conn);
    $sectionId = (int)($row['id'] ?? $row['section_id'] ?? $row['course_section_id'] ?? 0);
    $manual = null;
    if ($sectionId > 0) {
        $stmt = $conn->prepare("SELECT * FROM grade_input_windows WHERE course_section_id=? LIMIT 1");
        $stmt->bind_param('i', $sectionId);
        $stmt->execute();
        $manual = $stmt->get_result()->fetch_assoc();
        $stmt->close();
    }

    $auto = gradeInputAutoWindow($row['section_end_date'] ?? null);
    $mode = (string)($manual['mode'] ?? 'auto');
    if ($mode === 'open') {
        $now = time();
        $manualOpenFrom = $manual['open_from'] ?? null;
        $openFrom = (empty($manualOpenFrom) || strtotime($manualOpenFrom) > $now)
            ? date('Y-m-d H:i:s', $now)
            : $manualOpenFrom;
        $openUntil = $manual['open_until'] ?? $auto['open_until'];
        $isOpen = empty($openUntil) || $now <= strtotime($openUntil);
    } else {
        $openFrom = $auto['open_from'];
        $openUntil = $auto['open_until'];
        $isOpen = $mode !== 'closed' && gradeInputWindowIsOpenByRange($openFrom, $openUntil);
    }

    $row['grade_window_mode'] = $mode;
    $row['grade_window_note'] = $manual['note'] ?? '';
    $row['auto_open_from'] = $auto['open_from'];
    $row['auto_open_until'] = $auto['open_until'];
    $row['effective_open_from'] = $openFrom;
    $row['effective_open_until'] = $openUntil;
    $row['is_grade_window_open'] = $isOpen;
    $row['grade_window_message'] = $isOpen ? '' : gradeInputWindowMessage($row);
    return $row;
}

function getTeacherOpenGradeSections(mysqli $conn, int $teacherId): array
{
    ensureGradeInputWindowSchema($conn);
    $stmt = $conn->prepare(
        "SELECT cs.id, cs.section_code, s.subject_name, sm.semester_name, sm.school_year,
                cs.end_date AS section_end_date,
                COUNT(ss.id) AS total_students,
                SUM(CASE WHEN g.final_score IS NOT NULL THEN 1 ELSE 0 END) AS graded_count
         FROM course_sections cs
         JOIN subjects s ON cs.subject_id = s.id
         JOIN semesters sm ON cs.semester_id = sm.id
         LEFT JOIN student_subjects ss ON ss.course_section_id = cs.id AND ss.status != 'cancelled'
         LEFT JOIN grades g ON g.student_subject_id = ss.id
         WHERE cs.teacher_id = ?
           AND cs.end_date IS NOT NULL
         GROUP BY cs.id, cs.section_code, s.subject_name, sm.semester_name, sm.school_year,
                  cs.end_date
         ORDER BY cs.end_date ASC, sm.school_year DESC, sm.semester_name, cs.section_code"
    );
    $stmt->bind_param('i', $teacherId);
    $stmt->execute();
    $rows = $stmt->get_result()->fetch_all(MYSQLI_ASSOC);
    $stmt->close();
    return array_values(array_filter(array_map(
        fn($row) => hydrateGradeInputWindowState($conn, $row),
        $rows
    ), fn($row) => !empty($row['is_grade_window_open'])));
}

function getGradeInputWindowForSection(mysqli $conn, int $sectionId, ?int $teacherId = null): ?array
{
    $sql =
        "SELECT cs.id, cs.teacher_id, cs.section_code, s.subject_name,
                sm.semester_name, sm.school_year,
                cs.end_date AS section_end_date
         FROM course_sections cs
         JOIN subjects s ON cs.subject_id = s.id
         JOIN semesters sm ON cs.semester_id = sm.id
         WHERE cs.id = ?";

    if ($teacherId !== null) {
        $sql .= " AND cs.teacher_id = ?";
    }

    $sql .= " LIMIT 1";
    $stmt = $conn->prepare($sql);
    if ($teacherId !== null) {
        $stmt->bind_param('ii', $sectionId, $teacherId);
    } else {
        $stmt->bind_param('i', $sectionId);
    }
    $stmt->execute();
    $row = $stmt->get_result()->fetch_assoc();
    $stmt->close();

    if (!$row) {
        return null;
    }

    return hydrateGradeInputWindowState($conn, $row);
}

function getGradeInputWindowForStudentSubject(mysqli $conn, int $studentSubjectId): ?array
{
    $stmt = $conn->prepare("SELECT course_section_id FROM student_subjects WHERE id = ? LIMIT 1");
    $stmt->bind_param('i', $studentSubjectId);
    $stmt->execute();
    $row = $stmt->get_result()->fetch_assoc();
    $stmt->close();

    if (!$row) {
        return null;
    }

    return getGradeInputWindowForSection($conn, (int)$row['course_section_id']);
}

function saveGradeInputWindowOverride(mysqli $conn, int $sectionId, string $mode, ?string $openFrom, ?string $openUntil, string $note, int $userId): bool
{
    ensureGradeInputWindowSchema($conn);
    if (!in_array($mode, ['auto', 'open', 'closed'], true)) $mode = 'auto';
    $openFromSql = $openFrom ? str_replace('T', ' ', $openFrom) . (strlen($openFrom) === 16 ? ':00' : '') : null;
    $openUntilSql = $openUntil ? str_replace('T', ' ', $openUntil) . (strlen($openUntil) === 16 ? ':00' : '') : null;

    $dataMode = 'system';
    $demoBatchId = '';
    if (function_exists('academicPolicySectionDemoContext')) {
        $ctx = academicPolicySectionDemoContext($conn, $sectionId);
        $dataMode = (($ctx['data_mode'] ?? 'system') === 'test') ? 'test' : 'system';
        $demoBatchId = (string)($ctx['demo_batch_id'] ?? '');
    }

    $stmt = $conn->prepare(
        "INSERT INTO grade_input_windows
            (course_section_id, mode, open_from, open_until, note, updated_by, data_mode, demo_batch_id)
         VALUES (?,?,?,?,?,?,?,?)
         ON DUPLICATE KEY UPDATE
            mode=VALUES(mode), open_from=VALUES(open_from), open_until=VALUES(open_until),
            note=VALUES(note), updated_by=VALUES(updated_by), data_mode=VALUES(data_mode),
            demo_batch_id=VALUES(demo_batch_id), updated_at=NOW()"
    );
    if (!$stmt) return false;
    $stmt->bind_param('issssiss', $sectionId, $mode, $openFromSql, $openUntilSql, $note, $userId, $dataMode, $demoBatchId);
    $ok = $stmt->execute();
    $stmt->close();
    return $ok;
}
