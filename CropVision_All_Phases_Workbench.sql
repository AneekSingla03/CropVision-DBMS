/*
 CROPVISION - COMPLETE MYSQL WORKBENCH SCRIPT
 Covers the executable database work across the project:
 Phase 1: requirements represented by the CropVision entities/rules
 Phase 2: database + 15 relational tables, keys and constraints
 Phase 3: normalized relational design (same 15-table schema; no extra SQL transformation)
 Phase 4: 2 cursor procedures, 2 operational procedures, 2 functions and 2 triggers

 IMPORTANT:
 - Run on MySQL 8.0.16+.
 - This script creates a fresh database named CropVision_DBMS.
 - If you already have data in a database with this name, BACK IT UP first.
   The script does NOT drop the database or existing tables.
 - The Phase 2 CURRENT_DATE check is enforced in the observation procedure,
   not as a CHECK constraint, because MySQL CHECK constraints cannot use
   nondeterministic current-date functions.
 - Modal_Price is not stored because the project defines it as derived and
   the schema has no quantity/volume column for a weighted-average formula.
*/

CREATE DATABASE IF NOT EXISTS CropVision_DBMS;
USE CropVision_DBMS;

-- =========================================================
-- PHASE 2: RELATIONAL DATABASE SCHEMA (15 TABLES)
-- Create parent tables before child tables.
-- =========================================================

CREATE TABLE IF NOT EXISTS FARMER (
    Farmer_ID BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
    F_Name VARCHAR(80) NOT NULL,
    L_Name VARCHAR(80) NOT NULL,
    State VARCHAR(80),
    District VARCHAR(80),
    Village VARCHAR(100),
    CONSTRAINT pk_farmer PRIMARY KEY (Farmer_ID)
) ENGINE=InnoDB;

CREATE TABLE IF NOT EXISTS FARMER_PHONE (
    Farmer_ID BIGINT UNSIGNED NOT NULL,
    Phone_No CHAR(10) NOT NULL,
    CONSTRAINT pk_farmer_phone PRIMARY KEY (Farmer_ID, Phone_No),
    CONSTRAINT fk_phone_farmer FOREIGN KEY (Farmer_ID)
        REFERENCES FARMER(Farmer_ID) ON DELETE CASCADE,
    CONSTRAINT chk_phone_digits CHECK (Phone_No REGEXP '^[0-9]{10}$')
) ENGINE=InnoDB;

CREATE TABLE IF NOT EXISTS FARM (
    Farm_ID BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
    Farmer_ID BIGINT UNSIGNED NOT NULL,
    Farm_Name VARCHAR(120),
    Total_Area_Acres DECIMAL(10,2) NOT NULL,
    Ownership_Type VARCHAR(40),
    Geo_Location VARCHAR(255),
    CONSTRAINT pk_farm PRIMARY KEY (Farm_ID),
    CONSTRAINT fk_farm_farmer FOREIGN KEY (Farmer_ID)
        REFERENCES FARMER(Farmer_ID) ON DELETE RESTRICT,
    CONSTRAINT chk_farm_area CHECK (Total_Area_Acres > 0)
) ENGINE=InnoDB;

CREATE TABLE IF NOT EXISTS FIELD (
    Farm_ID BIGINT UNSIGNED NOT NULL,
    Field_Seq_No INT UNSIGNED NOT NULL,
    Plot_Area DECIMAL(10,2) NOT NULL,
    Soil_Type VARCHAR(80),
    Irrigation_Source VARCHAR(100),
    CONSTRAINT pk_field PRIMARY KEY (Farm_ID, Field_Seq_No),
    CONSTRAINT fk_field_farm FOREIGN KEY (Farm_ID)
        REFERENCES FARM(Farm_ID) ON DELETE CASCADE,
    CONSTRAINT chk_plot_area CHECK (Plot_Area > 0)
) ENGINE=InnoDB;

CREATE TABLE IF NOT EXISTS CROP (
    Crop_ID BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
    Crop_Name VARCHAR(100) NOT NULL,
    Scientific_Name VARCHAR(150),
    Category VARCHAR(80),
    Optimal_pH_Min DECIMAL(4,2),
    Optimal_pH_Max DECIMAL(4,2),
    CONSTRAINT pk_crop PRIMARY KEY (Crop_ID),
    CONSTRAINT uq_crop_name UNIQUE (Crop_Name),
    CONSTRAINT chk_crop_ph CHECK (
        Optimal_pH_Min IS NULL OR Optimal_pH_Max IS NULL
        OR Optimal_pH_Min <= Optimal_pH_Max
    )
) ENGINE=InnoDB;

