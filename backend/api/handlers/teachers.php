<?php
/** API: /api/teachers */
requireApiAuth();

// GET /api/teachers
if ($method === 'GET' && !$action) {
    $facultyId = (int)($_GET['faculty_id'] ?? 0);
    $degree    = trim($_GET['degree'] ?? '');
    $search    = trim($_GET['q'] ?? '');
    $page      = max(1, (int)($_GET['page'] ?? 1));
    $perPage   = min(100, max(1, (int)($_GET['per_page'] ?? 20)));

    $where = ['1=1']; $types = ''; $params = [];
    if ($facultyId) { $where[] = 't.faculty_id=?'; $types .= 'i'; $params[] = $facultyId; }
    if ($degree)    { $where[] = 't.degree=?';      $types .= 's'; $params[] = $degree; }
    if ($search)    {
        $where[] = '(u.full_name LIKE ? OR t.teacher_code LIKE ?)';
        $like = "%$search%"; $types .= 'ss'; $params[] = $like; $params[] = $like;
    }
    $whereSQL = implode(' AND ', $where);

    $stmtCnt = $conn->prepare("SELECT COUNT(*) AS c FROM teachers t JOIN users u ON t.user_id=u.id WHERE $whereSQL");
    if ($types) $stmtCnt->bind_param($types, ...$params);
    $stmtCnt->execute();
    $total = (int)($stmtCnt->get_result()->fetch_assoc()['c'] ?? 0);
    $stmtCnt->close();

    $offset = ($page - 1) * $perPage;
    $stmtData = $conn->prepare(
        "SELECT t.id, t.teacher_code, t.degree, t.specialization,
                u.full_name, u.email, u.phone, u.avatar,
                f.faculty_name, f.id AS faculty_id
         FROM teachers t
         JOIN users u ON t.user_id=u.id
         LEFT JOIN faculties f ON t.faculty_id=f.id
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

    apiOk(['data' => $rows, 'total' => $total, 'page' => $page, 'per_page' => $perPage]);
}

// GET /api/teachers/me
if ($method === 'GET' && $action === 'me') {
    if ($_SESSION['role'] !== 'teacher') apiError('Chỉ dành cho giảng viên', 403);
    $stmt = $conn->prepare(
        "SELECT t.*, u.full_name, u.email, u.phone, u.avatar, f.faculty_name
         FROM teachers t JOIN users u ON t.user_id=u.id LEFT JOIN faculties f ON t.faculty_id=f.id
         WHERE t.user_id=? LIMIT 1"
    );
    $stmt->bind_param('i', $_SESSION['user_id']);
    $stmt->execute();
    $row = $stmt->get_result()->fetch_assoc();
    $stmt->close();
    if (!$row) apiError('Không tìm thấy thông tin giảng viên', 404);
    apiOk($row);
}

// GET /api/teachers/my-courses
if ($method === 'GET' && $action === 'my-courses') {
    if ($_SESSION['role'] !== 'teacher') apiError('Chỉ dành cho giảng viên', 403);
    $teacher = $conn->query("SELECT id FROM teachers WHERE user_id=" . (int)$_SESSION['user_id'] . " LIMIT 1")->fetch_assoc();
    if (!$teacher) apiError('Không tìm thấy thông tin giảng viên', 404);
    $teacherId = (int)$teacher['id'];
    $semId = (int)($_GET['semester_id'] ?? 0);

    $sql = "SELECT cs.id, cs.section_code, cs.status, cs.max_students, cs.current_students,
                   cs.room, cs.day_sessions, cs.start_date, cs.end_date,
                   sub.subject_name, sub.subject_code, sub.credits, sub.subject_type,
                   sm.id AS semester_id, sm.semester_name, sm.school_year,
                   sm.start_date AS sem_start, sm.end_date AS sem_end
            FROM course_sections cs
            JOIN subjects sub ON cs.subject_id=sub.id
            JOIN semesters sm ON cs.semester_id=sm.id
            WHERE cs.teacher_id=?";
    $types = 'i'; $params = [$teacherId];
    if ($semId) { $sql .= " AND cs.semester_id=?"; $types .= 'i'; $params[] = $semId; }
    $sql .= " ORDER BY sm.id DESC, sub.subject_name";
    $stmt = $conn->prepare($sql);
    $stmt->bind_param($types, ...$params);
    $stmt->execute();
    $rows = $stmt->get_result()->fetch_all(MYSQLI_ASSOC);
    $stmt->close();
    apiOk($rows);
}

// GET /api/teachers/my-section-students?section_id=X
if ($method === 'GET' && $action === 'my-section-students') {
    if ($_SESSION['role'] !== 'teacher') apiError('Chỉ dành cho giảng viên', 403);
    $teacher = $conn->query("SELECT id FROM teachers WHERE user_id=" . (int)$_SESSION['user_id'] . " LIMIT 1")->fetch_assoc();
    if (!$teacher) apiError('Không tìm thấy thông tin giảng viên', 404);
    $teacherId = (int)$teacher['id'];
    $sectionId = (int)($_GET['section_id'] ?? 0);
    if (!$sectionId) apiError('section_id là bắt buộc');

    $chk = $conn->prepare("SELECT id FROM course_sections WHERE id=? AND teacher_id=? LIMIT 1");
    $chk->bind_param('ii', $sectionId, $teacherId);
    $chk->execute();
    if ($chk->get_result()->num_rows === 0) apiError('Không có quyền xem lớp này', 403);
    $chk->close();

    $stmt = $conn->prepare(
        "SELECT ss.id AS enrollment_id, ss.status AS enrollment_status, ss.register_date,
                st.id AS student_id, st.student_code, u.full_name, u.email,
                cl.class_name,
                g.process_score, g.midterm_score, g.final_score, g.total_score, g.letter_grade
         FROM student_subjects ss
         JOIN students st ON ss.student_id=st.id
         JOIN users u ON st.user_id=u.id
         LEFT JOIN classes cl ON st.class_id=cl.id
         LEFT JOIN grades g ON g.student_subject_id=ss.id
         WHERE ss.course_section_id=? AND ss.status IN ('registered','auto_enrolled')
         ORDER BY u.full_name"
    );
    $stmt->bind_param('i', $sectionId);
    $stmt->execute();
    $rows = $stmt->get_result()->fetch_all(MYSQLI_ASSOC);
    $stmt->close();
    apiOk($rows);
}

// GET /api/teachers/my-grade-windows — lấy các lớp đang trong hạn nhập điểm
// Giống teacher/grades.php: getTeacherOpenGradeSections
if ($method === 'GET' && $action === 'my-grade-windows') {
    if ($_SESSION['role'] !== 'teacher') apiError('Chỉ dành cho giảng viên', 403);
    require_once __DIR__ . '/../../includes/grade_windows.php';
    $teacher = $conn->query("SELECT id FROM teachers WHERE user_id=" . (int)$_SESSION['user_id'] . " LIMIT 1")->fetch_assoc();
    if (!$teacher) apiError('Không tìm thấy thông tin giảng viên', 404);
    $teacherId = (int)$teacher['id'];
    $openSections = getTeacherOpenGradeSections($conn, $teacherId);
    apiOk($openSections);
}

// GET /api/teachers/my-evaluations?period_id=X
if ($method === 'GET' && $action === 'my-evaluations') {
    if ($_SESSION['role'] !== 'teacher') apiError('Chỉ dành cho giảng viên', 403);
    $teacher = $conn->query("SELECT id FROM teachers WHERE user_id=" . (int)$_SESSION['user_id'] . " LIMIT 1")->fetch_assoc();
    if (!$teacher) apiError('Không tìm thấy thông tin giảng viên', 404);
    $teacherId = (int)$teacher['id'];
    $periodId = (int)($_GET['period_id'] ?? 0);

    $periods = $conn->query(
        "SELECT ep.*, sm.semester_name, sm.school_year
         FROM evaluation_periods ep
         LEFT JOIN semesters sm ON ep.semester_id=sm.id
         ORDER BY ep.created_at DESC"
    )->fetch_all(MYSQLI_ASSOC);

    if (!$periodId && !empty($periods)) $periodId = (int)$periods[0]['id'];
    $results = [];
    if ($periodId) {
        $stmt = $conn->prepare(
            "SELECT cs.id AS section_id, cs.section_code,
                    sub.subject_name, sub.credits,
                    sm.semester_name, sm.school_year,
                    COUNT(DISTINCT se.student_id) AS response_count,
                    ROUND(AVG(se.rating), 2) AS avg_rating
             FROM student_evaluations se
             JOIN course_sections cs ON se.course_section_id=cs.id
             JOIN subjects sub ON cs.subject_id=sub.id
             JOIN semesters sm ON cs.semester_id=sm.id
             WHERE se.period_id=? AND se.teacher_id=?
             GROUP BY se.course_section_id
             ORDER BY cs.section_code"
        );
        $stmt->bind_param('ii', $periodId, $teacherId);
        $stmt->execute();
        $results = $stmt->get_result()->fetch_all(MYSQLI_ASSOC);
        $stmt->close();
    }
    apiOk(['periods' => $periods, 'active_period_id' => $periodId, 'results' => $results]);
}

// GET /api/teachers/{id}/courses
if ($method === 'GET' && $id && $action === 'courses') {
    $semId = (int)($_GET['semester_id'] ?? 0);
    $sql = "SELECT cs.id, cs.section_code, cs.status, cs.max_students, cs.current_students,
                   cs.room, cs.day_sessions, cs.start_date, cs.end_date,
                   s.subject_name, s.credits, sm.semester_name, sm.school_year
            FROM course_sections cs
            JOIN subjects s ON cs.subject_id=s.id
            JOIN semesters sm ON cs.semester_id=sm.id
            WHERE cs.teacher_id=?";
    $types = 'i'; $params = [$id];
    if ($semId) { $sql .= " AND cs.semester_id=?"; $types .= 'i'; $params[] = $semId; }
    $sql .= " ORDER BY sm.id DESC, s.subject_name";
    $stmt = $conn->prepare($sql);
    $stmt->bind_param($types, ...$params);
    $stmt->execute();
    $rows = $stmt->get_result()->fetch_all(MYSQLI_ASSOC);
    $stmt->close();
    apiOk($rows);
}

// GET /api/teachers/my-evaluation-detail?section_id=X&period_id=Y
// Chi tiết đánh giá theo từng câu hỏi cho một lớp (giống teacher/evaluation.php detail tab)
if ($method === 'GET' && $action === 'my-evaluation-detail') {
    if ($_SESSION['role'] !== 'teacher') apiError('Chỉ dành cho giảng viên', 403);
    $teacher = $conn->query("SELECT id FROM teachers WHERE user_id=" . (int)$_SESSION['user_id'] . " LIMIT 1")->fetch_assoc();
    if (!$teacher) apiError('Không tìm thấy thông tin giảng viên', 404);
    $teacherId = (int)$teacher['id'];
    $sectionId = (int)($_GET['section_id'] ?? 0);
    $periodId  = (int)($_GET['period_id'] ?? 0);
    if (!$sectionId || !$periodId) apiError('section_id và period_id là bắt buộc');

    // Kiểm tra lớp thuộc giảng viên
    $chk = $conn->prepare("SELECT id FROM course_sections WHERE id=? AND teacher_id=? LIMIT 1");
    $chk->bind_param('ii', $sectionId, $teacherId);
    $chk->execute();
    if ($chk->get_result()->num_rows === 0) apiError('Không có quyền xem lớp này', 403);
    $chk->close();

    // Thông tin lớp
    $infoStmt = $conn->prepare(
        "SELECT cs.section_code, sub.subject_name, sm.semester_name, sm.school_year
         FROM course_sections cs
         JOIN subjects sub ON cs.subject_id=sub.id
         JOIN semesters sm ON cs.semester_id=sm.id
         WHERE cs.id=? LIMIT 1"
    );
    $infoStmt->bind_param('i', $sectionId);
    $infoStmt->execute();
    $sectionInfo = $infoStmt->get_result()->fetch_assoc();
    $infoStmt->close();

    // Thống kê theo từng câu hỏi
    $qStmt = $conn->prepare(
        "SELECT eq.id AS q_id, eq.question_text, eq.question_type,
                ROUND(AVG(se.rating), 2) AS avg_rating,
                COUNT(se.id) AS answer_count,
                SUM(CASE WHEN se.rating=5 THEN 1 ELSE 0 END) AS cnt5,
                SUM(CASE WHEN se.rating=4 THEN 1 ELSE 0 END) AS cnt4,
                SUM(CASE WHEN se.rating=3 THEN 1 ELSE 0 END) AS cnt3,
                SUM(CASE WHEN se.rating=2 THEN 1 ELSE 0 END) AS cnt2,
                SUM(CASE WHEN se.rating=1 THEN 1 ELSE 0 END) AS cnt1,
                GROUP_CONCAT(se.comment SEPARATOR '|||') AS comments
         FROM evaluation_questions eq
         LEFT JOIN student_evaluations se
             ON se.question_id=eq.id
             AND se.course_section_id=?
             AND se.period_id=?
             AND se.teacher_id=?
         WHERE eq.status='show'
         GROUP BY eq.id
         ORDER BY eq.id ASC"
    );
    $qStmt->bind_param('iii', $sectionId, $periodId, $teacherId);
    $qStmt->execute();
    $questions = $qStmt->get_result()->fetch_all(MYSQLI_ASSOC);
    $qStmt->close();

    // Số SV đã đánh giá (ẩn danh — chỉ đếm)
    $svStmt = $conn->prepare(
        "SELECT COUNT(DISTINCT se.student_id) AS response_count
         FROM student_evaluations se
         WHERE se.course_section_id=? AND se.period_id=? AND se.teacher_id=?"
    );
    $svStmt->bind_param('iii', $sectionId, $periodId, $teacherId);
    $svStmt->execute();
    $responseCount = (int)($svStmt->get_result()->fetch_assoc()['response_count'] ?? 0);
    $svStmt->close();

    // Góp ý thêm từ student_extra_comments (nếu bảng tồn tại)
    $extraComments = [];
    $hasExtra = $conn->query("SHOW TABLES LIKE 'student_extra_comments'")->num_rows > 0;
    if ($hasExtra) {
        $extStmt = $conn->prepare(
            "SELECT comment, created_at
             FROM student_extra_comments
             WHERE course_section_id=? AND period_id=? AND teacher_id=?
             ORDER BY created_at ASC"
        );
        $extStmt->bind_param('iii', $sectionId, $periodId, $teacherId);
        $extStmt->execute();
        $extraComments = $extStmt->get_result()->fetch_all(MYSQLI_ASSOC);
        $extStmt->close();
    }

    apiOk([
        'section'        => $sectionInfo,
        'questions'      => $questions,
        'response_count' => $responseCount,
        'extra_comments' => $extraComments,
    ]);
}

// GET /api/teachers/export-section-students?section_id=X&format=csv
// Xuất danh sách sinh viên dưới dạng CSV (UTF-8 BOM) — dùng Bearer token từ app
if ($method === 'GET' && $action === 'export-section-students') {
    if ($_SESSION['role'] !== 'teacher') apiError('Chỉ dành cho giảng viên', 403);
    $teacher = $conn->query("SELECT id FROM teachers WHERE user_id=" . (int)$_SESSION['user_id'] . " LIMIT 1")->fetch_assoc();
    if (!$teacher) apiError('Không tìm thấy thông tin giảng viên', 404);
    $teacherId = (int)$teacher['id'];
    $sectionId = (int)($_GET['section_id'] ?? 0);
    if (!$sectionId) apiError('section_id là bắt buộc');

    // Kiểm tra lớp thuộc giảng viên
    $chk = $conn->prepare("SELECT cs.id, cs.section_code, sub.subject_name, sub.subject_code, sm.semester_name, sm.school_year
        FROM course_sections cs
        JOIN subjects sub ON cs.subject_id=sub.id
        JOIN semesters sm ON cs.semester_id=sm.id
        WHERE cs.id=? AND cs.teacher_id=? LIMIT 1");
    $chk->bind_param('ii', $sectionId, $teacherId);
    $chk->execute();
    $section = $chk->get_result()->fetch_assoc();
    $chk->close();
    if (!$section) apiError('Không có quyền xuất lớp này', 403);

    $stmt = $conn->prepare(
        "SELECT st.student_code, u.full_name, st.gender, u.email, cl.class_name,
                ss.status, ss.register_date,
                g.process_score, g.midterm_score, g.final_score, g.total_score, g.letter_grade
         FROM student_subjects ss
         JOIN students st ON ss.student_id=st.id
         JOIN users u ON st.user_id=u.id
         LEFT JOIN classes cl ON st.class_id=cl.id
         LEFT JOIN grades g ON g.student_subject_id=ss.id
         WHERE ss.course_section_id=? AND ss.status IN ('registered','auto_enrolled')
         ORDER BY u.full_name"
    );
    $stmt->bind_param('i', $sectionId);
    $stmt->execute();
    $students = $stmt->get_result()->fetch_all(MYSQLI_ASSOC);
    $stmt->close();

    // Trả về JSON để Flutter tự tạo file
    apiOk([
        'section'  => $section,
        'students' => $students,
        'count'    => count($students),
    ]);
}

// GET /api/teachers/{id}/workload
if ($method === 'GET' && $id && $action === 'workload') {
    $semId = (int)($_GET['semester_id'] ?? 0);
    if (!$semId) {
        $sem = $conn->query("SELECT id FROM semesters WHERE status IN ('active','open') ORDER BY id DESC LIMIT 1")->fetch_assoc();
        $semId = $sem ? (int)$sem['id'] : 0;
    }
    $stmt = $conn->prepare(
        "SELECT SUM(s.credits) AS total_credits, COUNT(cs.id) AS total_sections
         FROM course_sections cs
         JOIN subjects s ON cs.subject_id=s.id
         WHERE cs.teacher_id=? AND cs.semester_id=? AND cs.status IN ('open','closed')"
    );
    $stmt->bind_param('ii', $id, $semId);
    $stmt->execute();
    $row = $stmt->get_result()->fetch_assoc();
    $stmt->close();
    apiOk([
        'teacher_id'     => $id,
        'semester_id'    => $semId,
        'total_credits'  => (int)($row['total_credits'] ?? 0),
        'total_sections' => (int)($row['total_sections'] ?? 0),
        'is_overloaded'  => (int)($row['total_credits'] ?? 0) > 20,
    ]);
}
