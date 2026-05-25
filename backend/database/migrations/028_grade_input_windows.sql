CREATE TABLE IF NOT EXISTS `grade_input_windows` (
  `id` INT AUTO_INCREMENT PRIMARY KEY,
  `course_section_id` INT NOT NULL,
  `mode` ENUM('auto','open','closed') NOT NULL DEFAULT 'auto',
  `open_from` DATETIME NULL,
  `open_until` DATETIME NULL,
  `note` VARCHAR(255) NULL,
  `updated_by` INT NULL,
  `updated_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  `data_mode` ENUM('system','test') NOT NULL DEFAULT 'system',
  `demo_batch_id` VARCHAR(64) NULL,
  UNIQUE KEY `uniq_grade_input_window_section` (`course_section_id`),
  KEY `idx_grade_input_window_mode` (`mode`),
  KEY `idx_grade_input_window_dates` (`open_from`, `open_until`),
  CONSTRAINT `fk_grade_input_windows_section`
    FOREIGN KEY (`course_section_id`) REFERENCES `course_sections`(`id`)
    ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