CREATE TABLE IF NOT EXISTS CROP_CYCLE (
    Cycle_ID BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
    Farm_ID BIGINT UNSIGNED NOT NULL,
    Field_Seq_No INT UNSIGNED NOT NULL,
    Crop_ID BIGINT UNSIGNED NOT NULL,
    Sowing_Date DATE,
    Expected_Harvest_Date DATE,
    Actual_Harvest_Date DATE,
    Season VARCHAR(10) NOT NULL,
    Cycle_Status VARCHAR(20) NOT NULL,
    CONSTRAINT pk_cycle PRIMARY KEY (Cycle_ID),
    CONSTRAINT fk_cycle_field FOREIGN KEY (Farm_ID, Field_Seq_No)
        REFERENCES FIELD(Farm_ID, Field_Seq_No) ON DELETE CASCADE,
    CONSTRAINT fk_cycle_crop FOREIGN KEY (Crop_ID)
        REFERENCES CROP(Crop_ID),
    CONSTRAINT chk_cycle_season CHECK (Season IN ('Kharif','Rabi','Zaid')),
    CONSTRAINT chk_cycle_status CHECK (
        Cycle_Status IN ('PLANNED','SOWN','GROWING','HARVESTED','FAILED')
    )
) ENGINE=InnoDB;

CREATE TABLE IF NOT EXISTS CROP_OBSERVATION (
    Observation_ID BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
    Cycle_ID BIGINT UNSIGNED NOT NULL,
    Obs_Date DATE NOT NULL,
    Visual_Symptoms TEXT,
    Growth_Stage VARCHAR(80),
    Image_Ref_URL VARCHAR(500),
    CONSTRAINT pk_observation PRIMARY KEY (Observation_ID),
    CONSTRAINT fk_observation_cycle FOREIGN KEY (Cycle_ID)
        REFERENCES CROP_CYCLE(Cycle_ID) ON DELETE CASCADE
) ENGINE=InnoDB;

CREATE TABLE IF NOT EXISTS DISEASE (
    Disease_ID BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
    Common_Name VARCHAR(120) NOT NULL,
    Pathogen_Type VARCHAR(30) NOT NULL,
    Severity_Level VARCHAR(30),
    Typical_Symptoms TEXT,
    CONSTRAINT pk_disease PRIMARY KEY (Disease_ID),
    CONSTRAINT chk_pathogen CHECK (
        Pathogen_Type IN ('FUNGAL','BACTERIAL','VIRAL','PEST','NUTRIENT_DEFICIENCY')
    )
) ENGINE=InnoDB;

CREATE TABLE IF NOT EXISTS IDENTIFIED_DISEASE (
    Observation_ID BIGINT UNSIGNED NOT NULL,
    Disease_ID BIGINT UNSIGNED NOT NULL,
    Infection_Severity VARCHAR(30),
    Affected_Area_Percentage DECIMAL(5,2),
    CONSTRAINT pk_identified_disease PRIMARY KEY (Observation_ID, Disease_ID),
    CONSTRAINT fk_ident_obs FOREIGN KEY (Observation_ID)
        REFERENCES CROP_OBSERVATION(Observation_ID) ON DELETE CASCADE,
    CONSTRAINT fk_ident_disease FOREIGN KEY (Disease_ID)
        REFERENCES DISEASE(Disease_ID),
    CONSTRAINT chk_affected_area CHECK (
        Affected_Area_Percentage BETWEEN 0 AND 100
    )
) ENGINE=InnoDB;

CREATE TABLE IF NOT EXISTS DIAGNOSIS (
    Diagnosis_ID BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
    Observation_ID BIGINT UNSIGNED NOT NULL,
    Diagnosis_Date DATE NOT NULL,
    Confidence_Score DECIMAL(4,3),
    Verified_By_Expert BOOLEAN NOT NULL DEFAULT FALSE,
    CONSTRAINT pk_diagnosis PRIMARY KEY (Diagnosis_ID),
    CONSTRAINT uq_diagnosis_observation UNIQUE (Observation_ID),
    CONSTRAINT fk_diagnosis_obs FOREIGN KEY (Observation_ID)
        REFERENCES CROP_OBSERVATION(Observation_ID) ON DELETE CASCADE,
    CONSTRAINT chk_confidence CHECK (
        Confidence_Score BETWEEN 0 AND 1
    )
) ENGINE=InnoDB;

