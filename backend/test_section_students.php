<?php
require_once 'config/database.php';
require_once 'config/app.php';
require_once 'includes/auth.php';
require_once 'includes/jwt.php';

// Login as teacher gv004
$stmt = $conn->prepare("SELECT * FROM users WHERE username='gv004' LIMIT 1");
$stmt->execute();
$user = $stmt->get_result()->fetch_assoc();
$stmt->close();
$token = jwtEncode(['uid'=>(int)$user['id'],'sub'=>$user['username'],'role'=>$user['role'],'name'=>$user['full_name']]);

// Find section KTCH010_01
$r = $conn->query("SELECT cs.id, cs.section_code, cs.teacher_id, cs.current_students, t.id as tid FROM course_sections cs LEFT JOIN teachers t ON cs.teacher_id=t.id WHERE cs.section_code='KTCH010_01' LIMIT 1");
$sec = $r->fetch_assoc();
echo "Section: " . json_encode($sec) . "\n";

// Check teacher id for gv004
$r2 = $conn->query("SELECT t.id FROM teachers t JOIN users u ON t.user_id=u.id WHERE u.username='gv004' LIMIT 1");
$teacher = $r2->fetch_assoc();
echo "Teacher id for gv004: " . ($teacher['id'] ?? 'NULL') . "\n";

// Check students in this section
$r3 = $conn->query("SELECT ss.id, ss.status, u.full_name FROM student_subjects ss JOIN students st ON ss.student_id=st.id JOIN users u ON st.user_id=u.id WHERE ss.course_section_id=" . (int)$sec['id']);
echo "Students in section:\n";
while ($row = $r3->fetch_assoc()) {
    echo "  " . $row['full_name'] . " status=" . $row['status'] . "\n";
}

// Test API call
$context = stream_context_create(['http' => [
    'method' => 'GET',
    'header' => "Authorization: Bearer $token\r\nAccept: application/json\r\n",
    'ignore_errors' => true,
]]);
$resp = file_get_contents('http://localhost:3000/backend/api/teachers/my-section-students?section_id=' . (int)$sec['id'], false, $context);
echo "API response: $resp\n";
