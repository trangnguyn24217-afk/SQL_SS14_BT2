DROP PROCEDURE IF EXISTS TransferBed;
DROP TABLE IF EXISTS Beds;
DROP TABLE IF EXISTS Patients;

CREATE TABLE Patients (
    patient_id  INT          NOT NULL PRIMARY KEY,
    full_name   VARCHAR(100) NOT NULL
);

CREATE TABLE Beds (
    bed_id      INT  NOT NULL PRIMARY KEY,
    patient_id  INT  NULL,
    FOREIGN KEY (patient_id) REFERENCES Patients(patient_id)
);

INSERT INTO Patients VALUES
(1, 'Nguyễn Văn An'),
(2, 'Trần Thị Bình'),
(3, 'Lê Văn Cường');

INSERT INTO Beds VALUES
(101, 1),
(102, 2),
(103, NULL),
(104, NULL);

DELIMITER //

CREATE PROCEDURE TransferBed_BUGGY(IN p_patient_id INT, IN p_new_bed_id INT)
BEGIN
    UPDATE Beds SET patient_id = NULL  WHERE patient_id = p_patient_id;
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Mất kết nối đột ngột!';
    UPDATE Beds SET patient_id = p_patient_id WHERE bed_id = p_new_bed_id;
END //

CREATE PROCEDURE TransferBed(IN p_patient_id INT, IN p_new_bed_id INT)
BEGIN
    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Chuyển giường thất bại. Toàn bộ giao dịch đã được hoàn tác.';
    END;

    IF NOT EXISTS (SELECT 1 FROM Patients WHERE patient_id = p_patient_id) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Bệnh nhân không tồn tại.';
    END IF;

    IF NOT EXISTS (SELECT 1 FROM Beds WHERE bed_id = p_new_bed_id AND patient_id IS NULL) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Giường mới không tồn tại hoặc đã có người.';
    END IF;

    START TRANSACTION;

        UPDATE Beds SET patient_id = NULL        WHERE patient_id  = p_patient_id;
        UPDATE Beds SET patient_id = p_patient_id WHERE bed_id      = p_new_bed_id;

    COMMIT;
END //

DELIMITER ;

SELECT 'TRẠNG THÁI BAN ĐẦU' AS ghi_chu, b.bed_id, b.patient_id, p.full_name
  FROM Beds b LEFT JOIN Patients p USING (patient_id) ORDER BY b.bed_id;

CALL TransferBed_BUGGY(1, 103);

SELECT 'SAU SỰ CỐ (thủ tục lỗi) — bệnh nhân 1 mất tích' AS ghi_chu,
       b.bed_id, b.patient_id, p.full_name
  FROM Beds b LEFT JOIN Patients p USING (patient_id) ORDER BY b.bed_id;

UPDATE Beds SET patient_id = 1 WHERE bed_id = 101;

SELECT 'ĐÃ KHÔI PHỤC DỮ LIỆU' AS ghi_chu, b.bed_id, b.patient_id, p.full_name
  FROM Beds b LEFT JOIN Patients p USING (patient_id) ORDER BY b.bed_id;

CALL TransferBed(1, 103);

SELECT 'TEST 1 — Chuyển thành công (BN 1: 101 → 103)' AS ghi_chu,
       b.bed_id, b.patient_id, p.full_name
  FROM Beds b LEFT JOIN Patients p USING (patient_id) ORDER BY b.bed_id;

CALL TransferBed(2, 101);

SELECT 'TEST 2 — Chuyển thành công (BN 2: 102 → 101)' AS ghi_chu,
       b.bed_id, b.patient_id, p.full_name
  FROM Beds b LEFT JOIN Patients p USING (patient_id) ORDER BY b.bed_id;

CALL TransferBed(1, 101);

SELECT 'TEST 3 — Giường đã có người → ROLLBACK, dữ liệu giữ nguyên' AS ghi_chu,
       b.bed_id, b.patient_id, p.full_name
  FROM Beds b LEFT JOIN Patients p USING (patient_id) ORDER BY b.bed_id;

CALL TransferBed(999, 104);

CALL TransferBed(3, 999);

SELECT 'KẾT QUẢ CUỐI CÙNG' AS ghi_chu, b.bed_id, b.patient_id, p.full_name
  FROM Beds b LEFT JOIN Patients p USING (patient_id) ORDER BY b.bed_id;