CREATE TABLE IF NOT EXISTS ADVISORY (
    Advisory_ID BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
    Diagnosis_ID BIGINT UNSIGNED NOT NULL,
    Advice_Text TEXT NOT NULL,
    Recommended_Chemical VARCHAR(150),
    Dosage_Instruction TEXT,
    Issued_Date DATE NOT NULL,
    CONSTRAINT pk_advisory PRIMARY KEY (Advisory_ID),
    CONSTRAINT fk_advisory_diagnosis FOREIGN KEY (Diagnosis_ID)
        REFERENCES DIAGNOSIS(Diagnosis_ID) ON DELETE CASCADE
) ENGINE=InnoDB;

CREATE TABLE IF NOT EXISTS WEATHER_RECORD (
    Weather_Log_ID BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
    Log_Date DATE NOT NULL,
    Max_Temp DECIMAL(5,2),
    Min_Temp DECIMAL(5,2),
    Humidity_Pct DECIMAL(5,2),
    Rainfall_mm DECIMAL(8,2),
    CONSTRAINT pk_weather PRIMARY KEY (Weather_Log_ID),
    CONSTRAINT chk_weather_temp CHECK (
        Min_Temp IS NULL OR Max_Temp IS NULL OR Min_Temp <= Max_Temp
    ),
    CONSTRAINT chk_humidity CHECK (
        Humidity_Pct BETWEEN 0 AND 100
    ),
    CONSTRAINT chk_rainfall CHECK (Rainfall_mm >= 0)
) ENGINE=InnoDB;

CREATE TABLE IF NOT EXISTS FARM_WEATHER (
    Farm_ID BIGINT UNSIGNED NOT NULL,
    Weather_Log_ID BIGINT UNSIGNED NOT NULL,
    Distance_To_Station_km DECIMAL(7,2) NOT NULL,
    CONSTRAINT pk_farm_weather PRIMARY KEY (Farm_ID, Weather_Log_ID),
    CONSTRAINT fk_fw_farm FOREIGN KEY (Farm_ID)
        REFERENCES FARM(Farm_ID) ON DELETE CASCADE,
    CONSTRAINT fk_fw_weather FOREIGN KEY (Weather_Log_ID)
        REFERENCES WEATHER_RECORD(Weather_Log_ID) ON DELETE CASCADE,
    CONSTRAINT chk_station_distance CHECK (Distance_To_Station_km >= 0)
) ENGINE=InnoDB;

CREATE TABLE IF NOT EXISTS MARKET (
    Market_ID BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
    Market_Name VARCHAR(150) NOT NULL,
    State VARCHAR(80),
    District VARCHAR(100) NOT NULL,
    Operating_Days VARCHAR(150),
    CONSTRAINT pk_market PRIMARY KEY (Market_ID),
    CONSTRAINT uq_market_district UNIQUE (Market_Name, District)
) ENGINE=InnoDB;

CREATE TABLE IF NOT EXISTS MARKET_PRICE_RECORD (
    Price_Record_ID BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
    Market_ID BIGINT UNSIGNED NOT NULL,
    Crop_ID BIGINT UNSIGNED NOT NULL,
    Record_Date DATE NOT NULL,
    Min_Price DECIMAL(12,2) NOT NULL,
    Max_Price DECIMAL(12,2) NOT NULL,
    CONSTRAINT pk_price_record PRIMARY KEY (Price_Record_ID),
    CONSTRAINT fk_price_market FOREIGN KEY (Market_ID)
        REFERENCES MARKET(Market_ID),
    CONSTRAINT fk_price_crop FOREIGN KEY (Crop_ID)
        REFERENCES CROP(Crop_ID),
    CONSTRAINT chk_price_range CHECK (Min_Price <= Max_Price)
) ENGINE=InnoDB;

-- =========================================================
-- PHASE 3: NORMALIZED DESIGN
-- The 15-table schema above is the normalized relational
-- design: atomic phone numbers, associative M:N tables and
-- composite keys are retained. No duplicate data tables
-- are created for normalization.
-- =========================================================

-- =========================================================
-- PHASE 4: FUNCTIONS
-- =========================================================

