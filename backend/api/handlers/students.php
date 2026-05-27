<?php
/** API: /api/students */
requireApiAuth();
require_once __DIR__ . '/../../includes/AcademicPolicy.php';

// GET /api/students
if ($method === 'GET' && !$action) {
    $facultyId = (int)($_GET['faculty_id'] ?? 0);
    $majorId   = (int)($_GET['major_id'] ?? 0);
    $status    = trim($_GET['status'] ?? '');
    $search    = trim($_GET['q'] ?? '');
    $page      = max(1, (int)($_GET['page'] ?? 1));
    $perPage   = min(100, max(1, (int)($_GET['per_page'] ?? 20)));

    $where = ['1=1']; $types = ''; $params = [];
    if ($facultyId) { $where[] = 'f.id=?';              $types .= 'i'; $params[] = $facultyId; }
    if ($majorId)   { $where[] = 'm.id=?';              $types .= 'i'; $params[] = $majorId; }
    if ($status)    { $where[] = 's.academic_status=?'; $types .= 's'; $params[] = $status; }
    if ($search)    {
        $where[] = '(u.full_name LIKE ? OR s.student_code LIKE ? OR u.email LIKE ?)';
        $like = "%$search%"; $types .= 'sss';
        $params[] = $like; $params[] = $like; $params[] = $like;
    }
    $whereSQL = implode(' AND ', $where);

    $stmtCnt = $conn->prepare("SELECT COUNT(*) AS c FROM students s JOIN users u ON s.user_id=u.id JOIN classes cl ON s.class_id=cl.id JOIN majors m ON cl.major_id=m.id JOIN faculties f ON m.faculty_id=f.id WHERE $whereSQL");
    if ($types) $stmtCnt->bind_param($types, ...$params);
    $stmtCnt->execute();
    $total = (int)($stmtCnt->get_result()->fetch_assoc()['c'] ?? 0);
    $stmtCnt->close();

    $offset = ($page - 1) * $perPage;
    $stmtData = $conn->prepare(
        "SELECT s.id, s.student_code, s.academic_status, s.enrollment_year,
                u.full_name, u.email, u.phone, u.avatar,
                m.major_name, f.faculty_name, cl.class_name
         FROM students s
         JOIN users u ON s.user_id=u.id
         JOIN classes cl ON s.class_id=cl.id
         JOIN majors m ON cl.major_id=m.id
         JOIN faculties f ON m.faculty_id=f.id
         WHERE $whereSQL
         ORDER BY f.faculty_name, u.full_name
         LIMIT ? OFFSET ?"
    );
    $allTypes = $types . 'ii';
    $allParams = array_merge($params, [$perPage, $offset]);
    $stmtData->bind_param($allTypes, ...$allParams);
    $stmtData->execute();
    $rows = $stmtData->get_result()->fetch_all(MYSQLI_ASSOC);
    $stmtData->close();

    apiOk(['data' => $rows, 'total' => $total, 'page' => $page, 'per_page' => $perPage, 'total_pages' => (int)ceil($total/$perPage)]);
}

// GET /api/students/{id}
if ($method === 'GET' && $id && !$action) {
    $stmt = $conn->prepare(
        "SELECT s.*, u.full_name, u.email, u.phone, u.avatar, u.username,
                m.major_name, m.major_code, f.faculty_name, cl.class_name
         FROM students s
         JOIN users u ON s.user_id=u.id
         JOIN classes cl ON s.class_id=cl.id
         JOIN majors m ON cl.major_id=m.id
         JOIN faculties f ON m.faculty_id=f.id
         WHERE s.id=? LIMIT 1"
    );
    $stmt->bind_param('i', $id);
    $stmt->execute();
    $row = $stmt->get_result()->fetch_assoc();
    $stmt->close();
    if (!$row) apiError('Không tìm thấy sinh viên', 404);
    apiOk($row);
}

// GET /api/students/{id}/grades
if ($method === 'GET' && $id && $action === 'grades') {
    $semId = (int)($_GET['semester_id'] ?? 0);
    $sql = "SELECT cs.section_code, s.subject_name, s.credits, sm.semester_name,
                   g.process_score, g.midterm_score, g.final_score, g.total_score, g.letter_grade
            FROM student_subjects ss
            JOIN course_sections cs ON ss.course_section_id=cs.id
            JOIN subjects s ON cs.subject_id=s.id
            JOIN semesters sm ON cs.semester_id=sm.id
            LEFT JOIN grades g ON g.student_subject_id=ss.id
            WHERE ss.student_id=? AND ss.status IN ('registered','auto_enrolled')";
    $types = 'i'; $params = [$id];
    if ($semId) { $sql .= " AND cs.semester_id=?"; $types .= 'i'; $params[] = $semId; }
    $sql .= " ORDER BY sm.id DESC, s.subject_name";
    $stmt = $conn->prepare($sql);
    $stmt->bind_param($types, ...$params);
    $stmt->execute();
    $rows = $stmt->get_result()->fetch_all(MYSQLI_ASSOC);
    $stmt->close();

    // Tính GPA
    $gpa = null;
    $totalCredits = 0;
    $passCredits  = 0;
    foreach ($rows as $r) {
        if ($r['total_score'] !== null) {
            $gpa = ($gpa ?? 0) + (float)$r['total_score'];
            $totalCredits += (int)$r['credits'];
            if ((float)$r['final_score'] >= 5.0) $passCredits += (int)$r['credits'];
        }
    }
    if ($gpa !== null && count($rows) > 0) {
        $gpa = round($gpa / count(array_filter($rows, fn($r) => $r['total_score'] !== null)), 2);
    }

    apiOk(['grades' => $rows, 'gpa' => $gpa, 'total_credits' => $totalCredits, 'pass_credits' => $passCredits]);
}

// GET /api/students/me — SV xem thông tin của mình
if ($method === 'GET' && $action === 'me') {
    if ($_SESSION['role'] !== 'student') apiError('Chỉ dành cho sinh viên', 403);
    $stmt = $conn->prepare(
        "SELECT s.*, u.full_name, u.email, u.phone, u.avatar,
                m.major_name, f.faculty_name, cl.class_name
         FROM students s
         JOIN users u ON s.user_id=u.id
         JOIN classes cl ON s.class_id=cl.id
         JOIN majors m ON cl.major_id=m.id
         JOIN faculties f ON m.faculty_id=f.id
         WHERE s.user_id=? LIMIT 1"
    );
    $stmt->bind_param('i', $_SESSION['user_id']);
    $stmt->execute();
    $row = $stmt->get_result()->fetch_assoc();
    $stmt->close();
    if (!$row) apiError('Không tìm thấy thông tin sinh viên', 404);
    apiOk($row);
}

