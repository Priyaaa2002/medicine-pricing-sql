
CREATE DATABASE IF NOT EXISTS india_medicine_pricing;
USE india_medicine_pricing;

DROP TABLE IF EXISTS raw_branded_medicines;
CREATE TABLE raw_branded_medicines (
    id                  INT,
    name                VARCHAR(255),
    price               VARCHAR(255),
    is_discontinued     VARCHAR(255),
    manufacturer_name   VARCHAR(255),
    type                VARCHAR(255),
    pack_size_label     VARCHAR(255),
    short_composition1  VARCHAR(255),
    short_composition2  VARCHAR(255)
);
USE india_medicine_pricing;

LOAD DATA INFILE 'C:/ProgramData/MySQL/MySQL Server 8.0/Uploads/az_medicines_india.csv'
INTO TABLE raw_branded_medicines
CHARACTER SET utf8mb4
FIELDS TERMINATED BY ','
       OPTIONALLY ENCLOSED BY '"'
LINES TERMINATED BY '\r\n'
IGNORE 1 ROWS;

DROP TABLE IF EXISTS raw_jan_aushadhi;
CREATE TABLE raw_jan_aushadhi (
             sr_no         INT,
             drug_code     INT,
             generic_name  VARCHAR(255),
             unit_size     VARCHAR(50),
             mrp           VARCHAR(20));
LOAD DATA INFILE 'C:/ProgramData/MySQL/MySQL Server 8.0/Uploads/jan_aushadhi.csv'
INTO TABLE raw_jan_aushadhi
CHARACTER SET utf8mb4
FIELDS TERMINATED BY ','
      OPTIONALLY ENCLOSED BY '"'
LINES TERMINATED BY '\r\n'
IGNORE 1 ROWS;


             
             
             
             