DROP FUNCTION IF EXISTS fn_crop_cycle_age_days;
DELIMITER $$
CREATE FUNCTION fn_crop_cycle_age_days(p_Cycle_ID BIGINT UNSIGNED)
RETURNS INT
NOT DETERMINISTIC
READS SQL DATA
BEGIN
    DECLARE v_sowing_date DATE;
    DECLARE v_cycle_count INT DEFAULT 0;

    SELECT COUNT(*), MAX(Sowing_Date)
    INTO v_cycle_count, v_sowing_date
    FROM CROP_CYCLE
    WHERE Cycle_ID = p_Cycle_ID;

    IF v_cycle_count = 0 OR v_sowing_date IS NULL THEN
        RETURN NULL;
    END IF;

    IF v_sowing_date > CURDATE() THEN
        RETURN 0;
    END IF;

    RETURN DATEDIFF(CURDATE(), v_sowing_date);
END $$
DELIMITER ;

DROP FUNCTION IF EXISTS fn_market_price_range;
DELIMITER $$
CREATE FUNCTION fn_market_price_range(p_Price_Record_ID BIGINT UNSIGNED)
RETURNS DECIMAL(12,2)
NOT DETERMINISTIC
READS SQL DATA
BEGIN
    DECLARE v_min_price DECIMAL(12,2);
    DECLARE v_max_price DECIMAL(12,2);
    DECLARE v_record_count INT DEFAULT 0;

    SELECT COUNT(*), MAX(Min_Price), MAX(Max_Price)
    INTO v_record_count, v_min_price, v_max_price
    FROM MARKET_PRICE_RECORD
    WHERE Price_Record_ID = p_Price_Record_ID;

    IF v_record_count = 0 THEN
        RETURN NULL;
    END IF;

    RETURN v_max_price - v_min_price;
END $$
DELIMITER ;

-- =========================================================
-- PHASE 4: CURSOR PROCEDURE 1
-- Crop Cycle Health Review
-- =========================================================

DROP PROCEDURE IF EXISTS sp_review_crop_cycle_health;
DELIMITER $$
CREATE PROCEDURE sp_review_crop_cycle_health()
BEGIN
    DECLARE v_done INT DEFAULT 0;
    DECLARE v_cursor_open INT DEFAULT 0;
    DECLARE v_cycle_id BIGINT UNSIGNED;
    DECLARE v_farm_id BIGINT UNSIGNED;
    DECLARE v_field_no INT UNSIGNED;
    DECLARE v_crop_name VARCHAR(100);
    DECLARE v_season VARCHAR(10);
    DECLARE v_cycle_status VARCHAR(20);
    DECLARE v_observation_count INT;
    DECLARE v_diagnosis_count INT;
    DECLARE v_health_remark VARCHAR(40);

    DECLARE cycle_cursor CURSOR FOR
        SELECT cc.Cycle_ID, cc.Farm_ID, cc.Field_Seq_No,
               c.Crop_Name, cc.Season, cc.Cycle_Status,
               (SELECT COUNT(*)
                FROM CROP_OBSERVATION co
                WHERE co.Cycle_ID = cc.Cycle_ID),
               (SELECT COUNT(*)
                FROM CROP_OBSERVATION co
                JOIN DIAGNOSIS d ON d.Observation_ID = co.Observation_ID
                WHERE co.Cycle_ID = cc.Cycle_ID)
        FROM CROP_CYCLE cc
        JOIN CROP c ON c.Crop_ID = cc.Crop_ID
        WHERE cc.Cycle_Status IN ('SOWN','GROWING','PLANNED')
        ORDER BY cc.Cycle_ID;

    DECLARE CONTINUE HANDLER FOR NOT FOUND SET v_done = 1;
    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        IF v_cursor_open = 1 THEN
            CLOSE cycle_cursor;
        END IF;
        DROP TEMPORARY TABLE IF EXISTS Crop_Cycle_Health_Report;
        RESIGNAL;
    END;

    DROP TEMPORARY TABLE IF EXISTS Crop_Cycle_Health_Report;
    CREATE TEMPORARY TABLE Crop_Cycle_Health_Report (
        Cycle_ID BIGINT UNSIGNED,
        Farm_ID BIGINT UNSIGNED,
        Field_Seq_No INT UNSIGNED,
        Crop_Name VARCHAR(100),
        Season VARCHAR(10),
        Cycle_Status VARCHAR(20),
        Observation_Count INT,
        Diagnosis_Count INT,
        Health_Remark VARCHAR(40)
    );

    OPEN cycle_cursor;
    SET v_cursor_open = 1;

    cycle_loop: LOOP
        FETCH cycle_cursor INTO
            v_cycle_id, v_farm_id, v_field_no, v_crop_name,
            v_season, v_cycle_status, v_observation_count,
            v_diagnosis_count;

        IF v_done = 1 THEN
            LEAVE cycle_loop;
        END IF;

        IF v_observation_count = 0 THEN
            SET v_health_remark = 'Observation Needed';
        ELSEIF v_diagnosis_count = 0 THEN
            SET v_health_remark = 'Review Needed';
        ELSE
            SET v_health_remark = 'Diagnosis Available';
        END IF;

        INSERT INTO Crop_Cycle_Health_Report
        VALUES (
            v_cycle_id, v_farm_id, v_field_no, v_crop_name,
            v_season, v_cycle_status, v_observation_count,
            v_diagnosis_count, v_health_remark
        );
    END LOOP;

    CLOSE cycle_cursor;
    SET v_cursor_open = 0;

    SELECT * FROM Crop_Cycle_Health_Report ORDER BY Cycle_ID;
    DROP TEMPORARY TABLE Crop_Cycle_Health_Report;
