-- CREATE DATABASE github_events;
use github_events;

SHOW VARIABLES LIKE 'secure_file_priv';    -- Showing path where MySQL actually check files as valid or consider it.

-- ------------------------------------------------------- --
-- ------------------Table Creation----------------------- --

CREATE TABLE IF NOT EXISTS stg_dim_actor (
    id BIGINT,
    login VARCHAR(100)
);

CREATE TABLE IF NOT EXISTS stg_dim_repo (
    id BIGINT,
    repo_name VARCHAR(200)
    -- url removed to keep table minimal
);

CREATE TABLE IF NOT EXISTS stg_dim_org (
    id BIGINT,
    login VARCHAR(100),
    main_id BIGINT
    -- Optional: add url or avatar_url only if needed for dashboards
);

CREATE TABLE IF NOT EXISTS fact_events (
    id BIGINT,
    event_type VARCHAR(50),
    public BOOLEAN,
    created_at DATETIME,
    actor_id BIGINT,
    repo_id BIGINT
    -- Primary key and foreign keys added after removing duplicates
);

-- ------------------------------------------------------- --
-- ------------------Loading Data------------------------- --

LOAD DATA INFILE 'C:/ProgramData/MySQL/MySQL Server 8.0/Uploads/dim_actor.csv' INTO TABLE stg_dim_actor
FIELDS TERMINATED BY ',' ENCLOSED BY '"' LINES TERMINATED BY '\n' IGNORE 1 ROWS
(@id, @login, @gravatar_id, @url, @avatar)
SET
id = @id,
login = @login;

LOAD DATA INFILE 'C:/ProgramData/MySQL/MySQL Server 8.0/Uploads/dim_repo.csv' INTO TABLE stg_dim_repo
FIELDS TERMINATED BY ',' ENCLOSED BY '"' LINES TERMINATED BY '\n' IGNORE 1 ROWS
(@id, @repo_name, @url)
SET
id = @id,
repo_name = @repo_name;

LOAD DATA INFILE 'C:/ProgramData/MySQL/MySQL Server 8.0/Uploads/dim_org.csv' INTO TABLE stg_dim_org
FIELDS TERMINATED BY ',' ENCLOSED BY '"' LINES TERMINATED BY '\n' IGNORE 1 ROWS
(@id, @login, @gravatar_id, @url, @avatar, @main_id)
SET
id = @id,
login = @login,
main_id = @main_id;

LOAD DATA INFILE 'C:/ProgramData/MySQL/MySQL Server 8.0/Uploads/fact_events.csv' INTO TABLE fact_events
FIELDS TERMINATED BY ',' ENCLOSED BY '"' LINES TERMINATED BY '\n' IGNORE 1 ROWS
(id, event_type, public, created_at, actor_id, repo_id);

-- ------------------------------------------------------- --
-- ------------------Manipulation------------------------- --

CREATE TABLE dim_actor AS
SELECT id, MIN(login) AS login
FROM stg_dim_actor
GROUP BY id;

SELECT COUNT(*) AS total_rows, COUNT(DISTINCT id, login)  AS unique_actors
FROM stg_dim_actor;

CREATE TABLE dim_repo AS
SELECT id, MIN(repo_name) AS repo_name
FROM stg_dim_repo
GROUP BY id;

SELECT COUNT(*) AS total_rows, COUNT(DISTINCT id)  AS unique_actors
FROM stg_dim_repo;

CREATE TABLE dim_org AS
SELECT DISTINCT *
FROM stg_dim_org;

SELECT COUNT(Distinct id, login) FROM dim_org;
Select * from dim_org;

ALTER TABLE dim_actor
ADD PRIMARY KEY (id);

ALTER TABLE dim_repo
ADD PRIMARY KEY (id);

ALTER TABLE fact_events
ADD PRIMARY KEY (id),
ADD CONSTRAINT fk_actor FOREIGN KEY (actor_id) REFERENCES dim_actor(id),
ADD CONSTRAINT fk_repo  FOREIGN KEY (repo_id)  REFERENCES dim_repo(id);

ALTER TABLE dim_org                     -- for Foreign Key, Primary Key Should be available or make it
ADD PRIMARY KEY (main_id),
ADD CONSTRAINT fk_fact FOREIGN KEY (main_id) REFERENCES fact_events(id);

-- ------------------------------------------------------- --
-- ------------------Questions---------------------------- --

-- Actor --
-- How many unique actors participated in events?
SELECT COUNT(DISTINCT actor_id) AS unique_actors
FROM fact_events;