// GET /api/students/my-subjects — SV xem học phần đã đăng ký
if ($method === 'GET' && $action === 'my-subjects') {
    if ($_SESSION['role'] !== 'student') apiError('Chỉ dành cho sinh viên', 403);
    $student = $conn->query("SELECT id FROM students WHERE user_id=" . (int)$_SESSION['user_id'] . " LIMIT 1")->fetch_assoc();
    if (!$student) apiError('Không tìm thấy thông tin sinh viên', 404);
    $studentId = (int)$student['id'];

    $stmt = $conn->prepare(
        "SELECT ss.id AS enrollment_id, ss.status AS enrollment_status, ss.register_date,
                cs.id AS course_section_id, cs.section_code, cs.room, cs.day_sessions,
                cs.start_date, cs.end_date, cs.status AS section_status, cs.tuition_fee,
                s.subject_code, s.subject_name, s.credits, s.subject_type,
                sm.id AS semester_id, sm.semester_name, sm.school_year,
                sm.start_date AS sem_start, sm.end_date AS sem_end,
                ut.full_name AS teacher_name,
                g.process_score, g.midterm_score, g.final_score, g.total_score, g.letter_grade
         FROM student_subjects ss
         JOIN course_sections cs ON ss.course_section_id=cs.id
         JOIN subjects s ON cs.subject_id=s.id
         JOIN semesters sm ON cs.semester_id=sm.id
         LEFT JOIN teachers t ON cs.teacher_id=t.id
         LEFT JOIN users ut ON t.user_id=ut.id
         LEFT JOIN grades g ON g.student_subject_id=ss.id
         WHERE ss.student_id=? AND ss.status IN ('registered','auto_enrolled','completed')
         ORDER BY sm.id DESC, s.subject_name"
    );
    $stmt->bind_param('i', $studentId);
    $stmt->execute();
    $rows = $stmt->get_result()->fetch_all(MYSQLI_ASSOC);
    $stmt->close();
    apiOk($rows);
}

// GET /api/students/tuition-lock — kiểm tra trạng thái khóa học phí
if ($method === 'GET' && $action === 'tuition-lock') {
    requireApiAuth();
    if ($_SESSION['role'] !== 'student') apiError('Chỉ dành cho sinh viên', 403);
    $student = $conn->query("SELECT id FROM students WHERE user_id=" . (int)$_SESSION['user_id'] . " LIMIT 1")->fetch_assoc();
    if (!$student) apiError('Không tìm thấy thông tin sinh viên', 404);
    $studentId = (int)$student['id'];
    $lock = function_exists('getTuitionLockStatus')
        ? getTuitionLockStatus($studentId)
        : ['locked' => false, 'message' => '', 'period_title' => ''];
    apiOk([
        'locked'       => (bool)$lock['locked'],
        'message'      => $lock['message'] ?? '',
        'period_title' => $lock['period_title'] ?? '',
    ]);
}

// GET /api/students/my-tuition — SV xem học phí
if ($method === 'GET' && $action === 'my-tuition') {
    if ($_SESSION['role'] !== 'student') apiError('Chỉ dành cho sinh viên', 403);
    $student = $conn->query("SELECT id FROM students WHERE user_id=" . (int)$_SESSION['user_id'] . " LIMIT 1")->fetch_assoc();
    if (!$student) apiError('Không tìm thấy thông tin sinh viên', 404);
    $studentId = (int)$student['id'];

    $summary = ['total_net' => 0, 'total_paid' => 0, 'total_remaining' => 0, 'debt_count' => 0, 'overdue_count' => 0];
    $invoices = [];
    $hasTables = $conn->query("SHOW TABLES LIKE 'tuition_invoices'")->num_rows > 0
        && $conn->query("SHOW TABLES LIKE 'tuition_periods'")->num_rows > 0;

    if ($hasTables) {
        $stmt = $conn->prepare(
            "SELECT ti.*, tp.title AS period_title, tp.open_date, tp.due_date, tp.status AS period_status,
                    sm.semester_name, sm.school_year
             FROM tuition_invoices ti
             JOIN tuition_periods tp ON ti.period_id=tp.id
             JOIN semesters sm ON ti.semester_id=sm.id
             WHERE ti.student_id=? AND ti.status!='draft' AND tp.status IN ('published','closed')
             ORDER BY sm.id DESC, tp.due_date DESC, ti.id DESC"
        );
        $stmt->bind_param('i', $studentId);
        $stmt->execute();
        $invoices = $stmt->get_result()->fetch_all(MYSQLI_ASSOC);
        $stmt->close();

        foreach ($invoices as &$invoice) {
            $invoice['remaining_amount'] = max(0, (float)$invoice['net_amount'] - (float)$invoice['paid_amount']);
            $summary['total_net'] += (float)$invoice['net_amount'];
            $summary['total_paid'] += (float)$invoice['paid_amount'];
            $summary['total_remaining'] += (float)$invoice['remaining_amount'];
            if (in_array($invoice['status'], ['unpaid', 'partial', 'overdue'], true)) $summary['debt_count']++;
            if ($invoice['status'] === 'overdue') $summary['overdue_count']++;

            $payments = [];
            if ($conn->query("SHOW TABLES LIKE 'tuition_payments'")->num_rows > 0) {
                $pay = $conn->prepare("SELECT amount, method, reference, note, paid_at FROM tuition_payments WHERE invoice_id=? ORDER BY paid_at DESC");
                $invoiceId = (int)$invoice['id'];
                $pay->bind_param('i', $invoiceId);
                $pay->execute();
                $payments = $pay->get_result()->fetch_all(MYSQLI_ASSOC);
                $pay->close();
            }
            $invoice['payments'] = $payments;
        }
        unset($invoice);
    }
    apiOk(['summary' => $summary, 'invoices' => $invoices]);
}