END $$
DELIMITER ;

-- =========================================================
-- PHASE 4: CURSOR PROCEDURE 2
-- Mandi Market Price Range Review
-- =========================================================

DROP PROCEDURE IF EXISTS sp_review_market_price_ranges;
DELIMITER $$
CREATE PROCEDURE sp_review_market_price_ranges()
BEGIN
    DECLARE v_done INT DEFAULT 0;
    DECLARE v_cursor_open INT DEFAULT 0;
    DECLARE v_record_id BIGINT UNSIGNED;
    DECLARE v_record_date DATE;
    DECLARE v_market_name VARCHAR(150);
    DECLARE v_district VARCHAR(100);
    DECLARE v_crop_name VARCHAR(100);
    DECLARE v_min_price DECIMAL(12,2);
    DECLARE v_max_price DECIMAL(12,2);
    DECLARE v_price_range DECIMAL(12,2);
    DECLARE v_price_remark VARCHAR(30);

    DECLARE price_cursor CURSOR FOR
        SELECT mpr.Price_Record_ID, mpr.Record_Date,
               m.Market_Name, m.District, c.Crop_Name,
               mpr.Min_Price, mpr.Max_Price
        FROM MARKET_PRICE_RECORD mpr
        JOIN MARKET m ON m.Market_ID = mpr.Market_ID
        JOIN CROP c ON c.Crop_ID = mpr.Crop_ID
        ORDER BY mpr.Record_Date DESC, m.Market_Name, c.Crop_Name;

    DECLARE CONTINUE HANDLER FOR NOT FOUND SET v_done = 1;
    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        IF v_cursor_open = 1 THEN
            CLOSE price_cursor;
        END IF;
        DROP TEMPORARY TABLE IF EXISTS Market_Price_Review;
        RESIGNAL;
    END;

    DROP TEMPORARY TABLE IF EXISTS Market_Price_Review;
    CREATE TEMPORARY TABLE Market_Price_Review (
        Price_Record_ID BIGINT UNSIGNED,
        Record_Date DATE,
        Market_Name VARCHAR(150),
        District VARCHAR(100),
        Crop_Name VARCHAR(100),
        Min_Price DECIMAL(12,2),
        Max_Price DECIMAL(12,2),
        Price_Range DECIMAL(12,2),
        Price_Remark VARCHAR(30)
    );

    OPEN price_cursor;
    SET v_cursor_open = 1;

    price_loop: LOOP
        FETCH price_cursor INTO
            v_record_id, v_record_date, v_market_name,
            v_district, v_crop_name, v_min_price, v_max_price;

        IF v_done = 1 THEN
            LEAVE price_loop;
        END IF;

        SET v_price_range = v_max_price - v_min_price;

        IF v_price_range >= 1000 THEN
            SET v_price_remark = 'Wide Price Range';
        ELSEIF v_price_range >= 300 THEN
            SET v_price_remark = 'Moderate Range';
        ELSE
            SET v_price_remark = 'Narrow Price Range';
        END IF;

        INSERT INTO Market_Price_Review
        VALUES (
            v_record_id, v_record_date, v_market_name,
            v_district, v_crop_name, v_min_price, v_max_price,
            v_price_range, v_price_remark
        );
    END LOOP;

    CLOSE price_cursor;
    SET v_cursor_open = 0;

    SELECT * FROM Market_Price_Review
    ORDER BY Record_Date DESC, Market_Name, Crop_Name;
    DROP TEMPORARY TABLE Market_Price_Review;
