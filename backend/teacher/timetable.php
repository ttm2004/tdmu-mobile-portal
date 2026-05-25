<?php
require_once '../config/database.php';
require_once '../includes/auth.php';
require_once '../includes/grade_windows.php';
require_once '../academic/includes/academic_helpers.php';
requireRole('teacher');

$stmt = $conn->prepare("SELECT t.*, u.full_name FROM teachers t JOIN users u ON t.user_id=u.id WHERE t.user_id=?");
$stmt->bind_param('i', $_SESSION['user_id']);
$stmt->execute();
$teacher = $stmt->get_result()->fetch_assoc();
$stmt->close();

// Đảm bảo cột schedule_data tồn tại
$colCheck = $conn->query("SHOW COLUMNS FROM course_sections LIKE 'schedule_data'");
if ($colCheck->num_rows == 0) {
    $conn->query("ALTER TABLE course_sections ADD COLUMN schedule_data JSON NULL AFTER schedule_text");
}

// Lấy tất cả lớp học phần được phân công kèm lịch học
$stmt = $conn->prepare("
    SELECT cs.id as section_id, cs.section_code, cs.schedule_text, cs.schedule_data,
           cs.day_sessions, cs.start_date, cs.end_date, cs.data_mode as section_data_mode,
           cs.room, cs.max_students, cs.current_students, cs.status,
           s.subject_name, s.credits, s.subject_code,
           COALESCE(NULLIF(s.total_periods,0), s.theory_periods + s.practice_periods, s.credits * 15, 45) AS total_periods,
           sm.semester_name, sm.school_year, sm.data_mode as semester_data_mode,
           sm.id as semester_id, sm.start_date as sem_start, sm.end_date as sem_end
    FROM course_sections cs
    JOIN subjects s ON cs.subject_id = s.id
    JOIN semesters sm ON cs.semester_id = sm.id
    WHERE cs.teacher_id = ?
    ORDER BY sm.school_year DESC, sm.semester_name, s.subject_name
");
$stmt->bind_param('i', $teacher['id']);
$stmt->execute();
$allCourses = $stmt->get_result()->fetch_all(MYSQLI_ASSOC);
$stmt->close();

/**
 * Fallback: parse schedule_text thành schedule_data JSON
 * Hỗ trợ format: "Thứ 2, tiết 1-3", "Thứ 3, tiết 4-6", v.v.
 */
function parseScheduleText(string $text): array {
    $slots = [];
    $dayMap = [
        'thứ 2'=>2,'thu 2'=>2,'t2'=>2,
        'thứ 3'=>3,'thu 3'=>3,'t3'=>3,
        'thứ 4'=>4,'thu 4'=>4,'t4'=>4,
        'thứ 5'=>5,'thu 5'=>5,'t5'=>5,
        'thứ 6'=>6,'thu 6'=>6,'t6'=>6,
        'thứ 7'=>7,'thu 7'=>7,'t7'=>7,
        'chủ nhật'=>8,'chu nhat'=>8,'cn'=>8,
    ];
    // Tách nhiều lịch phân cách bởi ";" hoặc ","
    $parts = preg_split('/[;]+/', $text);
    foreach ($parts as $part) {
        $part = trim(strtolower($part));
        $dayNum = null;
        foreach ($dayMap as $key => $num) {
            if (str_contains($part, $key)) { $dayNum = $num; break; }
        }
        if (!$dayNum) continue;
        // Lấy số tiết đầu
        preg_match('/tiết\s*(\d+)/ui', $part, $m);
        $periodStart = isset($m[1]) ? intval($m[1]) : 1;
        // Xác định buổi theo tiết
        if ($periodStart <= 5)      $session = 'sang';
        elseif ($periodStart <= 10) $session = 'chieu';
        else                        continue;
        $slots[] = ['day' => $dayNum, 'session' => $session, 'period_start' => $periodStart];
    }
    return $slots;
}

// Nhóm theo học kỳ
$bySemester = [];
foreach ($allCourses as $c) {
    $key = $c['semester_id'];
    $bySemester[$key]['info']       = $c['semester_name'] . ' ' . $c['school_year'];
    $bySemester[$key]['start_date'] = $c['sem_start'];
    $bySemester[$key]['end_date']   = $c['sem_end'];
    $bySemester[$key]['data_mode']  = (($c['semester_data_mode'] ?? 'system') === 'test' || ($c['section_data_mode'] ?? 'system') === 'test')
        ? 'test'
        : ($bySemester[$key]['data_mode'] ?? 'system');
    $bySemester[$key]['courses'][]  = $c;
}

$selectedSem = intval($_GET['semester_id'] ?? (array_key_first($bySemester) ?? 0));
$scheduleChanges = [];
if (isset($bySemester[$selectedSem])) {
    $scheduleChanges = academicScheduleChangesBySection(
        $conn,
        array_column($bySemester[$selectedSem]['courses'], 'section_id')
    );
}

$SESSIONS = [
    'sang'  => ['label'=>'Sáng',  'color'=>'#e3f2fd','border'=>'#1976d2','text'=>'#0d47a1','time'=>'7h00 - 11h20'],
    'chieu' => ['label'=>'Chiều', 'color'=>'#fff3e0','border'=>'#f57c00','text'=>'#e65100','time'=>'12h30 - 16h50'],
];
$DAYS = [2=>'Thứ 2',3=>'Thứ 3',4=>'Thứ 4',5=>'Thứ 5',6=>'Thứ 6',7=>'Thứ 7',8=>'Chủ nhật'];

if (isset($bySemester[$selectedSem])) {
    foreach ($bySemester[$selectedSem]['courses'] as &$c) {
        $limitEnd = $c['end_date'] ?: ($bySemester[$selectedSem]['end_date'] ?? null);
        $dates = academicScheduleSectionDates(
            $c['start_date'] ?: ($c['sem_start'] ?? null),
            $c['day_sessions'] ?? '',
            (int)($c['total_periods'] ?? 45),
            5,
            $limitEnd
        );
        if ($dates) {
            $dateSessions = [];
            foreach ($dates as $date) {
                $dow = (int)date('N', strtotime($date));
                $dayKey = $dow === 7 ? 8 : $dow + 1;
                $dayMapForDate = !empty($c['day_sessions']) ? parseDaySessionsTeacher($c['day_sessions']) : [];
                if (isset($dayMapForDate[$dayKey])) {
                    $dateSessions[$date][] = ['day' => $dayKey, 'session' => $dayMapForDate[$dayKey], 'room' => $c['room']];
                }
            }
            foreach ($scheduleChanges[(int)$c['section_id']] ?? [] as $change) {
                unset($dateSessions[$change['original_date']]);
                $newDay = (int)date('N', strtotime($change['new_date']));
                $newDay = $newDay === 7 ? 8 : $newDay + 1;
                $dateSessions[$change['new_date']][] = [
                    'day' => $newDay,
                    'session' => academicScheduleNormalizeSession((string)$change['new_day_session']),
                    'room' => $change['room'] ?: $c['room'],
                    'changed' => true,
                ];
            }
            ksort($dateSessions);
            $c['_class_dates'] = $dates;
            $c['_date_sessions'] = $dateSessions;
            $c['_effective_start'] = $dates[0];
            $effectiveDates = array_keys($dateSessions);
            $c['_effective_end'] = $effectiveDates ? end($effectiveDates) : end($dates);
        } else {
            $c['_class_dates'] = [];
            $c['_date_sessions'] = [];
            $c['_effective_start'] = $c['start_date'] ?: ($c['sem_start'] ?? null);
            $c['_effective_end'] = $c['end_date'] ?: ($c['sem_end'] ?? null);
        }
    }
    unset($c);
}

// ===== TÍNH TUẦN THEO THỜI GIAN HỌC KỲ =====
$semStartTs = !empty($bySemester[$selectedSem]['start_date'])
    ? strtotime($bySemester[$selectedSem]['start_date'])
    : strtotime('monday this week');
$semEndTs = !empty($bySemester[$selectedSem]['end_date'])
    ? strtotime($bySemester[$selectedSem]['end_date'])
    : null;

// Đảm bảo là Thứ 2
$dow = (int)date('N', $semStartTs);
if ($dow != 1) $semStartTs = strtotime('next monday', $semStartTs);

$totalWeeks = 20;
$timetableEndTs = isset($bySemester[$selectedSem])
    ? academicTimetableResolveEndTs($bySemester[$selectedSem], $bySemester[$selectedSem]['courses'] ?? [])
    : $semEndTs;
if ($timetableEndTs) {
    $totalWeeks = max(1, (int)ceil(($timetableEndTs - $semStartTs + 86400) / (7 * 86400)));
}

$nowWeek     = max(0, (int)floor((time() - $semStartTs) / (7 * 86400)));
$currentWeek = max(0, min(max(0, $totalWeeks - 1), intval($_GET['week'] ?? $nowWeek)));

$weekStartTs = $semStartTs + ($currentWeek * 7 * 86400);
$weekEndTs   = $weekStartTs + (6 * 86400);

$weekOptions = [];
for ($w = 0; $w < $totalWeeks; $w++) {
    $ws = $semStartTs + ($w * 7 * 86400);
    $we = $ws + (6 * 86400);
    $weekOptions[$w] = 'Tuần ' . ($w + 1) . ' [từ ngày ' . date('d/m/Y', $ws) . ' đến ngày ' . date('d/m/Y', $we) . ']';
}

$dayDates = [];
for ($d = 2; $d <= 7; $d++) $dayDates[$d] = $weekStartTs + (($d-2)*86400);
$dayDates[8] = $weekStartTs + (6*86400);

// ===== XÂY DỰNG LƯỚI TKB =====
// Helper parse day_sessions "2:sang,4:chieu"
function parseDaySessionsTeacher(string $ds): array {
    $r = [];
    foreach (explode(',', $ds) as $p) {
        $a = explode(':', trim($p));
        if (count($a)==2 && $a[0] && $a[1]) $r[(int)$a[0]] = $a[1];
    }
    return $r;
}

$timetable = [];
if (isset($bySemester[$selectedSem])) {
    foreach ($bySemester[$selectedSem]['courses'] as &$c) {
        // Ưu tiên day_sessions mới, fallback schedule_data, fallback schedule_text
        $dayMap = [];
        if (!empty($c['day_sessions'])) {
            $dayMap = parseDaySessionsTeacher($c['day_sessions']);
        } elseif (!empty($c['schedule_data'])) {
            $slots = json_decode($c['schedule_data'], true) ?: [];
            foreach ($slots as $sl) $dayMap[(int)$sl['day']] = $sl['session'];
        } elseif (!empty($c['schedule_text'])) {
            $slots = parseScheduleText($c['schedule_text']);
            foreach ($slots as $sl) $dayMap[(int)$sl['day']] = $sl['session'];
        }
        $c['_day_map'] = $dayMap;

        if (empty($dayMap)) continue;

        // Kiểm tra lớp có học tuần này không
        $subStart = !empty($c['_effective_start']) ? strtotime($c['_effective_start']) : null;
        $subEnd   = !empty($c['_effective_end'])   ? strtotime($c['_effective_end'])   : null;
        if ($subStart && $weekEndTs   < $subStart) continue;
        if ($subEnd   && $weekStartTs > $subEnd)   continue;

        foreach (($c['_date_sessions'] ?? []) as $date => $entries) {
            $ts = strtotime($date);
            if ($ts < $weekStartTs || $ts > $weekEndTs) continue;
            foreach ($entries as $entry) {
                if (!empty($entry['changed'])) {
                    $dayMap[(int)$entry['day']] = (string)$entry['session'];
                }
            }
        }

        foreach ($dayMap as $day => $session) {
            $classDate = isset($dayDates[$day]) ? date('Y-m-d', $dayDates[$day]) : null;
            if (!empty($c['_date_sessions'])) {
                $dateEntries = array_filter($c['_date_sessions'][$classDate] ?? [], fn($entry) => (int)$entry['day'] === (int)$day);
                if (!$dateEntries) continue;
                $entry = reset($dateEntries);
                $session = (string)$entry['session'];
                $c['_display_room'] = $entry['room'] ?? $c['room'];
                $c['_changed_session'] = !empty($entry['changed']);
            } elseif (!empty($c['_class_dates']) && !in_array($classDate, $c['_class_dates'], true)) {
                continue;
            }
            if (!isset($timetable[$day][$session])) $timetable[$day][$session] = [];
            $alreadyIn = false;
            foreach ($timetable[$day][$session] as $existing) {
                if ($existing['section_id'] === $c['section_id']) { $alreadyIn = true; break; }
            }
            if (!$alreadyIn) $timetable[$day][$session][] = $c;
        }
    }
    unset($c);
}

// Màu sắc
$colors = ['#1a3a6b','#f0a500','#28a745','#dc3545','#6f42c1','#17a2b8','#fd7e14','#20c997','#e83e8c','#6c757d'];
$sectionColors = [];
$colorIdx = 0;
if (isset($bySemester[$selectedSem])) {
    foreach ($bySemester[$selectedSem]['courses'] as $c) {
        if (!isset($sectionColors[$c['section_code']])) {
            $sectionColors[$c['section_code']] = $colors[$colorIdx % count($colors)];
            $colorIdx++;
        }
    }
}

$qParams = [];
if ($selectedSem) $qParams['semester_id'] = $selectedSem;
$qString = $qParams ? '&' . http_build_query($qParams) : '';
?>
<!DOCTYPE html>
<html lang="vi">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <meta name="csrf-token" content="<?php echo htmlspecialchars(generateCSRFToken()); ?>">
    <title>Thời khóa biểu - Giảng viên</title>
    <link rel="stylesheet" href="https://cdn.jsdelivr.net/npm/bootstrap@5.3.0/dist/css/bootstrap.min.css">
    <link rel="stylesheet" href="https://cdn.jsdelivr.net/npm/bootstrap-icons@1.10.5/font/bootstrap-icons.css">
    <link rel="stylesheet" href="/backend/assets/css/style.css">
    <style>
        :root{--navy:#0d2d6b;--gold:#f5a623;}
        body{background:#eef3f8;}
        .pw{max-width:1300px;margin:0 auto;padding:16px;}
        .ctrl-bar{background:#fff;border:1px solid #dde3ee;border-radius:8px;padding:14px 18px;margin-bottom:12px;box-shadow:0 6px 18px rgba(13,45,107,.06);}
        .ctrl-bar .form-select{font-size:.84rem;height:36px;border-color:#ccc;}
        .sec-title{font-weight:700;font-size:.82rem;color:var(--navy);text-transform:uppercase;letter-spacing:.06em;display:flex;align-items:center;gap:7px;margin-bottom:12px;}
        .sec-title::before{content:'';width:8px;height:8px;border-radius:50%;background:var(--gold);flex-shrink:0;}
        .week-summary{display:grid;grid-template-columns:repeat(3,minmax(0,1fr));gap:12px;margin-bottom:12px;}
        .week-summary .item{background:#fff;border:1px solid #dde3ee;border-radius:8px;padding:12px 14px;box-shadow:0 4px 12px rgba(13,45,107,.05);}
        .week-summary .label{font-size:.72rem;color:#667085;text-transform:uppercase;font-weight:700;}
        .week-summary .value{font-size:1.1rem;font-weight:800;color:var(--navy);}
        .tkb-shell{background:#fff;border:1px solid #d0d7e3;border-radius:8px;overflow:auto;box-shadow:0 8px 22px rgba(13,45,107,.07);}
        .tkb{width:100%;border-collapse:separate;border-spacing:0;table-layout:fixed;font-size:.78rem;background:#fff;}
        .tkb th,.tkb td{border-right:1px solid #d8e0ec;border-bottom:1px solid #d8e0ec;padding:0;}
        .tkb thead th,.tkb tfoot th{background:var(--navy);color:#fff;text-align:center;padding:10px 4px;font-weight:600;font-size:.8rem;position:sticky;top:0;z-index:4;}
        .tkb thead th.th-today,.tkb tfoot th.th-today{background:#1565c0;}
        .tkb thead th.th-nav,.tkb tfoot th.th-nav{width:42px;cursor:pointer;}
        .tkb thead th.th-nav:hover,.tkb tfoot th.th-nav:hover{background:#1a4fa0;}
        .nav-btn{background:none;border:none;color:#fff;width:100%;height:100%;display:flex;align-items:center;justify-content:center;padding:10px 0;font-size:1.1rem;cursor:pointer;}
        .td-period{width:62px;min-width:62px;text-align:center;font-size:.73rem;font-weight:600;color:#0d2d6b;padding:4px 3px;border-right:2px solid #d0d7e3;background:#f8f9fc;white-space:nowrap;position:sticky;left:0;z-index:3;}
        .td-period.s-sang{border-left:3px solid #1976d2;background:#f0f7ff;}
        .td-period.s-chieu{border-left:3px solid #f57c00;background:#fff8f0;}
        .td-period .session-time{display:block;font-size:.62rem;font-weight:500;color:#667085;margin-top:2px;}
        .td-sub{height:38px;padding:0;vertical-align:top;position:relative;background:#fff;}
        .td-sub.td-today{background:#fffde7!important;}
        .teach-card{position:absolute;left:2px;right:2px;border-radius:7px;padding:6px 8px;font-size:.73rem;line-height:1.4;overflow:hidden;cursor:pointer;border-left:4px solid;transition:filter .15s, box-shadow .15s;z-index:2;box-shadow:0 4px 12px rgba(13,45,107,.12);}
        .teach-card:hover{filter:brightness(.94);box-shadow:0 3px 10px rgba(0,0,0,.15);}
        .teach-card .sn{font-weight:700;overflow:hidden;text-overflow:ellipsis;white-space:nowrap;font-size:.75rem;}
        .teach-card .si{font-size:.68rem;margin-top:3px;line-height:1.45;}
        .subject-actions {
            position: absolute;
            top: 6px;
            right: 6px;
            display: flex;
            gap: 4px;
            opacity: 0;
            transform: translateY(-3px);
            transition: opacity .15s ease, transform .15s ease;
            z-index: 3;
        }
        .teach-card:hover .subject-actions,
        .teach-card:focus-within .subject-actions {
            opacity: 1;
            transform: translateY(0);
        }
        .subject-actions .btn {
            width: 28px;
            height: 28px;
            padding: 0;
            display: inline-flex;
            align-items: center;
            justify-content: center;
            background: #fff;
            border-color: #c9d4e5;
            box-shadow: 0 3px 10px rgba(13,45,107,.12);
        }
        .legend-dot { width: 14px; height: 14px; border-radius: 3px; display: inline-block; }
        @media print {
            .student-sidebar, .student-topbar, .no-print { display: none !important; }
            .student-main { margin-left: 0 !important; }
            .pw{padding:0;max-width:none;}
            .tkb th,.tkb td{font-size:.7rem;}
        }
        @media (max-width:768px){.week-summary{grid-template-columns:1fr}.pw{padding:10px}.tkb{min-width:920px}}
    </style>
</head>
<body>
<div class="student-wrapper">
    <?php include __DIR__ . '/includes/sidebar.php'; ?>

    <div class="student-main">
        <div class="student-topbar">
            <div class="d-flex align-items-center gap-3">
                <button class="btn btn-sm btn-outline-secondary d-lg-none"
                        onclick="document.querySelector('.student-sidebar').classList.toggle('show')">
                    <i class="bi bi-list fs-5"></i>
                </button>
                <span class="fw-bold text-navy"><i class="bi bi-calendar3-week me-2"></i>Thời khóa biểu giảng dạy</span>
            </div>
            <div class="d-flex gap-2 no-print">
                <button onclick="window.print()" class="btn btn-sm btn-outline-secondary">
                    <i class="bi bi-printer me-1"></i>In TKB
                </button>
                <a href="/backend/login.php?logout=1" class="btn btn-sm btn-outline-danger">
                    <i class="bi bi-box-arrow-right"></i>
                </a>
            </div>
        </div>

        <div class="student-content">
        <div class="pw">

            <?php if (empty($bySemester) || !isset($bySemester[$selectedSem])): ?>
            <div class="card">
                <div class="card-body text-center text-muted py-5">
                    <i class="bi bi-calendar-x fs-2 d-block mb-2"></i>
                    Chưa được phân công lớp học phần nào.
                    <div class="mt-2 small">Liên hệ phòng đào tạo để được phân công giảng dạy.</div>
                </div>
            </div>
            <?php else: ?>

            <div class="ctrl-bar no-print">
                <div class="sec-title">Thời khóa biểu giảng dạy dạng tuần</div>
                <div class="row g-2 align-items-center">
                    <div class="col-md-3">
                        <select class="form-select" onchange="window.location.href='?semester_id='+this.value+'&week=0'">
                            <?php foreach ($bySemester as $semId => $semData): ?>
                            <option value="<?php echo $semId; ?>" <?php echo $semId==$selectedSem?'selected':''; ?>>
                                <?php echo htmlspecialchars($semData['info']); ?>
                            </option>
                            <?php endforeach; ?>
                        </select>
                    </div>
                    <div class="col-md-2">
                        <select class="form-select" disabled><option>TKB giảng dạy</option></select>
                    </div>
                    <div class="col-md-4">
                        <select class="form-select" onchange="window.location.href='?semester_id=<?php echo $selectedSem; ?>&week='+this.value">
                            <?php foreach ($weekOptions as $w => $weekLabel): ?>
                            <option value="<?php echo $w; ?>" <?php echo $w === $currentWeek ? 'selected' : ''; ?>>
                                <?php echo htmlspecialchars($weekLabel); ?>
                            </option>
                            <?php endforeach; ?>
                        </select>
                    </div>
                    <div class="col-md-3 d-flex gap-2">
                        <button class="btn btn-outline-secondary btn-sm flex-fill" onclick="prevWeek()" <?php echo $currentWeek<=0?'disabled':''; ?>>
                            <i class="bi bi-chevron-left me-1"></i>Tuần trước
                        </button>
                        <button class="btn btn-navy btn-sm" onclick="goToday()" title="Về tuần hiện tại">
                            <i class="bi bi-calendar-check"></i>
                        </button>
                        <button class="btn btn-outline-secondary btn-sm flex-fill" onclick="nextWeek()" <?php echo $currentWeek >= $totalWeeks-1 ? 'disabled' : ''; ?>>
                            Tuần sau<i class="bi bi-chevron-right ms-1"></i>
                        </button>
                    </div>
                </div>
            </div>

            <?php
            $weekSectionCodes = [];
            foreach ($timetable as $dayRows) {
                foreach ($dayRows as $sessionRows) {
                    foreach ($sessionRows as $item) $weekSectionCodes[$item['section_code']] = true;
                }
            }
            ?>
            <div class="week-summary no-print">
                <div class="item"><div class="label">Học kỳ</div><div class="value"><?php echo htmlspecialchars($bySemester[$selectedSem]['info']); ?></div></div>
                <div class="item"><div class="label">Lớp được phân công</div><div class="value"><?php echo count($bySemester[$selectedSem]['courses']); ?> lớp</div></div>
                <div class="item"><div class="label">Có lịch trong tuần</div><div class="value"><?php echo count($weekSectionCodes); ?> lớp</div></div>
            </div>

            <div class="tkb-shell mb-4">
                <table class="tkb">
                    <thead>
                    <tr>
                        <th class="th-nav" onclick="prevWeek()"><button class="nav-btn"><i class="bi bi-chevron-left"></i></button></th>
                        <?php foreach ($DAYS as $dayNum => $dayName):
                            $dayTs = $dayDates[$dayNum] ?? 0;
                            $isToday = $dayTs && date('Y-m-d', $dayTs) === date('Y-m-d');
                        ?>
                        <th class="<?php echo $isToday ? 'th-today' : ''; ?>">
                            <?php echo $dayName; ?> (<?php echo $dayTs ? date('d/m', $dayTs) : ''; ?>)
                        </th>
                        <?php endforeach; ?>
                        <th class="th-nav" onclick="nextWeek()"><button class="nav-btn"><i class="bi bi-chevron-right"></i></button></th>
                    </tr>
                    </thead>
                    <tbody>
                    <?php
                    $SESSION_PERIODS = ['sang'=>[1,5], 'chieu'=>[6,10]];
                    $SESSION_TIMES = ['sang'=>'7h00 - 11h20', 'chieu'=>'12h30 - 16h50'];
                    $sessBorderColor = ['sang'=>'#1976d2','chieu'=>'#f57c00'];
                    for ($period = 1; $period <= 10; $period++):
                        $sess = $period <= 5 ? 'sang' : 'chieu';
                        $borderTop = in_array($period, [1,6], true) ? 'border-top:2px solid '.$sessBorderColor[$sess].';' : '';
                        $rowBg = in_array($period, [1,6], true) ? 'background:#f5f8ff;' : '';
                    ?>
                    <tr style="<?php echo $rowBg; ?>">
                        <td class="td-period s-<?php echo $sess; ?>" style="<?php echo $borderTop; ?>">
                            Tiết <?php echo $period; ?>
                            <?php if (in_array($period, [1,6], true)): ?>
                            <span class="session-time"><?php echo $SESSION_TIMES[$sess]; ?></span>
                            <?php endif; ?>
                        </td>
                        <?php foreach ($DAYS as $dayNum => $dayName):
                            $dayTs = $dayDates[$dayNum] ?? 0;
                            $isToday = $dayTs && date('Y-m-d', $dayTs) === date('Y-m-d');
                            $courses = $timetable[$dayNum][$sess] ?? [];
                        ?>
                        <td class="td-sub<?php echo $isToday ? ' td-today' : ''; ?>">
                            <?php if ($courses && in_array($period, [1,6], true)):
                                $cardCount = max(1, count($courses));
                                $slotHeight = (5 * 38 - 4);
                                $cardHeight = max(48, (int)floor(($slotHeight - (($cardCount - 1) * 4)) / $cardCount));
                                foreach ($courses as $idx => $c):
                                    $color = $sectionColors[$c['section_code']] ?? '#1565c0';
                                    $r = hexdec(substr($color,1,2));
                                    $g = hexdec(substr($color,3,2));
                                    $b = hexdec(substr($color,5,2));
                                    $top = 2 + ($idx * ($cardHeight + 4));
                                    $bgStyle = "top:{$top}px;height:{$cardHeight}px;background:rgba($r,$g,$b,.1);border-left-color:$color;color:#1a1a2e;";
                            ?>
                            <div class="teach-card" style="<?php echo $bgStyle; ?>"
                                 data-bs-toggle="tooltip"
                                 title="<?php echo htmlspecialchars($c['subject_name'] . ' | ' . $c['section_code'] . ' | ' . ($c['_display_room'] ?? $c['room']) . ' | ' . $c['current_students'] . '/' . $c['max_students'] . ' SV'); ?>">
                                <div class="subject-actions no-print">
                                    <a class="btn btn-sm btn-outline-navy" href="/backend/teacher/my_courses.php?view_students=<?php echo (int)$c['section_id']; ?>" title="Xem danh sách sinh viên" data-bs-toggle="tooltip"><i class="bi bi-people-fill"></i></a>
                                    <a class="btn btn-sm btn-outline-success" href="/backend/teacher/export_section_students.php?section_id=<?php echo (int)$c['section_id']; ?>" title="Xuất Excel danh sách sinh viên" data-bs-toggle="tooltip"><i class="bi bi-file-earmark-excel-fill"></i></a>
                                    <?php
                                    $gradeWindow = getGradeInputWindowForSection($conn, (int)$c['section_id'], (int)$teacher['id']);
                                    if ($gradeWindow && $gradeWindow['is_grade_window_open']):
                                    ?>
                                    <a class="btn btn-sm btn-outline-warning" href="/backend/teacher/grades.php?section_id=<?php echo (int)$c['section_id']; ?>" title="Nhập điểm" data-bs-toggle="tooltip"><i class="bi bi-pencil-square"></i></a>
                                    <?php endif; ?>
                                </div>
                                <div class="sn" style="color:<?php echo $color; ?>"><?php echo htmlspecialchars($c['subject_name']); ?></div>
                                <div class="si">
                                    <?php echo htmlspecialchars($c['section_code']); ?><br>
                                    Phòng: <?php echo htmlspecialchars(($c['_display_room'] ?? $c['room']) ?: '--'); ?><?php echo !empty($c['_changed_session']) ? ' (đổi lịch)' : ''; ?><br>
                                    Sĩ số: <?php echo (int)$c['current_students']; ?>/<?php echo (int)$c['max_students']; ?> SV
                                </div>
                            </div>
                            <?php endforeach; endif; ?>
                        </td>
                        <?php endforeach; ?>
                    </tr>
                    <?php endfor; ?>
                    </tbody>
                    <tfoot>
                    <tr>
                        <th class="th-nav" onclick="prevWeek()"><button class="nav-btn"><i class="bi bi-chevron-left"></i></button></th>
                        <?php foreach ($DAYS as $dayNum => $dayName):
                            $dayTs = $dayDates[$dayNum] ?? 0;
                            $isToday = $dayTs && date('Y-m-d', $dayTs) === date('Y-m-d');
                        ?>
                        <th class="<?php echo $isToday ? 'th-today' : ''; ?>"><?php echo $dayName; ?> (<?php echo $dayTs ? date('d/m', $dayTs) : ''; ?>)</th>
                        <?php endforeach; ?>
                        <th class="th-nav" onclick="nextWeek()"><button class="nav-btn"><i class="bi bi-chevron-right"></i></button></th>
                    </tr>
                    </tfoot>
                </table>
            </div>

            <!-- Bảng chi tiết từng lớp -->
            <div class="card">
                <div class="card-header">
                    <i class="bi bi-list-ul me-2"></i>Chi tiết lịch giảng dạy
                </div>
                <div class="card-body p-0">
                    <div class="table-responsive">
                        <table class="table table-hover mb-0 align-middle">
                            <thead class="table-light">
                                <tr>
                                    <th>#</th>
                                    <th>Môn học</th>
                                    <th>Mã lớp HP</th>
                                    <th>Phòng</th>
                                    <th>Sĩ số</th>
                                    <th>Lịch học</th>
                                    <th>Trạng thái</th>
                                    <th class="no-print">Thao tác</th>
                                </tr>
                            </thead>
                            <tbody>
                                <?php $idx = 1; foreach ($bySemester[$selectedSem]['courses'] as $c):
                                    $color   = $sectionColors[$c['section_code']] ?? '#1a3a6b';
                                    $dayMap  = $c['_day_map'] ?? [];
                                    $SESSION_LABEL = ['sang'=>'Sáng','chieu'=>'Chiều'];
                                    $SESSION_COLOR = ['sang'=>'#f57c00','chieu'=>'#1976d2'];
                                    $SESSION_TIME  = ['sang'=>'7h00-11h20','chieu'=>'12h30-16h50'];
                                    $displayDayMap = array_filter($dayMap, fn($s) => isset($SESSION_LABEL[$s]));
                                    $subStart = !empty($c['start_date']) ? date('d/m/Y', strtotime($c['start_date'])) : '--';
                                    $subEnd   = !empty($c['end_date'])   ? date('d/m/Y', strtotime($c['end_date']))   : '--';
                                ?>
                                <tr>
                                    <td class="text-muted small"><?php echo $idx++; ?></td>
                                    <td>
                                        <div class="d-flex align-items-center gap-2">
                                            <span class="legend-dot" style="background:<?php echo $color; ?>"></span>
                                            <div>
                                                <div class="fw-semibold"><?php echo htmlspecialchars($c['subject_name']); ?></div>
                                                <span class="badge bg-navy"><?php echo $c['credits']; ?> TC</span>
                                            </div>
                                        </div>
                                    </td>
                                    <td class="small text-muted fw-bold"><?php echo htmlspecialchars($c['section_code']); ?></td>
                                    <td class="small"><?php echo htmlspecialchars($c['room'] ?: '--'); ?></td>
                                    <td>
                                        <span class="badge bg-<?php echo $c['current_students'] >= $c['max_students'] ? 'danger' : 'success'; ?>">
                                            <?php echo $c['current_students']; ?>/<?php echo $c['max_students']; ?>
                                        </span>
                                    </td>
                                    <td>
                                        <?php if (!empty($displayDayMap)): ?>
                                        <div class="d-flex flex-wrap gap-1 mb-1">
                                            <?php foreach ($displayDayMap as $d => $s): ?>
                                            <span class="badge" style="background:<?php echo $SESSION_COLOR[$s]??'#666'; ?>; font-size:0.75rem;"
                                                  title="<?php echo $SESSION_TIME[$s]??''; ?>">
                                                <?php echo $DAYS[$d] ?? 'N'.$d; ?>
                                                <?php echo $SESSION_LABEL[$s] ?? $s; ?>
                                            </span>
                                            <?php endforeach; ?>
                                        </div>
                                        <div class="text-muted" style="font-size:0.7rem">
                                            <?php echo count($displayDayMap); ?> buổi/tuần × 5 tiết
                                        </div>
                                        <?php
                                        $sdStart = !empty($c['start_date']) ? date('d/m/Y', strtotime($c['start_date'])) : null;
                                        $sdEnd   = !empty($c['end_date'])   ? date('d/m/Y', strtotime($c['end_date']))   : null;
                                        if ($sdStart || $sdEnd): ?>
                                        <div class="text-muted" style="font-size:0.7rem; margin-top:2px;">
                                            <i class="bi bi-calendar-range"></i>
                                            <?php echo $sdStart ?? '--'; ?> → <?php echo $sdEnd ?? '--'; ?>
                                        </div>
                                        <?php endif; ?>
                                        <?php else: ?>
                                        <span class="text-muted small fst-italic">Chưa có lịch</span>
                                        <?php endif; ?>
                                    </td>
                                    <td>
                                        <span class="badge bg-<?php echo $c['status']=='open'?'success':($c['status']=='full'?'warning':'secondary'); ?>">
                                            <?php echo $c['status']=='open'?'Mở':($c['status']=='full'?'Đầy':'Đóng'); ?>
                                        </span>
                                    </td>
                                    <td class="no-print">
                                        <div class="d-flex gap-1">
                                            <a href="/backend/teacher/my_courses.php?view_students=<?php echo $c['section_id']; ?>"
                                               class="btn btn-sm btn-outline-navy" title="Xem danh sách sinh viên">
                                                <i class="bi bi-people-fill"></i>
                                            </a>
                                            <?php
                                            $gradeWindow = getGradeInputWindowForSection($conn, (int)$c['section_id'], (int)$teacher['id']);
                                            if ($gradeWindow && $gradeWindow['is_grade_window_open']):
                                            ?>
                                                <a href="/backend/teacher/grades.php?section_id=<?php echo $c['section_id']; ?>"
                                                   class="btn btn-sm btn-gold" title="Nhập điểm">
                                                    <i class="bi bi-pencil-square"></i>
                                                </a>
                                            <?php endif; ?>
                                        </div>
                                    </td>
                                </tr>
                                <?php endforeach; ?>
                            </tbody>
                        </table>
                    </div>
                </div>
            </div>

            <?php endif; ?>
        </div><!-- /.pw -->
        </div>
        <div class="student-footer">&copy; <?php echo date('Y'); ?> TDMU - Trường Đại học Thủ Dầu Một</div>
    </div>
</div>

<script src="https://cdn.jsdelivr.net/npm/bootstrap@5.3.0/dist/js/bootstrap.bundle.min.js"></script>
<script src="/backend/assets/js/main.js"></script>
<script>
const SEM_ID = <?php echo $selectedSem; ?>;
const CUR_WEEK = <?php echo $currentWeek; ?>;
const SEM_S_TS = <?php echo $semStartTs; ?>;
const TOTAL_WEEKS = <?php echo $totalWeeks; ?>;
function prevWeek(){ if(CUR_WEEK > 0) location.href='?semester_id='+SEM_ID+'&week='+(CUR_WEEK-1); }
function nextWeek(){ if(CUR_WEEK < TOTAL_WEEKS - 1) location.href='?semester_id='+SEM_ID+'&week='+(CUR_WEEK+1); }
function goToday(){
    const nowWeek = Math.min(TOTAL_WEEKS - 1, Math.max(0, Math.floor((Date.now()/1000 - SEM_S_TS) / (7*86400))));
    location.href='?semester_id='+SEM_ID+'&week='+nowWeek;
}
document.addEventListener('keydown', e => {
    if (e.key === 'ArrowLeft') prevWeek();
    if (e.key === 'ArrowRight') nextWeek();
});
document.querySelectorAll('[data-bs-toggle="tooltip"]').forEach(el => new bootstrap.Tooltip(el));
</script>
<?php include_once __DIR__ . "/../includes/analytics_widget.php"; ?>
</body>
</html>