// GET /api/students/my-curriculum — SV xem chương trình đào tạo
if ($method === 'GET' && $action === 'my-curriculum') {
    if ($_SESSION['role'] !== 'student') apiError('Chỉ dành cho sinh viên', 403);
    $stmt = $conn->prepare(
        "SELECT s.id, s.student_code, s.academic_status, u.full_name,
                cl.class_name, m.id AS major_id, m.major_name, m.major_code,
                COALESCE(m.total_credits, 120) AS total_credits, f.faculty_name,
                s.training_program_id, s.enrollment_year, s.cohort_id
         FROM students s
         JOIN users u ON s.user_id=u.id
         LEFT JOIN classes cl ON s.class_id=cl.id
         LEFT JOIN majors m ON cl.major_id=m.id
         LEFT JOIN faculties f ON m.faculty_id=f.id
         WHERE s.user_id=? LIMIT 1"
    );
    $stmt->bind_param('i', $_SESSION['user_id']);
    $stmt->execute();
    $student = $stmt->get_result()->fetch_assoc();
    $stmt->close();
    if (!$student || empty($student['major_id'])) apiError('Sinh viên chưa được gán ngành đào tạo', 404);

    $majorId = (int)$student['major_id'];
    $studentProgramId = (int)($student['training_program_id'] ?? 0);

    $hasCurr = 0;
    // Ưu tiên lọc theo program_id của sinh viên nếu có
    if ($studentProgramId > 0) {
        $chk = $conn->prepare("SELECT COUNT(*) AS c FROM curriculum WHERE program_id=? AND deleted_at IS NULL");
        $chk->bind_param('i', $studentProgramId);
        $chk->execute();
        $hasCurr = (int)($chk->get_result()->fetch_assoc()['c'] ?? 0);
        $chk->close();
    }
    // Fallback: lọc theo major_id (program_id = NULL = dùng chung)
    if ($hasCurr === 0) {
        $chk = $conn->prepare("SELECT COUNT(*) AS c FROM curriculum WHERE major_id=? AND (program_id IS NULL OR program_id=0) AND deleted_at IS NULL");
        $chk->bind_param('i', $majorId);
        $chk->execute();
        $hasCurr = (int)($chk->get_result()->fetch_assoc()['c'] ?? 0);
        $chk->close();
    }
    // Fallback cuối: lấy tất cả theo major_id
    if ($hasCurr === 0) {
        $chk = $conn->prepare("SELECT COUNT(*) AS c FROM curriculum WHERE major_id=? AND deleted_at IS NULL");
        $chk->bind_param('i', $majorId);
        $chk->execute();
        $hasCurr = (int)($chk->get_result()->fetch_assoc()['c'] ?? 0);
        $chk->close();
    }

    if ($hasCurr > 0) {
        // Xác định điều kiện lọc: theo program_id hoặc major_id
        $currWhere = '';
        $currTypes = '';
        $currParams = [];

        if ($studentProgramId > 0) {
            $chkProg = $conn->prepare("SELECT COUNT(*) AS c FROM curriculum WHERE program_id=? AND deleted_at IS NULL");
            $chkProg->bind_param('i', $studentProgramId);
            $chkProg->execute();
            $hasByProg = (int)($chkProg->get_result()->fetch_assoc()['c'] ?? 0);
            $chkProg->close();

            if ($hasByProg > 0) {
                $currWhere = 'c.program_id=?';
                $currTypes = 'i';
                $currParams = [$studentProgramId];
            }
        }
        if (empty($currWhere)) {
            // Fallback: major_id + program_id IS NULL
            $currWhere = 'c.major_id=? AND (c.program_id IS NULL OR c.program_id=0)';
            $currTypes = 'i';
            $currParams = [$majorId];
        }

        $stmt = $conn->prepare(
            "SELECT sub.id, sub.subject_code, sub.subject_name, sub.credits,
                    sub.theory_periods, sub.practice_periods,
                    COALESCE(sub.total_periods, sub.theory_periods + sub.practice_periods) AS total_periods,
                    c.suggested_semester AS semester_order,
                    c.semester_label, c.year_label,
                    c.subject_type,
                    CASE WHEN c.subject_type IN ('required','general') THEN 1 ELSE 0 END AS is_mandatory
             FROM curriculum c
             JOIN subjects sub ON c.subject_id=sub.id
             WHERE $currWhere AND c.deleted_at IS NULL
             ORDER BY c.year_label ASC, c.suggested_semester ASC, sub.subject_name ASC"
        );
        $stmt->bind_param($currTypes, ...$currParams);
    } else {
        $stmt = $conn->prepare(
            "SELECT id, subject_code, subject_name, credits, theory_periods, practice_periods,
                    COALESCE(total_periods, theory_periods + practice_periods) AS total_periods,
                    semester_order, NULL AS semester_label, NULL AS year_label,
                    subject_type, CASE WHEN subject_type!='elective' THEN 1 ELSE 0 END AS is_mandatory
             FROM subjects
             WHERE major_id=?
             GROUP BY id
             ORDER BY semester_order ASC, subject_type ASC, subject_name ASC"
        );
    }
    $stmt->bind_param('i', $majorId);
    $stmt->execute();
    $subjects = $stmt->get_result()->fetch_all(MYSQLI_ASSOC);
    $stmt->close();

    $stmt = $conn->prepare(
        "SELECT sub.id AS subject_id,
                MAX(g.total_score) AS total_score,
                SUBSTRING_INDEX(GROUP_CONCAT(g.letter_grade ORDER BY g.total_score DESC SEPARATOR ','), ',', 1) AS letter_grade,
                MAX(ss.status) AS registration_status
         FROM student_subjects ss
         JOIN course_sections cs ON ss.course_section_id=cs.id
         JOIN subjects sub ON cs.subject_id=sub.id
         LEFT JOIN grades g ON g.student_subject_id=ss.id
         WHERE ss.student_id=?
         GROUP BY sub.id"
    );
    $sid = (int)$student['id'];
    $stmt->bind_param('i', $sid);
    $stmt->execute();
    $progressRows = $stmt->get_result()->fetch_all(MYSQLI_ASSOC);
    $stmt->close();

    apiOk(['student' => $student, 'subjects' => $subjects, 'progress' => $progressRows]);
}