END $$
DELIMITER ;

-- =========================================================
-- PHASE 4: STORED PROCEDURE 1
-- Add Crop Health Observation
-- Observation_ID is AUTO_INCREMENT in the Phase 2 schema.
-- =========================================================

DROP PROCEDURE IF EXISTS sp_add_crop_observation;
DELIMITER $$
CREATE PROCEDURE sp_add_crop_observation(
    IN p_Cycle_ID BIGINT UNSIGNED,
    IN p_Obs_Date DATE,
    IN p_Visual_Symptoms TEXT,
    IN p_Growth_Stage VARCHAR(80),
    IN p_Image_Ref_URL VARCHAR(500)
)
BEGIN
    DECLARE v_cycle_count INT DEFAULT 0;
    DECLARE v_cycle_status VARCHAR(20);

    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        RESIGNAL;
    END;

    START TRANSACTION;

    IF p_Cycle_ID IS NULL OR p_Obs_Date IS NULL THEN
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Cycle ID and observation date are required.';
    END IF;

    IF p_Obs_Date > CURDATE() THEN
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Observation date cannot be in the future.';
    END IF;

    SELECT COUNT(*), MAX(Cycle_Status)
    INTO v_cycle_count, v_cycle_status
    FROM CROP_CYCLE
    WHERE Cycle_ID = p_Cycle_ID;

    IF v_cycle_count = 0 THEN
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Crop cycle does not exist.';
    END IF;

    IF v_cycle_status NOT IN ('SOWN','GROWING','HARVESTED','FAILED') THEN
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Observation can be added only to a started or completed crop cycle.';
    END IF;

    INSERT INTO CROP_OBSERVATION
        (Cycle_ID, Obs_Date, Visual_Symptoms, Growth_Stage, Image_Ref_URL)
    VALUES
        (p_Cycle_ID, p_Obs_Date, p_Visual_Symptoms, p_Growth_Stage, p_Image_Ref_URL);

    COMMIT;

    SELECT Observation_ID, Cycle_ID, Obs_Date,
           'Crop observation saved successfully.' AS Message
    FROM CROP_OBSERVATION
    WHERE Observation_ID = LAST_INSERT_ID();
END $$
DELIMITER ;

-- =========================================================
-- PHASE 4: STORED PROCEDURE 2
-- Issue Diagnosis-Based Advisory
-- Advisory_ID is AUTO_INCREMENT in the Phase 2 schema.
-- =========================================================

DROP PROCEDURE IF EXISTS sp_issue_crop_advisory;
DELIMITER $$
CREATE PROCEDURE sp_issue_crop_advisory(
    IN p_Diagnosis_ID BIGINT UNSIGNED,
    IN p_Advice_Text TEXT,
    IN p_Recommended_Chemical VARCHAR(150),
    IN p_Dosage_Instruction TEXT,
    IN p_Issued_Date DATE
)
BEGIN
    DECLARE v_diagnosis_count INT DEFAULT 0;
    DECLARE v_diagnosis_date DATE;

    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        RESIGNAL;
    END;

    START TRANSACTION;

    IF p_Diagnosis_ID IS NULL OR p_Advice_Text IS NULL
       OR p_Issued_Date IS NULL THEN
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Diagnosis ID, advice text and issue date are required.';
    END IF;

    SELECT COUNT(*), MAX(Diagnosis_Date)
    INTO v_diagnosis_count, v_diagnosis_date
    FROM DIAGNOSIS
    WHERE Diagnosis_ID = p_Diagnosis_ID;

    IF v_diagnosis_count = 0 THEN
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Diagnosis does not exist.';
    END IF;

    IF p_Issued_Date <= v_diagnosis_date THEN
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Advisory issue date must be later than diagnosis date.';
    END IF;

    INSERT INTO ADVISORY
        (Diagnosis_ID, Advice_Text, Recommended_Chemical,
         Dosage_Instruction, Issued_Date)
    VALUES
        (p_Diagnosis_ID, p_Advice_Text, p_Recommended_Chemical,
         p_Dosage_Instruction, p_Issued_Date);

    COMMIT;

    SELECT Advisory_ID, Diagnosis_ID, Issued_Date,
           'Advisory issued successfully.' AS Message
    FROM ADVISORY
    WHERE Advisory_ID = LAST_INSERT_ID();