-- Top 10 actors by number of events
SELECT 
    a.id,
    a.login,
    COUNT(*) AS event_count
FROM fact_events f
JOIN dim_actor a ON f.actor_id = a.id
GROUP BY a.id, a.login
ORDER BY event_count DESC
LIMIT 10;

-- Repo --
-- How many unique repositories have events?
SELECT COUNT(DISTINCT repo_id) AS active_repos
FROM fact_events;

-- Top 10 repositories by activity
SELECT 
    r.id,
    r.repo_name,
    COUNT(*) AS event_count
FROM fact_events f
JOIN dim_repo r ON f.repo_id = r.id
GROUP BY r.id, r.repo_name
ORDER BY event_count DESC
LIMIT 10;

-- org --
-- How many unique organizations exist?
SELECT COUNT(DISTINCT id) AS unique_orgs
FROM dim_org;

-- Top organizations by number of events
Select login, count(*) as event_count
from dim_org
group by login
order by count(*) Desc
Limit 5;

-- event-focused -- 
-- Total number of events
SELECT COUNT(*) AS total_events
FROM fact_events;

-- Public vs private events
SELECT 
    public,
    COUNT(*) AS event_count
FROM fact_events
GROUP BY public;

-- Events per event type
SELECT 
    event_type,
    COUNT(*) AS event_count
FROM fact_events
GROUP BY event_type
ORDER BY event_count DESC;

-- Actor–Repo interaction counts
SELECT 
    actor_id,
    repo_id,
    COUNT(*) AS event_count
FROM fact_events
GROUP BY actor_id, repo_id
ORDER BY event_count DESC;

-- Repositories with more than 5 unique actors
SELECT 
    repo_id,
    COUNT(DISTINCT actor_id) AS unique_actors
FROM fact_events
GROUP BY repo_id
HAVING COUNT(DISTINCT actor_id) > 5;

-- Actors who worked on only one repository
SELECT actor_id
FROM fact_events
GROUP BY actor_id
HAVING COUNT(DISTINCT repo_id) = 1;

-- Events per day
SELECT 
    DATE(created_at) AS event_date,
    COUNT(*) AS event_count
FROM fact_events
GROUP BY DATE(created_at)
ORDER BY event_date;

-- First and last event per actor
SELECT 
    actor_id,
    MIN(created_at) AS first_event,
    MAX(created_at) AS last_event
FROM fact_events
GROUP BY actor_id;

-- Most active day per repository
SELECT 
    repo_id,
    DATE(created_at) AS event_date,
    COUNT(*) AS event_count
FROM fact_events
GROUP BY repo_id, DATE(created_at)
ORDER BY event_count DESC;

-- Rank actors by total events
SELECT
    actor_id,
    COUNT(*) AS event_count,
    RANK() OVER (ORDER BY COUNT(*) DESC) AS actor_rank
FROM fact_events
GROUP BY actor_id;

-- Top 3 repos per actor
SELECT *
FROM (
    SELECT
        actor_id,
        repo_id,
        COUNT(*) AS event_count,
        ROW_NUMBER() OVER (
            PARTITION BY actor_id
            ORDER BY COUNT(*) DESC
        ) AS rn
    FROM fact_events
    GROUP BY actor_id, repo_id
) t
WHERE rn <= 3;

-- Cumulative events per actor over time
SELECT
    actor_id,
    created_at,
    COUNT(*) OVER (
        PARTITION BY actor_id
        ORDER BY created_at
        ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW
    ) AS cumulative_events
FROM fact_events;

-- Events with missing actor references
SELECT COUNT(*) AS invalid_actor_events
FROM fact_events f
LEFT JOIN dim_actor a ON f.actor_id = a.id
WHERE a.id IS NULL;

-- Repositories with no events
SELECT r.id, r.repo_name
FROM dim_repo r
LEFT JOIN fact_events f ON r.id = f.repo_id
WHERE f.repo_id IS NULL;

-- --------------------------------------------------- --
--                   Final table                       --
-- --------------------------------------------------- --
SELECT
    f.id AS event_id,
    f.event_type,
    f.public,
    f.created_at,
    a.login AS actor_login,
    r.repo_name,
    o.login AS org_login
FROM fact_events f
JOIN dim_actor a ON f.actor_id = a.id
JOIN dim_repo r ON f.repo_id = r.id
LEFT JOIN dim_org o ON f.id = o.main_id;