// GET /api/students/my-sections-for-register — lấy lớp HP có thể đăng ký (lọc theo CTĐT)
// Giống register_subject.php: lọc theo curriculum, kiểm tra trùng lịch, trùng môn
if ($method === 'GET' && $action === 'my-sections-for-register') {
    if ($_SESSION['role'] !== 'student') apiError('Chỉ dành cho sinh viên', 403);
    $stmt = $conn->prepare(
        "SELECT s.*, u.full_name, u.email, u.phone,
                cl.class_name, cl.id AS class_id,
                m.id AS major_id, m.major_name, f.faculty_name,
                s.enrollment_year, s.data_mode, s.demo_batch_id
         FROM students s
         JOIN users u ON s.user_id=u.id
         LEFT JOIN classes cl ON cl.id=s.class_id
         LEFT JOIN majors m ON cl.major_id=m.id
         LEFT JOIN faculties f ON m.faculty_id=f.id
         WHERE s.user_id=? LIMIT 1"
    );
    $stmt->bind_param('i', $_SESSION['user_id']);
    $stmt->execute();
    $student = $stmt->get_result()->fetch_assoc();
    $stmt->close();
    if (!$student) apiError('Không tìm thấy thông tin sinh viên', 404);

    $studentDataMode = (($student['data_mode'] ?? 'system') === 'test') ? 'test' : 'system';
    $classId = (int)($student['class_id'] ?? 0);
    $majorId = (int)($student['major_id'] ?? 0);
    $studentId = (int)$student['id'];

    // Lấy học kỳ đang mở đăng ký
    $semesterModeSql = $studentDataMode === 'test'
        ? "AND (sm.data_mode = 'test' OR LOWER(sm.semester_name) LIKE '%test%')"
        : "AND COALESCE(sm.data_mode, 'system') = 'system' AND LOWER(sm.semester_name) NOT LIKE '%test%'";
    $semester = $conn->query("
        SELECT sm.* FROM semesters sm
        WHERE sm.status = 'open'
          AND sm.register_start <= NOW()
          AND sm.register_end >= NOW()
          $semesterModeSql
        ORDER BY sm.id DESC LIMIT 1
    ")->fetch_assoc();

    if (!$semester) {
        // Không trong cửa sổ đăng ký — trả về danh sách rỗng kèm thông tin học kỳ
        $anySem = $conn->query("SELECT * FROM semesters WHERE status='open' ORDER BY id DESC LIMIT 1")->fetch_assoc();
        apiOk([
            'sections' => [],
            'registered' => [],
            'semester' => $anySem,
            'reg_open' => false,
            'reg_message' => 'Hiện không trong thời gian đăng ký học phần.',
        ]);
    }

    $semId = (int)$semester['id'];
    $regOpen = true;

    // Lấy lịch các môn đã đăng ký để kiểm tra trùng
    $mySlots = []; // [day][session] = subject_name
    $regStmt = $conn->prepare("
        SELECT cs.day_sessions, s.subject_name, cs.section_code
        FROM student_subjects ss
        JOIN course_sections cs ON ss.course_section_id=cs.id
        JOIN subjects s ON cs.subject_id=s.id
        WHERE ss.student_id=? AND ss.status IN ('registered','auto_enrolled') AND cs.semester_id=?
    ");
    $regStmt->bind_param('ii', $studentId, $semId);
    $regStmt->execute();
    $myRegistered = $regStmt->get_result()->fetch_all(MYSQLI_ASSOC);
    $regStmt->close();

    foreach ($myRegistered as $r) {
        if (!empty($r['day_sessions'])) {
            foreach (explode(',', $r['day_sessions']) as $p) {
                $a = explode(':', trim($p));
                if (count($a) === 2) $mySlots[(int)$a[0]][$a[1]] = $r['subject_name'];
            }
        }
    }

    // Lấy môn đã đăng ký trong học kỳ (để kiểm tra trùng môn)
    $mySubjectIds = [];
    $mySubStmt = $conn->prepare("
        SELECT DISTINCT cs.subject_id
        FROM student_subjects ss
        JOIN course_sections cs ON ss.course_section_id=cs.id
        WHERE ss.student_id=? AND ss.status IN ('registered','auto_enrolled') AND cs.semester_id=?
    ");
    $mySubStmt->bind_param('ii', $studentId, $semId);
    $mySubStmt->execute();
    $mySubRows = $mySubStmt->get_result()->fetch_all(MYSQLI_ASSOC);
    $mySubStmt->close();
    foreach ($mySubRows as $r) $mySubjectIds[] = (int)$r['subject_id'];

    // Lấy tất cả môn đã đăng ký từ trước (mọi học kỳ) — để check học lại
    $allPassedSubjectIds = [];
    $allFailedSubjectIds = [];
    $histStmt = $conn->prepare("
        SELECT DISTINCT cs.subject_id,
               MAX(CASE WHEN g.final_score >= 5 THEN 1 ELSE 0 END) AS passed
        FROM student_subjects ss
        JOIN course_sections cs ON ss.course_section_id=cs.id
        LEFT JOIN grades g ON g.student_subject_id=ss.id
        WHERE ss.student_id=?
        GROUP BY cs.subject_id
    ");
    $histStmt->bind_param('i', $studentId);
    $histStmt->execute();
    $histRows = $histStmt->get_result()->fetch_all(MYSQLI_ASSOC);
    $histStmt->close();
    foreach ($histRows as $r) {
        if ((int)$r['passed'] === 1) $allPassedSubjectIds[] = (int)$r['subject_id'];
        else $allFailedSubjectIds[] = (int)$r['subject_id'];
    }

    // Lấy danh sách môn trong CTĐT của sinh viên
    $curriculumSubjectIds = [];
    $cohortId = (int)($student['cohort_id'] ?? 0);
    $trainingProgramId = (int)($student['training_program_id'] ?? 0);
    $currWhereSec = $majorId > 0 ? "major_id=$majorId" : "1=0";
    if ($trainingProgramId > 0) {
        $currWhereSec = "program_id=$trainingProgramId";
    }
    $currSubStmt = $conn->query("SELECT DISTINCT subject_id FROM curriculum WHERE $currWhereSec AND deleted_at IS NULL");
    if ($currSubStmt) {
        foreach ($currSubStmt->fetch_all(MYSQLI_ASSOC) as $r) {
            $curriculumSubjectIds[] = (int)$r['subject_id'];
        }
    }

    // Lấy danh sách lớp HP theo CTĐT của sinh viên
    $hasCurriculum = (int)($conn->query("SELECT COUNT(*) AS c FROM curriculum WHERE major_id=$majorId AND deleted_at IS NULL")->fetch_assoc()['c'] ?? 0);

    if ($hasCurriculum > 0 && $majorId > 0) {
        $stmtSec = $conn->prepare("
            SELECT cs.id, cs.section_code, cs.status, cs.max_students, cs.current_students,
                   cs.room, cs.day_sessions, cs.start_date, cs.end_date, cs.tuition_fee,
                   COALESCE(cs.target_cohort_id, 0) AS target_cohort_id,
                   s.id AS subject_id, s.subject_code, s.subject_name, s.credits, s.subject_type,
                   sm.semester_name, sm.school_year,
                   COALESCE(ut.full_name, 'Chưa phân công') AS teacher_name,
                   COALESCE(t.degree, '') AS degree,
                   (SELECT ss2.status FROM student_subjects ss2 WHERE ss2.student_id=? AND ss2.course_section_id=cs.id ORDER BY ss2.id DESC LIMIT 1) AS my_status,
                   EXISTS(SELECT 1 FROM student_subjects ss3 JOIN course_sections cs3 ON cs3.id=ss3.course_section_id JOIN grades g ON g.student_subject_id=ss3.id WHERE ss3.student_id=? AND cs3.subject_id=cs.subject_id AND g.final_score >= 5 LIMIT 1) AS has_passed,
                   EXISTS(SELECT 1 FROM student_subjects ss4 JOIN course_sections cs4 ON cs4.id=ss4.course_section_id JOIN grades g2 ON g2.student_subject_id=ss4.id WHERE ss4.student_id=? AND cs4.subject_id=cs.subject_id AND g2.final_score < 5 LIMIT 1) AS has_failed
            FROM course_sections cs
            JOIN subjects s ON cs.subject_id=s.id
            JOIN semesters sm ON cs.semester_id=sm.id
            LEFT JOIN teachers t ON cs.teacher_id=t.id
            LEFT JOIN users ut ON t.user_id=ut.id
            WHERE cs.semester_id=?
              AND COALESCE(cs.data_mode, 'system') = ?
              AND cs.status IN ('open','full')
              AND EXISTS (
                  SELECT 1 FROM curriculum cur
                  WHERE cur.subject_id=cs.subject_id
                    AND cur.major_id=?
                    AND cur.deleted_at IS NULL
              )
            ORDER BY
              CASE WHEN COALESCE(cs.target_cohort_id,0) = ? THEN 0 ELSE 1 END,
              s.subject_name, cs.section_code
        ");
        $stmtSec->bind_param('iiiisii', $studentId, $studentId, $studentId, $semId, $studentDataMode, $majorId, $cohortId);
    } else {
        // Fallback: lấy tất cả lớp mở trong học kỳ
        $stmtSec = $conn->prepare("
            SELECT cs.id, cs.section_code, cs.status, cs.max_students, cs.current_students,
                   cs.room, cs.day_sessions, cs.start_date, cs.end_date, cs.tuition_fee,
                   COALESCE(cs.target_cohort_id, 0) AS target_cohort_id,
                   s.id AS subject_id, s.subject_code, s.subject_name, s.credits, s.subject_type,
                   sm.semester_name, sm.school_year,
                   COALESCE(ut.full_name, 'Chưa phân công') AS teacher_name,
                   COALESCE(t.degree, '') AS degree,
                   (SELECT ss2.status FROM student_subjects ss2 WHERE ss2.student_id=? AND ss2.course_section_id=cs.id ORDER BY ss2.id DESC LIMIT 1) AS my_status,
                   0 AS has_passed, 0 AS has_failed
            FROM course_sections cs
            JOIN subjects s ON cs.subject_id=s.id
            JOIN semesters sm ON cs.semester_id=sm.id
            LEFT JOIN teachers t ON cs.teacher_id=t.id
            LEFT JOIN users ut ON t.user_id=ut.id
            WHERE cs.semester_id=?
              AND COALESCE(cs.data_mode, 'system') = ?
              AND cs.status IN ('open','full')
            ORDER BY s.subject_name, cs.section_code
        ");
        $stmtSec->bind_param('iis', $studentId, $semId, $studentDataMode);
    }
    $stmtSec->execute();
    $sections = $stmtSec->get_result()->fetch_all(MYSQLI_ASSOC);
    $stmtSec->close();

    // Đánh dấu trùng lịch và trùng môn cho từng lớp
    foreach ($sections as &$sec) {
        $secSlots = [];
        if (!empty($sec['day_sessions'])) {
            foreach (explode(',', $sec['day_sessions']) as $p) {
                $a = explode(':', trim($p));
                if (count($a) === 2) $secSlots[(int)$a[0]] = $a[1];
            }
        }
        $conflicts = [];
        foreach ($secSlots as $d => $s) {
            if (!empty($mySlots[$d][$s])) {
                $conflicts[] = ['day' => $d, 'session' => $s, 'with_subject' => $mySlots[$d][$s]];
            }
        }
        $sec['has_schedule_conflict'] = !empty($conflicts);
        $sec['schedule_conflicts'] = $conflicts;
        $sec['has_subject_duplicate'] = in_array((int)$sec['subject_id'], $mySubjectIds, true);
        // Môn đã đăng ký theo subject_id (bất kỳ lớp nào trong HK này)
        $sec['subject_registered'] = in_array((int)$sec['subject_id'], $mySubjectIds, true);
        // Môn trong CTĐT
        $sec['in_curriculum'] = empty($curriculumSubjectIds) || in_array((int)$sec['subject_id'], $curriculumSubjectIds, true);
        // Lớp dành cho khóa của SV
        $sec['is_my_cohort'] = ($cohortId > 0 && (int)($sec['target_cohort_id'] ?? 0) === $cohortId)
                               || (int)($sec['target_cohort_id'] ?? 0) === 0;
        // Học lại: đã học môn này nhưng chưa qua
        $sec['is_retake'] = in_array((int)$sec['subject_id'], $allFailedSubjectIds, true)
                            && !in_array((int)$sec['subject_id'], $allPassedSubjectIds, true);
        // Môn chung (general)
        $sec['is_general'] = ($sec['subject_type'] ?? '') === 'general';
    }
    unset($sec);

    // Lấy danh sách đã đăng ký trong học kỳ (để hiển thị bảng "đã đăng ký")
    $regListStmt = $conn->prepare("
        SELECT ss.id AS ss_id, ss.status AS reg_status, ss.register_date,
               cs.id AS course_section_id, cs.section_code, cs.room, cs.day_sessions,
               cs.start_date, cs.end_date, cs.tuition_fee,
               s.subject_code, s.subject_name, s.credits, s.subject_type,
               sm.semester_name, sm.school_year,
               COALESCE(ut.full_name, 'Chưa phân công') AS teacher_name,
               COALESCE(t.degree, '') AS degree
        FROM student_subjects ss
        JOIN course_sections cs ON ss.course_section_id=cs.id
        JOIN subjects s ON cs.subject_id=s.id
        JOIN semesters sm ON cs.semester_id=sm.id
        LEFT JOIN teachers t ON cs.teacher_id=t.id
        LEFT JOIN users ut ON t.user_id=ut.id
        WHERE ss.student_id=? AND ss.status IN ('registered','auto_enrolled') AND cs.semester_id=?
        ORDER BY s.subject_name
    ");
    $regListStmt->bind_param('ii', $studentId, $semId);
    $regListStmt->execute();
    $registeredList = $regListStmt->get_result()->fetch_all(MYSQLI_ASSOC);
    $regListStmt->close();

    $totalCredits = array_sum(array_column($registeredList, 'credits'));
    $totalFee = array_sum(array_column($registeredList, 'tuition_fee'));

    apiOk([
        'sections' => $sections,
        'registered' => $registeredList,
        'semester' => $semester,
        'reg_open' => $regOpen,
        'reg_message' => '',
        'total_credits' => $totalCredits,
        'total_fee' => $totalFee,
        'my_slots' => $mySlots,
        'cohort_id' => $cohortId,
        'my_subject_ids' => $mySubjectIds,
    ]);
}

// GET /api/students/my-evaluations — SV xem đợt/lớp cần đánh giá
if ($method === 'GET' && $action === 'my-evaluations') {
    if ($_SESSION['role'] !== 'student') apiError('Chỉ dành cho sinh viên', 403);
    $student = $conn->query("SELECT id FROM students WHERE user_id=" . (int)$_SESSION['user_id'] . " LIMIT 1")->fetch_assoc();
    if (!$student) apiError('Không tìm thấy thông tin sinh viên', 404);
    $studentId = (int)$student['id'];

    $questions = $conn->query("SELECT id, question_text, question_type FROM evaluation_questions WHERE status='show' ORDER BY id ASC")->fetch_all(MYSQLI_ASSOC);
    $totalQ = count($questions);
    $periods = $conn->query(
        "SELECT ep.*, sm.semester_name, sm.school_year, sm.id AS semester_id
         FROM evaluation_periods ep
         LEFT JOIN semesters sm ON ep.semester_id=sm.id
         WHERE ep.status='open'
         ORDER BY ep.created_at DESC"
    )->fetch_all(MYSQLI_ASSOC);

    foreach ($periods as &$period) {
        $stmt = $conn->prepare(
            "SELECT cs.id AS section_id, cs.section_code, cs.teacher_id,
                    sub.subject_name, sub.credits, ut.full_name AS teacher_name,
                    t.degree, f.faculty_name
             FROM student_subjects ss
             JOIN course_sections cs ON ss.course_section_id=cs.id
             JOIN subjects sub ON cs.subject_id=sub.id
             JOIN teachers t ON cs.teacher_id=t.id
             JOIN users ut ON t.user_id=ut.id
             LEFT JOIN faculties f ON t.faculty_id=f.id
             WHERE ss.student_id=? AND ss.status IN ('registered','auto_enrolled') AND cs.semester_id=?
             ORDER BY sub.subject_name"
        );
        $semId = (int)$period['semester_id'];
        $stmt->bind_param('ii', $studentId, $semId);
        $stmt->execute();
        $sections = $stmt->get_result()->fetch_all(MYSQLI_ASSOC);
        $stmt->close();
        foreach ($sections as &$section) {
            $chk = $conn->prepare("SELECT COUNT(DISTINCT question_id) AS cnt FROM student_evaluations WHERE student_id=? AND course_section_id=? AND period_id=?");
            $sectionId = (int)$section['section_id'];
            $periodId = (int)$period['id'];
            $chk->bind_param('iii', $studentId, $sectionId, $periodId);
            $chk->execute();
            $cnt = (int)($chk->get_result()->fetch_assoc()['cnt'] ?? 0);
            $chk->close();
            $section['evaluated'] = ($totalQ > 0 && $cnt >= $totalQ);
        }
        unset($section);
        $period['sections'] = $sections;
    }
    unset($period);

    apiOk(['questions' => $questions, 'periods' => $periods]);
}

// POST /api/students/submit-evaluation — SV gửi đánh giá giảng viên
// Giống student/evaluation.php: submit_evaluation action
if ($method === 'POST' && $action === 'submit-evaluation') {
    if ($_SESSION['role'] !== 'student') apiError('Chỉ dành cho sinh viên', 403);
    $student = $conn->query("SELECT id, data_mode, demo_batch_id FROM students WHERE user_id=" . (int)$_SESSION['user_id'] . " LIMIT 1")->fetch_assoc();
    if (!$student) apiError('Không tìm thấy thông tin sinh viên', 404);
    $studentId = (int)$student['id'];
    $studentDataMode = (($student['data_mode'] ?? 'system') === 'test') ? 'test' : 'system';
    $demoBatchId = (string)($student['demo_batch_id'] ?? '');

    $periodId  = (int)($body['period_id'] ?? 0);
    $sectionId = (int)($body['course_section_id'] ?? 0);
    $teacherId = (int)($body['teacher_id'] ?? 0);
    $ratings   = $body['ratings'] ?? [];   // [{question_id, rating}]
    $comments  = $body['comments'] ?? [];  // [{question_id, comment}]
    $extraComment = trim($body['extra_comment'] ?? '');

    if (!$periodId || !$sectionId || !$teacherId) apiError('period_id, course_section_id, teacher_id là bắt buộc');

    // Kiểm tra đợt đánh giá còn mở
    $chkPeriod = $conn->prepare("SELECT id FROM evaluation_periods WHERE id=? AND status='open'");
    $chkPeriod->bind_param('i', $periodId);
    $chkPeriod->execute();
    if ($chkPeriod->get_result()->num_rows === 0) apiError('Đợt đánh giá đã đóng hoặc không hợp lệ', 400);
    $chkPeriod->close();

    // Kiểm tra sinh viên có đăng ký lớp này không
    $chkSec = $conn->prepare("SELECT ss.id FROM student_subjects ss WHERE ss.student_id=? AND ss.course_section_id=? AND ss.status IN ('registered','auto_enrolled') LIMIT 1");
    $chkSec->bind_param('ii', $studentId, $sectionId);
    $chkSec->execute();
    if ($chkSec->get_result()->num_rows === 0) apiError('Bạn không có quyền đánh giá lớp học phần này', 403);
    $chkSec->close();

    // Lấy danh sách câu hỏi
    $questions = $conn->query("SELECT id, question_type FROM evaluation_questions WHERE status='show' ORDER BY id ASC")->fetch_all(MYSQLI_ASSOC);
    if (empty($questions)) apiError('Chưa có câu hỏi đánh giá nào', 400);

    // Kiểm tra đã đánh giá chưa
    $totalQ = count($questions);
    $chkDone = $conn->prepare("SELECT COUNT(DISTINCT question_id) AS cnt FROM student_evaluations WHERE student_id=? AND course_section_id=? AND period_id=?");
    $chkDone->bind_param('iii', $studentId, $sectionId, $periodId);
    $chkDone->execute();
    $doneCount = (int)($chkDone->get_result()->fetch_assoc()['cnt'] ?? 0);
    $chkDone->close();
    if ($doneCount >= $totalQ) apiError('Bạn đã đánh giá lớp học phần này rồi', 400);

    // Build answer map từ request
    $ratingMap = [];
    foreach ($ratings as $r) {
        $qid = (int)($r['question_id'] ?? 0);
        $val = (int)($r['rating'] ?? 0);
        if ($qid > 0 && $val >= 1 && $val <= 5) $ratingMap[$qid] = $val;
    }
    $commentMap = [];
    foreach ($comments as $c) {
        $qid = (int)($c['question_id'] ?? 0);
        $txt = trim($c['comment'] ?? '');
        if ($qid > 0) $commentMap[$qid] = $txt;
    }

    // Validate: tất cả câu hỏi rating phải có giá trị
    foreach ($questions as $q) {
        if ($q['question_type'] === 'rating' && empty($ratingMap[(int)$q['id']])) {
            apiError('Vui lòng đánh giá tất cả các câu hỏi sao (câu hỏi #' . $q['id'] . ')', 400);
        }
    }

    $conn->begin_transaction();
    try {
        foreach ($questions as $q) {
            $qid = (int)$q['id'];
            if ($q['question_type'] === 'rating') {
                $rating  = $ratingMap[$qid] ?? null;
                $comment = null;
            } else {
                $rating  = null;
                $comment = $commentMap[$qid] ?? null;
            }
            $ins = $conn->prepare("INSERT INTO student_evaluations (student_id, course_section_id, teacher_id, period_id, question_id, rating, comment, data_mode, demo_batch_id) VALUES (?,?,?,?,?,?,?,?,?)");
            $ins->bind_param('iiiiidsss', $studentId, $sectionId, $teacherId, $periodId, $qid, $rating, $comment, $studentDataMode, $demoBatchId);
            if (!$ins->execute()) {
                if ($conn->errno == 1062) throw new RuntimeException('Bạn đã đánh giá lớp học phần này rồi.');
                throw new RuntimeException('Lỗi lưu dữ liệu: ' . $conn->error);
            }
            $ins->close();
        }

        // Lưu góp ý thêm
        if ($extraComment !== '') {
            $conn->query("CREATE TABLE IF NOT EXISTS student_extra_comments (
                id INT AUTO_INCREMENT PRIMARY KEY,
                student_id INT NOT NULL, course_section_id INT NOT NULL,
                teacher_id INT NOT NULL, period_id INT NOT NULL,
                comment TEXT NOT NULL, data_mode VARCHAR(10) DEFAULT 'system',
                demo_batch_id VARCHAR(64) DEFAULT '',
                created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
                updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
                UNIQUE KEY unique_extra (student_id, course_section_id, period_id)
            )");
            $insExtra = $conn->prepare("INSERT INTO student_extra_comments (student_id, course_section_id, teacher_id, period_id, comment, data_mode, demo_batch_id) VALUES (?,?,?,?,?,?,?) ON DUPLICATE KEY UPDATE comment=VALUES(comment), updated_at=NOW()");
            $insExtra->bind_param('iiiisss', $studentId, $sectionId, $teacherId, $periodId, $extraComment, $studentDataMode, $demoBatchId);
            $insExtra->execute();
            $insExtra->close();
        }

        $conn->commit();
        apiOk(null, 'Gửi đánh giá thành công', 201);
    } catch (RuntimeException $e) {
        $conn->rollback();
        apiError($e->getMessage(), 400);
    }
}

// POST /api/students/submit-evaluation — SV gửi đánh giá giảng viên
// Giống student/evaluation.php: lưu student_evaluations + student_extra_comments
if ($method === 'POST' && $action === 'submit-evaluation') {
    if ($_SESSION['role'] !== 'student') apiError('Chỉ dành cho sinh viên', 403);
    $student = $conn->query("SELECT id, data_mode, demo_batch_id FROM students WHERE user_id=" . (int)$_SESSION['user_id'] . " LIMIT 1")->fetch_assoc();
    if (!$student) apiError('Không tìm thấy thông tin sinh viên', 404);
    $studentId = (int)$student['id'];
    $studentDataMode = (($student['data_mode'] ?? 'system') === 'test') ? 'test' : 'system';
    $demoBatchId = (string)($student['demo_batch_id'] ?? '');

    $periodId   = (int)($body['period_id'] ?? 0);
    $sectionId  = (int)($body['course_section_id'] ?? 0);
    $teacherId  = (int)($body['teacher_id'] ?? 0);
    $ratings    = $body['ratings'] ?? [];    // [{question_id, rating}]
    $comments   = $body['comments'] ?? [];   // [{question_id, comment}]
    $extraComment = trim($body['extra_comment'] ?? '');

    if (!$periodId || !$sectionId || !$teacherId) {
        apiError('period_id, course_section_id, teacher_id là bắt buộc');
    }

    // Kiểm tra đợt đánh giá còn mở
    $chkPeriod = $conn->prepare("SELECT id FROM evaluation_periods WHERE id=? AND status='open'");
    $chkPeriod->bind_param('i', $periodId);
    $chkPeriod->execute();
    if ($chkPeriod->get_result()->num_rows === 0) apiError('Đợt đánh giá đã đóng hoặc không hợp lệ', 400);
    $chkPeriod->close();

    // Kiểm tra sinh viên có đăng ký lớp này không
    $chkSec = $conn->prepare("SELECT ss.id FROM student_subjects ss WHERE ss.student_id=? AND ss.course_section_id=? AND ss.status IN ('registered','auto_enrolled') LIMIT 1");
    $chkSec->bind_param('ii', $studentId, $sectionId);
    $chkSec->execute();
    if ($chkSec->get_result()->num_rows === 0) apiError('Bạn không có quyền đánh giá lớp học phần này', 403);
    $chkSec->close();

    // Kiểm tra đã đánh giá chưa
    $chkDone = $conn->prepare("SELECT COUNT(*) AS c FROM student_evaluations WHERE student_id=? AND course_section_id=? AND period_id=?");
    $chkDone->bind_param('iii', $studentId, $sectionId, $periodId);
    $chkDone->execute();
    $doneCount = (int)($chkDone->get_result()->fetch_assoc()['c'] ?? 0);
    $chkDone->close();
    if ($doneCount > 0) apiError('Bạn đã đánh giá lớp học phần này rồi', 400);

    $conn->begin_transaction();
    try {
        // Lưu từng câu trả lời rating
        foreach ($ratings as $r) {
            $qid    = (int)($r['question_id'] ?? 0);
            $rating = (int)($r['rating'] ?? 0);
            if (!$qid || $rating < 1 || $rating > 5) {
                throw new Exception('Vui lòng đánh giá tất cả các câu hỏi sao (1-5).');
            }
            $ins = $conn->prepare("INSERT INTO student_evaluations (student_id, course_section_id, teacher_id, period_id, question_id, rating, comment, data_mode, demo_batch_id) VALUES (?,?,?,?,?,?,NULL,?,?)");
            $ins->bind_param('iiiiiiss', $studentId, $sectionId, $teacherId, $periodId, $qid, $rating, $studentDataMode, $demoBatchId);
            if (!$ins->execute()) {
                if ($conn->errno == 1062) throw new Exception('Bạn đã đánh giá lớp học phần này rồi.');
                throw new Exception('Lỗi lưu đánh giá: ' . $conn->error);
            }
            $ins->close();
        }
        // Lưu từng câu trả lời text
        foreach ($comments as $c) {
            $qid     = (int)($c['question_id'] ?? 0);
            $comment = trim($c['comment'] ?? '');
            if (!$qid) continue;
            $ins = $conn->prepare("INSERT INTO student_evaluations (student_id, course_section_id, teacher_id, period_id, question_id, rating, comment, data_mode, demo_batch_id) VALUES (?,?,?,?,?,NULL,?,?,?)");
            $ins->bind_param('iiiiisss', $studentId, $sectionId, $teacherId, $periodId, $qid, $comment, $studentDataMode, $demoBatchId);
            if (!$ins->execute()) {
                if ($conn->errno == 1062) throw new Exception('Bạn đã đánh giá lớp học phần này rồi.');
                throw new Exception('Lỗi lưu nhận xét: ' . $conn->error);
            }
            $ins->close();
        }
        $conn->commit();

        // Lưu góp ý thêm
        if ($extraComment !== '') {
            $conn->query("CREATE TABLE IF NOT EXISTS student_extra_comments (
                id INT AUTO_INCREMENT PRIMARY KEY,
                student_id INT NOT NULL, course_section_id INT NOT NULL,
                teacher_id INT NOT NULL, period_id INT NOT NULL,
                comment TEXT NOT NULL, data_mode VARCHAR(10) DEFAULT 'system',
                demo_batch_id VARCHAR(64) DEFAULT '',
                created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
                updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
                UNIQUE KEY unique_extra (student_id, course_section_id, period_id)
            )");
            $insExtra = $conn->prepare("INSERT INTO student_extra_comments (student_id, course_section_id, teacher_id, period_id, comment, data_mode, demo_batch_id) VALUES (?,?,?,?,?,?,?) ON DUPLICATE KEY UPDATE comment=VALUES(comment), updated_at=NOW()");
            if ($insExtra) {
                $insExtra->bind_param('iiiisss', $studentId, $sectionId, $teacherId, $periodId, $extraComment, $studentDataMode, $demoBatchId);
                $insExtra->execute();
                $insExtra->close();
            }
        }
        apiOk(null, 'Gửi đánh giá thành công');
    } catch (Exception $e) {
        $conn->rollback();
        apiError($e->getMessage());
    }
}

// GET /api/students/my-grades — SV xem điểm kèm trạng thái thi
// Giống student/grades.php: JOIN final_exam_schedules để lấy exam_date
if ($method === 'GET' && $action === 'my-grades') {
    if ($_SESSION['role'] !== 'student') apiError('Chỉ dành cho sinh viên', 403);
    $student = $conn->query("SELECT id FROM students WHERE user_id=" . (int)$_SESSION['user_id'] . " LIMIT 1")->fetch_assoc();
    if (!$student) apiError('Không tìm thấy thông tin sinh viên', 404);
    $studentId = (int)$student['id'];

    $stmt = $conn->prepare(
        "SELECT g.process_score, g.midterm_score, g.final_score, g.total_score, g.letter_grade, g.note,
                ss.status AS reg_status,
                s.subject_name, s.credits,
                cs.section_code,
                sm.semester_name, sm.school_year,
                fes.exam_date, fes.status AS exam_status
         FROM student_subjects ss
         JOIN course_sections cs ON ss.course_section_id=cs.id
         JOIN subjects s ON cs.subject_id=s.id
         JOIN semesters sm ON cs.semester_id=sm.id
         LEFT JOIN grades g ON g.student_subject_id=ss.id
         LEFT JOIN final_exam_schedules fes ON fes.course_section_id=cs.id AND fes.status != 'cancelled'
         WHERE ss.student_id=? AND ss.status != 'cancelled'
         ORDER BY sm.id DESC, s.subject_name"
    );
    $stmt->bind_param('i', $studentId);
    $stmt->execute();
    $rows = $stmt->get_result()->fetch_all(MYSQLI_ASSOC);
    $stmt->close();

    // Tính GPA tích lũy (weighted)
    $totalCredits = 0; $totalWeighted = 0; $passCredits = 0;
    foreach ($rows as $r) {
        if ($r['total_score'] !== null) {
            $totalCredits += (int)$r['credits'];
            $totalWeighted += (float)$r['total_score'] * (int)$r['credits'];
            if ((float)$r['final_score'] >= 5.0) $passCredits += (int)$r['credits'];
        }
    }
    $gpa = $totalCredits > 0 ? round($totalWeighted / $totalCredits, 2) : null;

    apiOk(['grades' => $rows, 'gpa' => $gpa, 'total_credits' => $totalCredits, 'pass_credits' => $passCredits]);
}

// GET /api/students/dashboard-stats — thống kê cho dashboard sinh viên
if ($method === 'GET' && $action === 'dashboard-stats') {
    if ($_SESSION['role'] !== 'student') apiError('Chỉ dành cho sinh viên', 403);
    $student = $conn->query("SELECT id FROM students WHERE user_id=" . (int)$_SESSION['user_id'] . " LIMIT 1")->fetch_assoc();
    if (!$student) apiError('Không tìm thấy thông tin sinh viên', 404);
    $studentId = (int)$student['id'];

    // Học kỳ hiện tại
    $semester = $conn->query("SELECT * FROM semesters WHERE status='open' ORDER BY id DESC LIMIT 1")->fetch_assoc();
    $semId = $semester ? (int)$semester['id'] : 0;

    // Số môn đang học trong HK hiện tại
    $regCount = 0;
    if ($semId) {
        $r = $conn->query("SELECT COUNT(*) AS c FROM student_subjects ss JOIN course_sections cs ON cs.id=ss.course_section_id WHERE ss.student_id=$studentId AND ss.status IN ('registered','auto_enrolled') AND cs.semester_id=$semId");
        $regCount = (int)($r->fetch_assoc()['c'] ?? 0);
    }

    // Số môn hoàn thành
    $doneCount = (int)($conn->query("SELECT COUNT(*) AS c FROM student_subjects WHERE student_id=$studentId AND status='completed'")->fetch_assoc()['c'] ?? 0);

    // GPA
    $avgRow = $conn->query("SELECT AVG(g.total_score) AS avg FROM grades g JOIN student_subjects ss ON g.student_subject_id=ss.id WHERE ss.student_id=$studentId AND g.total_score IS NOT NULL")->fetch_assoc();
    $avgScore = $avgRow['avg'] !== null ? round((float)$avgRow['avg'], 2) : null;

    // Thông báo mới nhất
    $notifs = $conn->query("SELECT id, title, content, type, created_at FROM notifications WHERE status='show' ORDER BY created_at DESC LIMIT 4")->fetch_all(MYSQLI_ASSOC);

    // Trạng thái đăng ký
    $regOpen = false;
    $regEnd = null;
    if ($semester) {
        $rs = $semester['register_start'] ? strtotime($semester['register_start']) : 0;
        $re = $semester['register_end']   ? strtotime($semester['register_end'])   : 0;
        $regOpen = $rs && $re && time() >= $rs && time() <= $re;
        $regEnd = $semester['register_end'];
    }

    apiOk([
        'reg_count'    => $regCount,
        'done_count'   => $doneCount,
        'avg_score'    => $avgScore,
        'semester'     => $semester,
        'reg_open'     => $regOpen,
        'reg_end'      => $regEnd,
        'notifications' => $notifs,
    ]);
}

// POST /api/students/{id}/register — SV đăng ký môn
if ($method === 'POST' && $id && $action === 'register') {
    if ($_SESSION['role'] !== 'student') apiError('Chỉ sinh viên mới được đăng ký', 403);

    $sectionId = (int)($body['course_section_id'] ?? 0);
    if (!$sectionId) apiError('course_section_id là bắt buộc');

    // Kiểm tra học kỳ mở đăng ký
    $sem = $conn->query("SELECT * FROM semesters WHERE status='open' AND register_start<=NOW() AND register_end>=NOW() LIMIT 1")->fetch_assoc();
    if (!$sem) apiError('Hiện không trong thời gian đăng ký học phần');

    // Kiểm tra nợ học phí
    $studentRow = $conn->query("SELECT id, data_mode, demo_batch_id FROM students WHERE user_id={$_SESSION['user_id']} LIMIT 1")->fetch_assoc();
    $myStudentId = (int)$studentRow['id'];
    $studentDataMode = (($studentRow['data_mode'] ?? 'system') === 'test') ? 'test' : 'system';
    $demoBatchId = (string)($studentRow['demo_batch_id'] ?? '');
    $policy = academicPolicyValidateStudentRegistration($conn, $myStudentId, $sectionId);
    if (!$policy['ok']) {
        apiError($policy['message']);
    }
    if (function_exists('getTuitionLockStatus')) {
        $lock = getTuitionLockStatus($myStudentId);
        if (!empty($lock['locked'])) {
            apiError($lock['message'] ?: 'Bạn đang nợ học phí quá hạn. Vui lòng đóng học phí trước khi đăng ký');
        }
    }

    // Kiểm tra đã đăng ký chưa
    $chk = $conn->prepare("SELECT id, status FROM student_subjects WHERE student_id=? AND course_section_id=? LIMIT 1");
    $chk->bind_param('ii', $myStudentId, $sectionId);
    $chk->execute();
    $existing = $chk->get_result()->fetch_assoc();
    $chk->close();
    if ($existing && $existing['status'] !== 'cancelled') apiError('Bạn đã đăng ký lớp học phần này rồi');

    // Kiểm tra còn chỗ
    $sec = $conn->query("SELECT max_students, current_students, status FROM course_sections WHERE id=$sectionId LIMIT 1")->fetch_assoc();
    if (!$sec || $sec['status'] !== 'open') apiError('Lớp học phần không mở đăng ký');
    if ($sec['current_students'] >= $sec['max_students']) apiError('Lớp học phần đã đầy');

    if ($existing) {
        $stmt = $conn->prepare("UPDATE student_subjects SET status='registered', register_date=NOW(), data_mode=?, demo_batch_id=? WHERE id=? AND student_id=? AND status='cancelled'");
        $stmt->bind_param('ssii', $studentDataMode, $demoBatchId, $existing['id'], $myStudentId);
    } else {
        $stmt = $conn->prepare("INSERT INTO student_subjects (student_id, course_section_id, status, data_mode, demo_batch_id) VALUES (?,?,'registered',?,?)");
        $stmt->bind_param('iiss', $myStudentId, $sectionId, $studentDataMode, $demoBatchId);
    }
    if ($stmt->execute()) {
        $conn->query("UPDATE course_sections SET current_students=current_students+1 WHERE id=$sectionId");
        $semId = (int)($conn->query("SELECT semester_id FROM course_sections WHERE id=$sectionId LIMIT 1")->fetch_assoc()['semester_id'] ?? 0);
        if (function_exists('syncStudentTuitionInvoiceFromRegistrations')) {
            syncStudentTuitionInvoiceFromRegistrations($myStudentId, $semId);
        }
        $stmt->close();
        apiOk(['student_id' => $myStudentId, 'course_section_id' => $sectionId], 'Đăng ký thành công', 201);
    }
    apiError('Lỗi đăng ký: ' . $conn->error);
}

// DELETE /api/students/{id}/register/{sectionId} — Hủy đăng ký
// Chấp nhận cả /students/me/register/{sectionId} và /students/{id}/register/{sectionId}
if ($method === 'DELETE' && $id !== null && $action === 'register') {
    if ($_SESSION['role'] !== 'student') apiError('Chỉ sinh viên mới được hủy đăng ký', 403);
    $sectionId = (int)($parts[3] ?? 0);
    if (!$sectionId) apiError('course_section_id không hợp lệ');
    $myStudentId = (int)$conn->query("SELECT id FROM students WHERE user_id={$_SESSION['user_id']} LIMIT 1")->fetch_assoc()['id'];

    $stmt = $conn->prepare("UPDATE student_subjects SET status='cancelled' WHERE student_id=? AND course_section_id=? AND status='registered'");
    $stmt->bind_param('ii', $myStudentId, $sectionId);
    $stmt->execute();
    if ($stmt->affected_rows > 0) {
        $semId = (int)($conn->query("SELECT semester_id FROM course_sections WHERE id=$sectionId LIMIT 1")->fetch_assoc()['semester_id'] ?? 0);
        $conn->query("UPDATE course_sections SET current_students=GREATEST(0,current_students-1) WHERE id=$sectionId");
        if (function_exists('syncStudentTuitionInvoiceFromRegistrations')) {
            syncStudentTuitionInvoiceFromRegistrations($myStudentId, $semId);
        }
        $stmt->close();
        apiOk(null, 'Đã hủy đăng ký');
    }
    apiError('Không tìm thấy đăng ký hoặc đã hủy rồi');
}