END $$
DELIMITER ;

-- =========================================================
-- PHASE 4: TRIGGER 1
-- Validate Field Plot Area
-- =========================================================

DROP TRIGGER IF EXISTS trg_validate_field_plot_area;
DELIMITER $$
CREATE TRIGGER trg_validate_field_plot_area
BEFORE INSERT ON FIELD
FOR EACH ROW
BEGIN
    DECLARE v_farm_area DECIMAL(10,2);

    SELECT Total_Area_Acres
    INTO v_farm_area
    FROM FARM
    WHERE Farm_ID = NEW.Farm_ID;

    IF NEW.Plot_Area <= 0 THEN
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Field plot area must be greater than zero.';
    END IF;

    IF NEW.Plot_Area > v_farm_area THEN
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Field plot area cannot exceed the total farm area.';
    END IF;
END $$
DELIMITER ;

-- =========================================================
-- PHASE 4: TRIGGER 2
-- Validate Advisory Issue Date
-- =========================================================

DROP TRIGGER IF EXISTS trg_validate_advisory_issue_date;
DELIMITER $$
CREATE TRIGGER trg_validate_advisory_issue_date
BEFORE INSERT ON ADVISORY
FOR EACH ROW
BEGIN
    DECLARE v_diagnosis_date DATE;

    SELECT Diagnosis_Date
    INTO v_diagnosis_date
    FROM DIAGNOSIS
    WHERE Diagnosis_ID = NEW.Diagnosis_ID;

    IF NEW.Issued_Date <= v_diagnosis_date THEN
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Advisory issue date must be later than diagnosis date.';
    END IF;
END $$
DELIMITER ;

-- =========================================================
-- FINAL VERIFICATION
-- =========================================================

SHOW TABLES;

SHOW PROCEDURE STATUS
WHERE Db = DATABASE();

SHOW FUNCTION STATUS
WHERE Db = DATABASE();

SHOW TRIGGERS;

-- Check the normalized schema and table structures:
SHOW CREATE TABLE FARMER;
SHOW CREATE TABLE FIELD;
SHOW CREATE TABLE CROP_CYCLE;
SHOW CREATE TABLE CROP_OBSERVATION;
SHOW CREATE TABLE MARKET_PRICE_RECORD;

-- Function tests (results depend on inserted records):
SELECT Cycle_ID, Sowing_Date,
       fn_crop_cycle_age_days(Cycle_ID) AS Crop_Age_Days
FROM CROP_CYCLE
ORDER BY Cycle_ID;

SELECT Price_Record_ID, Record_Date, Min_Price, Max_Price,
       fn_market_price_range(Price_Record_ID) AS Price_Range
FROM MARKET_PRICE_RECORD
ORDER BY Record_Date DESC;

-- Cursor report calls:
CALL sp_review_crop_cycle_health();
CALL sp_review_market_price_ranges();

-- =========================================================
-- OPTIONAL PROCEDURE TESTS
-- Uncomment only after inserting suitable parent records.
-- Use an existing Cycle_ID and Diagnosis_ID.
-- =========================================================

-- Successful observation test:
-- CALL sp_add_crop_observation(
--     1, CURDATE(), 'Yellowing on lower leaves', 'Vegetative', NULL
-- );

-- Successful advisory test (date must be later than diagnosis date):
-- CALL sp_issue_crop_advisory(
--     1,
--     'Monitor the affected leaves and follow expert guidance.',
--     NULL,
--     'Follow the dosage prescribed by the qualified expert.',
--     DATE_ADD(CURDATE(), INTERVAL 1 DAY)
-- );

-- Invalid observation test (future date should be rejected):
-- CALL sp_add_crop_observation(
--     1, DATE_ADD(CURDATE(), INTERVAL 1 DAY),
--     'Test symptom', 'Vegetative', NULL
-- );

-- Invalid advisory test (date must be later than diagnosis date):
-- CALL sp_issue_crop_advisory(
--     1, 'Invalid date test', NULL, NULL, CURDATE()
-- );
