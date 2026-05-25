<?php
require_once '../config/database.php';
require_once '../includes/auth.php';
require_once '../includes/AcademicPolicy.php';
require_once '../includes/grade_windows.php';
require_once 'includes/academic_helpers.php';
requireAnyRole(['academic_manager','academic_staff']);

$pageTitle = 'Đợt nhập điểm & Khóa điểm';
$userId    = (int)$_SESSION['user_id'];

if ($_SERVER['REQUEST_METHOD'] === 'POST') {
    if (!verifyCSRFToken($_POST['_csrf_token'] ?? '')) {
        $_SESSION['_flash'] = ['type'=>'danger','message'=>'Yeu cau khong hop le.'];
        header('Location: grade_locks.php'); exit();
    }
    if (!isAcademicManager()) {
        $_SESSION['_flash'] = ['type'=>'danger','message'=>'Chỉ Trưởng phòng mới có quyền khóa điểm.'];
        header('Location: grade_locks.php'); exit();
    }
    $action    = trim($_POST['action'] ?? '');
    $sectionId = (int)($_POST['section_id'] ?? 0);

    if ($action === 'save_grade_window' && $sectionId > 0) {
        $mode = trim($_POST['mode'] ?? 'auto');
        $openFrom = trim($_POST['open_from'] ?? '');
        $openUntil = trim($_POST['open_until'] ?? '');
        $note = trim($_POST['note'] ?? '');
        if ($mode === 'open' && $openFrom && strtotime(str_replace('T', ' ', $openFrom)) > time()) {
            $openFrom = date('Y-m-d\TH:i');
        }
        if ($mode === 'open' && (!$openFrom || !$openUntil)) {
            $_SESSION['_flash'] = ['type'=>'danger','message'=>'Vui lòng nhập đầy đủ thời gian mở và hạn nhập điểm.'];
        } elseif ($mode === 'open' && strtotime(str_replace('T', ' ', $openUntil)) <= strtotime(str_replace('T', ' ', $openFrom))) {
            $_SESSION['_flash'] = ['type'=>'danger','message'=>'Hạn nhập điểm phải sau thời gian mở.'];
        } elseif (saveGradeInputWindowOverride($conn, $sectionId, $mode, $openFrom ?: null, $openUntil ?: null, $note, $userId)) {
            $info = $conn->query("SELECT cs.section_code, s.subject_name, t.user_id AS tuid
                                  FROM course_sections cs JOIN subjects s ON cs.subject_id=s.id
                                  LEFT JOIN teachers t ON cs.teacher_id=t.id
                                  WHERE cs.id=$sectionId LIMIT 1")->fetch_assoc();
            if ($info && $info['tuid']) {
                $title = $mode === 'closed' ? "Đã khóa nhập điểm lớp {$info['section_code']}" : "Mở nhập điểm lớp {$info['section_code']}";
                $content = $mode === 'closed'
                    ? "Phòng Đào tạo đã khóa nhập điểm lớp {$info['section_code']} ({$info['subject_name']})."
                    : "Phòng Đào tạo đã mở nhập điểm lớp {$info['section_code']} ({$info['subject_name']}). Vui lòng hoàn tất trong thời gian quy định.";
                $stmtN = $conn->prepare("INSERT INTO system_notifications (user_id, title, content) VALUES (?,?,?)");
                if ($stmtN) {
                    $stmtN->bind_param('iss', $info['tuid'], $title, $content);
                    $stmtN->execute();
                    $stmtN->close();
                }
            }
            $_SESSION['_flash'] = ['type'=>'success','message'=>'Đã cập nhật thời gian nhập điểm.'];
        } else {
            $_SESSION['_flash'] = ['type'=>'danger','message'=>'Không thể cập nhật thời gian nhập điểm.'];
        }
        header('Location: grade_locks.php?semester_id=' . (int)($_POST['semester_id'] ?? 0)); exit();
    }

    if ($action === 'lock' && $sectionId > 0) {
        $note = trim($_POST['note'] ?? '');
        $chk = $conn->query("SHOW TABLES LIKE 'grade_locks'");
        if ($chk && $chk->num_rows > 0) {
            $demoContext = academicPolicySectionDemoContext($conn, $sectionId);
            $stmt = $conn->prepare("INSERT IGNORE INTO grade_locks (course_section_id, locked_by, note, data_mode, demo_batch_id) VALUES (?,?,?,?,?)");
            $stmt->bind_param('iisss', $sectionId, $userId, $note, $demoContext['data_mode'], $demoContext['demo_batch_id']);
            if ($stmt->execute()) {
                // Thong bao cho GV
                $info = $conn->query("SELECT cs.section_code, s.subject_name, t.user_id AS tuid
                                      FROM course_sections cs JOIN subjects s ON cs.subject_id=s.id
                                      LEFT JOIN teachers t ON cs.teacher_id=t.id
                                      WHERE cs.id=$sectionId LIMIT 1")->fetch_assoc();
                if ($info && $info['tuid']) {
                    $title = "Điểm lớp {$info['section_code']} đã bị khóa";
                    $content = "Phòng Đào tạo đã khóa điểm lớp {$info['section_code']} ({$info['subject_name']}). Không thể chỉnh sửa thêm.";
                    $stmtN = $conn->prepare("INSERT INTO system_notifications (user_id, title, content) VALUES (?,?,?)");
                    $stmtN->bind_param('iss', $info['tuid'], $title, $content);
                    $stmtN->execute(); $stmtN->close();
                }
                $_SESSION['_flash'] = ['type'=>'success','message'=>'Đã khóa điểm lớp HP.'];
            }
            $stmt->close();
        }
        header('Location: grade_locks.php'); exit();
    }

    if ($action === 'unlock' && $sectionId > 0) {
        $chk = $conn->query("SHOW TABLES LIKE 'grade_locks'");
        if ($chk && $chk->num_rows > 0) {
            $stmt = $conn->prepare("DELETE FROM grade_locks WHERE course_section_id=?");
            $stmt->bind_param('i', $sectionId);
            $stmt->execute(); $stmt->close();
        }
        $_SESSION['_flash'] = ['type'=>'warning','message'=>'Đã mở khóa điểm.'];
        header('Location: grade_locks.php'); exit();
    }
}

$flash = getFlash();
$filterSem = (int)($_GET['semester_id'] ?? 0);
if ($filterSem === 0) {
    $activeSem = getActiveSemesterAcademic($conn);
    if ($activeSem) $filterSem = (int)$activeSem['id'];
}

$tableExists = $conn->query("SHOW TABLES LIKE 'grade_locks'")->num_rows > 0;
ensureGradeInputWindowSchema($conn);

$sections = [];
if ($filterSem > 0) {
    $stmtSec = $conn->prepare(
        "SELECT cs.id, cs.section_code, cs.status,
                s.subject_name, f.faculty_name,
                ut.full_name AS teacher_name,
                COUNT(ss.id) AS total_students,
                SUM(CASE WHEN g.final_score IS NOT NULL THEN 1 ELSE 0 END) AS graded_count,
                gl.id AS lock_id, gl.locked_at, ul.full_name AS locked_by_name,
                cs.end_date AS section_end_date
         FROM course_sections cs
         JOIN subjects s ON cs.subject_id = s.id
         LEFT JOIN majors m ON s.major_id = m.id
         LEFT JOIN faculties f ON m.faculty_id = f.id
         LEFT JOIN teachers t ON cs.teacher_id = t.id
         LEFT JOIN users ut ON t.user_id = ut.id
         LEFT JOIN student_subjects ss ON ss.course_section_id = cs.id AND ss.status IN ('registered','auto_enrolled')
         LEFT JOIN grades g ON g.student_subject_id = ss.id
         LEFT JOIN grade_locks gl ON gl.course_section_id = cs.id
         LEFT JOIN users ul ON gl.locked_by = ul.id
         WHERE cs.semester_id = ? AND cs.status IN ('open','closed')
         GROUP BY cs.id, cs.section_code, cs.status, s.subject_name, f.faculty_name,
                  ut.full_name, gl.id, gl.locked_at, ul.full_name, cs.end_date
         ORDER BY f.faculty_name, s.subject_name"
    );
    $stmtSec->bind_param('i', $filterSem);
    $stmtSec->execute();
    $sections = $stmtSec->get_result()->fetch_all(MYSQLI_ASSOC);
    $stmtSec->close();
    $sections = array_map(fn($row) => hydrateGradeInputWindowState($conn, $row), $sections);
}

$semesters = $conn->query("SELECT id, semester_name, school_year FROM semesters ORDER BY id DESC")->fetch_all(MYSQLI_ASSOC);
$openWindowCount = count(array_filter($sections, fn($sec) => !empty($sec['is_grade_window_open'])));
$manualWindowCount = count(array_filter($sections, fn($sec) => ($sec['grade_window_mode'] ?? 'auto') !== 'auto'));
$lockedGradeCount = count(array_filter($sections, fn($sec) => !empty($sec['lock_id'])));

include 'includes/header.php';
include 'includes/sidebar.php';
?>
<div class="admin-main">
<div class="admin-topbar">
    <div class="d-flex align-items-center gap-3">
        <button class="btn btn-sm btn-outline-secondary d-lg-none" id="sidebarToggle"><i class="bi bi-list fs-5"></i></button>
        <span class="admin-topbar-title"><i class="bi bi-clock-history me-2 text-navy"></i>Đợt nhập điểm & Khóa điểm</span>
    </div>
    <span class="text-muted small"><?php echo htmlspecialchars($_SESSION['full_name']??''); ?></span>
</div>
<div class="admin-content">

<?php if ($flash): ?>
<div class="alert alert-<?php echo $flash['type']; ?> alert-dismissible fade show auto-dismiss mb-3">
    <?php echo htmlspecialchars($flash['message']); ?>
    <button type="button" class="btn-close" data-bs-dismiss="alert"></button>
</div>
<?php endif; ?>

<?php if (!$tableExists): ?>
<div class="alert alert-warning"><i class="bi bi-exclamation-triangle me-2"></i>Chưa chạy migration. Vui lòng chạy <code>academic_module_migration.sql</code>.</div>
<?php else: ?>

<div class="alert alert-info small mb-3">
    <i class="bi bi-info-circle me-2"></i>
    Màn hình này dùng để <strong>mở/khóa đợt nhập điểm</strong> và <strong>khóa điểm cuối cùng</strong>.
    Hệ thống tự mở nhập điểm sau 7 ngày kể từ ngày kết thúc môn và cho nhập trong 7 ngày; Phòng Đào tạo có thể mở/khóa thủ công để test nghiệp vụ.
</div>

<div class="row g-3 mb-3">
    <div class="col-md-3 col-6">
        <div class="card h-100">
            <div class="card-body py-3">
                <div class="text-muted small">Lớp học phần</div>
                <div class="h4 mb-0"><?php echo count($sections); ?></div>
            </div>
        </div>
    </div>
    <div class="col-md-3 col-6">
        <div class="card h-100">
            <div class="card-body py-3">
                <div class="text-muted small">Đang mở nhập điểm</div>
                <div class="h4 mb-0 text-success"><?php echo $openWindowCount; ?></div>
            </div>
        </div>
    </div>
    <div class="col-md-3 col-6">
        <div class="card h-100">
            <div class="card-body py-3">
                <div class="text-muted small">Cấu hình thủ công</div>
                <div class="h4 mb-0 text-warning"><?php echo $manualWindowCount; ?></div>
            </div>
        </div>
    </div>
    <div class="col-md-3 col-6">
        <div class="card h-100">
            <div class="card-body py-3">
                <div class="text-muted small">Đã khóa điểm</div>
                <div class="h4 mb-0 text-secondary"><?php echo $lockedGradeCount; ?></div>
            </div>
        </div>
    </div>
</div>

<div class="card mb-3">
    <div class="card-body py-2">
        <form method="get" class="d-flex gap-2 align-items-end">
            <div>
                <label class="form-label small">Học kỳ</label>
                <select name="semester_id" class="form-select form-select-sm" onchange="this.form.submit()">
                    <?php foreach ($semesters as $sm): ?>
                    <option value="<?php echo $sm['id']; ?>" <?php echo $filterSem==$sm['id']?'selected':''; ?>>
                        <?php echo htmlspecialchars($sm['semester_name'].' '.$sm['school_year']); ?>
                    </option>
                    <?php endforeach; ?>
                </select>
            </div>
        </form>
    </div>
</div>

<div class="card">
    <div class="card-header d-flex justify-content-between align-items-center">
        <span><i class="bi bi-clock-history me-2"></i>Danh sách đợt nhập điểm theo lớp HP
            <span class="badge bg-light text-dark ms-1"><?php echo count($sections); ?></span>
        </span>
        <?php if (isAcademicManager() && !empty($sections)): ?>
        <form method="post" action="grade_locks.php" onsubmit="return confirm('Khóa điểm TẤT CẢ lớp HP trong học kỳ này?')">
            <?php echo csrfField(); ?>
            <input type="hidden" name="action" value="lock_all">
            <input type="hidden" name="semester_id" value="<?php echo $filterSem; ?>">
        </form>
        <?php endif; ?>
    </div>
    <?php if (empty($sections)): ?>
    <div class="card-body text-center text-muted py-4"><i class="bi bi-inbox fs-2 d-block mb-2"></i>Không có dữ liệu.</div>
    <?php else: ?>
    <div class="table-responsive">
        <table class="table table-sm table-hover mb-0">
            <thead class="table-light">
                <tr>
                    <th>Lớp HP</th><th>Khoa</th><th>Giảng viên</th>
                    <th class="text-center">Tiến độ điểm</th>
                    <th>Nhập điểm</th>
                    <th>Trạng thái khóa</th>
                    <th class="text-center">Thao tác</th>
                </tr>
            </thead>
            <tbody>
            <?php foreach ($sections as $sec):
                $pct = $sec['total_students'] > 0 ? round($sec['graded_count']/$sec['total_students']*100) : 0;
                $pctColor = $pct >= 100 ? 'success' : ($pct >= 50 ? 'warning' : 'danger');
                $isLocked = !empty($sec['lock_id']);
            ?>
            <tr>
                <td>
                    <div class="fw-semibold small"><?php echo htmlspecialchars($sec['section_code']); ?></div>
                    <small class="text-muted"><?php echo htmlspecialchars(mb_substr($sec['subject_name'],0,35)); ?></small>
                </td>
                <td class="small"><?php echo htmlspecialchars($sec['faculty_name']??'—'); ?></td>
                <td class="small"><?php echo htmlspecialchars($sec['teacher_name']??'Chưa có'); ?></td>
                <td class="text-center">
                    <span class="badge bg-<?php echo $pctColor; ?>"><?php echo $sec['graded_count']; ?>/<?php echo $sec['total_students']; ?></span>
                    <div class="progress mt-1" style="height:3px;width:80px;margin:0 auto">
                        <div class="progress-bar bg-<?php echo $pctColor; ?>" style="width:<?php echo $pct; ?>%"></div>
                    </div>
                </td>
                <td class="small">
                    <?php if (!empty($sec['is_grade_window_open'])): ?>
                    <span class="badge bg-success"><i class="bi bi-unlock-fill me-1"></i>Đang mở</span>
                    <?php else: ?>
                    <span class="badge bg-secondary"><i class="bi bi-lock-fill me-1"></i>Đang khóa</span>
                    <?php endif; ?>
                    <div class="text-muted mt-1">
                        Mở: <?php echo !empty($sec['effective_open_from']) ? date('d/m/Y H:i', strtotime($sec['effective_open_from'])) : '--'; ?><br>
                        Hạn: <?php echo !empty($sec['effective_open_until']) ? date('d/m/Y H:i', strtotime($sec['effective_open_until'])) : '--'; ?>
                    </div>
                    <?php if (($sec['grade_window_mode'] ?? 'auto') !== 'auto'): ?>
                    <span class="badge bg-warning text-dark mt-1">Thủ công</span>
                    <?php endif; ?>
                </td>
                <td>
                    <?php if ($isLocked): ?>
                    <span class="badge bg-secondary"><i class="bi bi-lock-fill me-1"></i>Đã khóa</span>
                    <br><small class="text-muted">Bởi <?php echo htmlspecialchars($sec['locked_by_name']??''); ?>
                    · <?php echo $sec['locked_at'] ? date('d/m/Y', strtotime($sec['locked_at'])) : ''; ?></small>
                    <?php else: ?>
                    <span class="badge bg-success"><i class="bi bi-unlock-fill me-1"></i>Đang mở</span>
                    <?php endif; ?>
                </td>
                <td class="text-center">
                    <?php if (isAcademicManager()): ?>
                    <?php if (!$isLocked): ?>
                    <button class="btn btn-sm btn-outline-primary mb-1"
                            data-bs-toggle="modal" data-bs-target="#windowModal"
                            data-section-id="<?php echo $sec['id']; ?>"
                            data-section-code="<?php echo htmlspecialchars($sec['section_code']); ?>"
                            data-mode="<?php echo htmlspecialchars($sec['grade_window_mode'] ?? 'auto'); ?>"
                            data-open-from="<?php echo !empty($sec['effective_open_from']) ? date('Y-m-d\TH:i', strtotime($sec['effective_open_from'])) : ''; ?>"
                            data-open-until="<?php echo !empty($sec['effective_open_until']) ? date('Y-m-d\TH:i', strtotime($sec['effective_open_until'])) : ''; ?>"
                            data-auto-from="<?php echo !empty($sec['auto_open_from']) ? date('d/m/Y H:i', strtotime($sec['auto_open_from'])) : '--'; ?>"
                            data-auto-until="<?php echo !empty($sec['auto_open_until']) ? date('d/m/Y H:i', strtotime($sec['auto_open_until'])) : '--'; ?>"
                            data-note="<?php echo htmlspecialchars($sec['grade_window_note'] ?? ''); ?>">
                        <i class="bi bi-clock-history"></i> Cấu hình đợt nhập
                    </button>
                    <br>
                    <button class="btn btn-sm btn-outline-secondary"
                            data-bs-toggle="modal" data-bs-target="#lockModal"
                            data-section-id="<?php echo $sec['id']; ?>"
                            data-section-code="<?php echo htmlspecialchars($sec['section_code']); ?>"
                            data-pct="<?php echo $pct; ?>"
                            title="Khóa điểm">
                        <i class="bi bi-lock"></i> Khóa
                    </button>
                    <?php else: ?>
                    <form method="post" class="d-inline" onsubmit="return confirm('Mở khóa điểm lớp này?')">
                        <?php echo csrfField(); ?>
                        <input type="hidden" name="action" value="unlock">
                        <input type="hidden" name="section_id" value="<?php echo $sec['id']; ?>">
                        <button class="btn btn-sm btn-outline-warning"><i class="bi bi-unlock"></i> Mở khóa</button>
                    </form>
                    <?php endif; ?>
                    <?php endif; ?>
                </td>
            </tr>
            <?php endforeach; ?>
            </tbody>
        </table>
    </div>
    <?php endif; ?>
</div>
<?php endif; ?>

</div>
<div class="admin-footer">&copy; <?php echo date('Y'); ?> TDMU</div>
</div>

<div class="modal fade" id="windowModal" tabindex="-1">
    <div class="modal-dialog"><div class="modal-content">
        <div class="modal-header">
            <h5 class="modal-title"><i class="bi bi-clock-history me-2"></i>Mở/Khóa nhập điểm</h5>
            <button type="button" class="btn-close" data-bs-dismiss="modal"></button>
        </div>
        <form method="post" action="grade_locks.php">
            <?php echo csrfField(); ?>
            <input type="hidden" name="action" value="save_grade_window">
            <input type="hidden" name="section_id" id="winSectionId">
            <input type="hidden" name="semester_id" value="<?php echo $filterSem; ?>">
            <div class="modal-body">
                <p>Lớp học phần: <strong id="winSectionCode"></strong></p>
                <div class="alert alert-info small">
                    Tự động: mở từ <strong id="winAutoFrom"></strong> đến <strong id="winAutoUntil"></strong>
                    (sau 7 ngày kể từ ngày kết thúc môn, thời hạn 7 ngày).
                </div>
                <div class="mb-3">
                    <label class="form-label fw-semibold">Chế độ</label>
                    <select name="mode" id="winMode" class="form-select">
                        <option value="auto">Tự động theo ngày kết thúc môn</option>
                        <option value="open">Mở thủ công</option>
                        <option value="closed">Khóa thủ công</option>
                    </select>
                </div>
                <div class="row g-2">
                    <div class="col-md-6">
                        <label class="form-label small">Mở từ</label>
                        <input type="datetime-local" name="open_from" id="winOpenFrom" class="form-control">
                    </div>
                    <div class="col-md-6">
                        <label class="form-label small">Hạn nhập</label>
                        <input type="datetime-local" name="open_until" id="winOpenUntil" class="form-control">
                    </div>
                </div>
                <div class="mt-3">
                    <label class="form-label small">Ghi chú</label>
                    <input type="text" name="note" id="winNote" class="form-control" placeholder="VD: Mở thủ công để test nghiệp vụ">
                </div>
            </div>
            <div class="modal-footer">
                <button type="button" class="btn btn-secondary" data-bs-dismiss="modal">Hủy</button>
                <button type="submit" class="btn btn-primary"><i class="bi bi-save me-1"></i>Lưu</button>
            </div>
        </form>
    </div></div>
</div>

<div class="modal fade" id="lockModal" tabindex="-1">
    <div class="modal-dialog"><div class="modal-content">
        <div class="modal-header">
            <h5 class="modal-title"><i class="bi bi-lock me-2"></i>Khóa điểm</h5>
            <button type="button" class="btn-close" data-bs-dismiss="modal"></button>
        </div>
        <form method="post" action="grade_locks.php">
            <?php echo csrfField(); ?>
            <input type="hidden" name="action" value="lock">
            <input type="hidden" name="section_id" id="lockSectionId">
            <div class="modal-body">
                <p>Khóa điểm lớp: <strong id="lockSectionCode"></strong></p>
                <div id="lockWarning" class="alert alert-warning d-none">
                    <i class="bi bi-exclamation-triangle me-2"></i>
                    Lớp HP này chưa nhập đủ điểm (<span id="lockPct"></span>%). Bạn có chắc muốn khóa?
                </div>
                <label class="form-label small">Ghi chú</label>
                <input type="text" name="note" class="form-control form-control-sm" placeholder="VD: Kết thúc học kỳ HK1 2025-2026">
            </div>
            <div class="modal-footer">
                <button type="button" class="btn btn-secondary" data-bs-dismiss="modal">Hủy</button>
                <button type="submit" class="btn btn-dark"><i class="bi bi-lock me-1"></i>Xác nhận khóa điểm</button>
            </div>
        </form>
    </div></div>
</div>
<script>
function toDateTimeLocal(date) {
    const pad = n => String(n).padStart(2, '0');
    return `${date.getFullYear()}-${pad(date.getMonth() + 1)}-${pad(date.getDate())}T${pad(date.getHours())}:${pad(date.getMinutes())}`;
}

document.getElementById('windowModal')?.addEventListener('show.bs.modal', function(e) {
    const b = e.relatedTarget;
    document.getElementById('winSectionId').value = b.dataset.sectionId;
    document.getElementById('winSectionCode').textContent = b.dataset.sectionCode;
    document.getElementById('winMode').value = b.dataset.mode || 'auto';
    document.getElementById('winOpenFrom').value = b.dataset.openFrom || '';
    document.getElementById('winOpenUntil').value = b.dataset.openUntil || '';
    document.getElementById('winAutoFrom').textContent = b.dataset.autoFrom || '--';
    document.getElementById('winAutoUntil').textContent = b.dataset.autoUntil || '--';
    document.getElementById('winNote').value = b.dataset.note || '';
});
document.getElementById('winMode')?.addEventListener('change', function() {
    if (this.value !== 'open') return;
    const openFrom = document.getElementById('winOpenFrom');
    const openUntil = document.getElementById('winOpenUntil');
    const now = new Date();
    if (!openFrom.value || new Date(openFrom.value) > now) {
        openFrom.value = toDateTimeLocal(now);
    }
    if (!openUntil.value || new Date(openUntil.value) <= now) {
        const until = new Date(now.getTime() + 7 * 24 * 60 * 60 * 1000);
        openUntil.value = toDateTimeLocal(until);
    }
});
document.getElementById('lockModal').addEventListener('show.bs.modal', function(e) {
    const b = e.relatedTarget;
    document.getElementById('lockSectionId').value = b.dataset.sectionId;
    document.getElementById('lockSectionCode').textContent = b.dataset.sectionCode;
    const pct = parseInt(b.dataset.pct);
    const warn = document.getElementById('lockWarning');
    if (pct < 100) {
        warn.classList.remove('d-none');
        document.getElementById('lockPct').textContent = pct;
    } else { warn.classList.add('d-none'); }
});
</script>
<?php include 'includes/footer.php'; ?>

