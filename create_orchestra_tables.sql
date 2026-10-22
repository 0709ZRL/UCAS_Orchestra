-- Orchestra management platform table definitions
-- Execute this file in MySQL after logging in with valid credentials.

CREATE DATABASE IF NOT EXISTS orchestra
  CHARACTER SET utf8mb4
  COLLATE utf8mb4_unicode_ci;
USE orchestra;

-- 个人信息
CREATE TABLE IF NOT EXISTS persons (
  personalId VARCHAR(64) NOT NULL,
  account VARCHAR(64) NOT NULL DEFAULT '' COMMENT '登录账号',
  password VARCHAR(255) NOT NULL DEFAULT '' COMMENT '登录密码(已加密)',
  name VARCHAR(100) NOT NULL,
  gender TINYINT(1) NOT NULL DEFAULT 0 COMMENT '0=女 1=男',
  institute VARCHAR(128),
  grade VARCHAR(32),
  campus TINYINT NOT NULL DEFAULT 0 COMMENT '0=中关村 1=玉泉路 3=雁栖湖 4=京内其他 5=京外其他',
  section TINYINT NOT NULL DEFAULT 0 COMMENT '0=民族管乐 1=弹拨一组 2=弹拨二组 3=胡琴 4=提琴 5=西洋木管 6=西洋铜管 7=低音 8=钢琴 9=打击 10=无声部',
  job TINYINT NOT NULL DEFAULT 0 COMMENT '0=普通成员 1=声部长 2=琴房负责人 3=发展成员',
  isManager TINYINT(1) NOT NULL DEFAULT 0 COMMENT '0=否 1=是',
  managerJob TINYINT NOT NULL DEFAULT 0 COMMENT '0=普通干事 1=团长 2=业务副团长 3=人事副团长 4=后勤组长 5=宣传组长 6=学生指挥 7=指挥助理 8=指挥',
  instrument VARCHAR(256) COMMENT '多个乐器用分号分隔',
  isMaster TINYINT(1) NOT NULL DEFAULT 0 COMMENT '0=否 1=是（声部首席）',
  avatarhash VARCHAR(255) COMMENT '头像图片SHA256哈希',
  isOrchestraMember TINYINT(1) NOT NULL DEFAULT 1 COMMENT '0=非乐团成员 1=乐团成员（琴房预约用）',
  PRIMARY KEY (personalId),
  UNIQUE KEY UNQ_Persons_Account (account)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- 活动信息
CREATE TABLE IF NOT EXISTS events (
  eventId VARCHAR(64) NOT NULL,
  year SMALLINT NOT NULL,
  month TINYINT NOT NULL,
  date TINYINT NOT NULL,
  startTime DATETIME,
  endTime DATETIME,
  title VARCHAR(200) DEFAULT '乐团活动',
  appendix TEXT,
  location VARCHAR(255) COMMENT '打卡地点坐标（格式：纬度,经度）',
  PRIMARY KEY (eventId)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- 出勤信息
CREATE TABLE IF NOT EXISTS attendance (
  attendanceId INT UNSIGNED NOT NULL AUTO_INCREMENT,
  personalId VARCHAR(64) NOT NULL,
  eventId VARCHAR(64) NOT NULL,
  title VARCHAR(200),
  method TINYINT(1) NOT NULL DEFAULT 0 COMMENT '0=报名 1=参加',
  PRIMARY KEY (attendanceId),
  UNIQUE KEY UNQ_Attendance_Personal_Event_Method (personalId, eventId, method),
  KEY FK_Attendance_Personal (personalId),
  KEY FK_Attendance_Event (eventId),
  CONSTRAINT FK_Attendance_Person FOREIGN KEY (personalId) REFERENCES persons(personalId) ON DELETE CASCADE ON UPDATE CASCADE
  -- 注意：eventId 是多态软引用（ARTICLE_<id> 或 events.eventId），故意不加外键，
  -- 否则报名/打卡写入会因外键失败（2026-10-14 踩过这个坑）
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- 乐谱文件夹（乐谱归类管理；文件夹删除时其中的乐谱回到“未分类”）
CREATE TABLE IF NOT EXISTS score_folders (
  folderId INT UNSIGNED NOT NULL AUTO_INCREMENT,
  name VARCHAR(200) NOT NULL COMMENT '文件夹名',
  createdBy VARCHAR(64) DEFAULT NULL COMMENT '创建人 personalId',
  createdAt DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updatedAt DATETIME DEFAULT NULL ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (folderId),
  UNIQUE KEY UNQ_ScoreFolders_Name (name)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- 乐谱信息
CREATE TABLE IF NOT EXISTS scores (
  scoreId INT UNSIGNED NOT NULL AUTO_INCREMENT,
  title VARCHAR(200) NOT NULL,
  isTotal TINYINT(1) NOT NULL DEFAULT 0,
  section VARCHAR(64) NOT NULL DEFAULT '',
  filehash VARCHAR(255) NOT NULL,
  folderId INT UNSIGNED DEFAULT NULL COMMENT '所属文件夹（NULL=未分类）',
  PRIMARY KEY (scoreId),
  UNIQUE KEY UNQ_Scores_Filehash (filehash),
  UNIQUE KEY UNQ_Scores_Title_Type_Section (title, isTotal, section),
  KEY idx_scores_folder (folderId),
  CONSTRAINT FK_Scores_Folder FOREIGN KEY (folderId)
    REFERENCES score_folders(folderId) ON DELETE SET NULL ON UPDATE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- 后勤信息
CREATE TABLE IF NOT EXISTS logistics (
  itemId VARCHAR(64) NOT NULL,
  name VARCHAR(200) NOT NULL,
  campus VARCHAR(64),
  address VARCHAR(255),
  imagehash VARCHAR(255) COMMENT '图片文件SHA256哈希',
  isPublic TINYINT(1) NOT NULL DEFAULT 0,
  belongsToId VARCHAR(64),
  PRIMARY KEY (itemId),
  KEY FK_Logistics_Owner (belongsToId),
  CONSTRAINT FK_Logistics_Owner FOREIGN KEY (belongsToId) REFERENCES persons(personalId) ON DELETE SET NULL ON UPDATE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- 琴房信息（琴房预约系统）
CREATE TABLE IF NOT EXISTS rooms (
  roomId VARCHAR(64) NOT NULL,
  campus VARCHAR(64) NOT NULL COMMENT '校区：玉泉路琴房/雁栖湖琴房/奥运村琴房',
  name VARCHAR(100) NOT NULL COMMENT '琴房名称',
  description VARCHAR(255) COMMENT '琴房描述',
  PRIMARY KEY (roomId)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- 琴房预约记录
CREATE TABLE IF NOT EXISTS reservations (
  id INT UNSIGNED NOT NULL AUTO_INCREMENT,
  roomId VARCHAR(64) NOT NULL,
  bookerId VARCHAR(64) NOT NULL COMMENT '主预约人 personalId',
  date DATE NOT NULL COMMENT '预约日期',
  startTime TIME NOT NULL COMMENT '开始时间',
  endTime TIME NOT NULL COMMENT '结束时间',
  participants JSON COMMENT '参与人 personalId 数组（含主预约人）',
  usePiano TINYINT(1) NOT NULL DEFAULT 0 COMMENT '是否使用琴房钢琴：0=否 1=是',
  acceptCoPractice TINYINT(1) NOT NULL DEFAULT 1 COMMENT '是否接受他人合练：0=否 1=是',
  createdAt DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (id),
  KEY idx_room_date (roomId, date),
  KEY idx_booker (bookerId),
  CONSTRAINT FK_Reservations_Room FOREIGN KEY (roomId) REFERENCES rooms(roomId) ON DELETE CASCADE ON UPDATE CASCADE,
  CONSTRAINT FK_Reservations_Booker FOREIGN KEY (bookerId) REFERENCES persons(personalId) ON DELETE CASCADE ON UPDATE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- 琴房初始数据（目前仅保留雁栖湖琴房）
INSERT IGNORE INTO rooms (roomId, campus, name, description) VALUES
('雁栖湖琴房', '雁栖湖琴房', '雁栖湖琴房', NULL);

-- 乐谱文件夹（乐谱归类管理）
CREATE TABLE IF NOT EXISTS score_folders (
  folderId INT UNSIGNED NOT NULL AUTO_INCREMENT,
  name VARCHAR(200) NOT NULL COMMENT '文件夹名',
  createdBy VARCHAR(64) DEFAULT NULL COMMENT '创建人 personalId',
  createdAt DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updatedAt DATETIME DEFAULT NULL ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (folderId),
  UNIQUE KEY UNQ_ScoreFolders_Name (name)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- 应用配置（键值对）
-- reservation_password：琴房负责人设置的四位预约密码，发展成员预约琴房时需输入
CREATE TABLE IF NOT EXISTS app_settings (
  `key` VARCHAR(64) NOT NULL COMMENT '配置键',
  `value` VARCHAR(255) NOT NULL COMMENT '配置值',
  updatedAt DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (`key`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;
INSERT IGNORE INTO app_settings (`key`, `value`) VALUES ('reservation_password', '8912');
