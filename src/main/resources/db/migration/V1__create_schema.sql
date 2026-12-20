-- V1__create_schema.sql
-- Service: 08-notification-service (database fixgo_notification, MySQL 8).
-- Creates the 5 tables of data-model.md with primary key, types and NOT NULL. The database itself
-- is created by the environment (docker-compose, Testcontainers), not by Flyway.
-- Same schema as the G2 delivery in fixgo-docs (09-microservices/services/08-notification-service/db),
-- without the schema prefix so that Flyway runs it on the configured database.
-- Foreign keys, CHECK, UNIQUE, indexes, views and the trigger go in V2.
-- Types follow data-model.md and 06-data/modeling-conventions.md: BIGINT AUTO_INCREMENT keys
-- (BD-02), TIMESTAMP in UTC, utf8mb4 (BD-01) and deleted_at in every table (RN-08).

-- The FCM registration token of each device (RF5.1).
-- user_id belongs to auth-service: only the identifier is stored, with no foreign key (BD-03).
CREATE TABLE device_tokens (
    id            BIGINT        NOT NULL AUTO_INCREMENT,
    user_id       BIGINT        NOT NULL,
    token         VARCHAR(512)  NOT NULL,
    platform      ENUM('ANDROID', 'WEB') NOT NULL,
    active        BOOLEAN       NOT NULL DEFAULT TRUE,
    created_at    TIMESTAMP     NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at    TIMESTAMP     NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    last_seen_at  TIMESTAMP     NOT NULL DEFAULT CURRENT_TIMESTAMP,
    deleted_at    TIMESTAMP     NULL,
    CONSTRAINT pk_device_tokens PRIMARY KEY (id)
) ENGINE = InnoDB DEFAULT CHARSET = utf8mb4;

-- The record of every send, push or email (RF5.1, RF5.3, RNF-12).
CREATE TABLE notifications (
    id               BIGINT         NOT NULL AUTO_INCREMENT,
    user_id          BIGINT         NOT NULL,
    type             VARCHAR(40)    NOT NULL,
    channel          ENUM('PUSH', 'EMAIL') NOT NULL,
    title            VARCHAR(120)   NOT NULL,
    body             VARCHAR(1000)  NOT NULL,
    data             JSON           NULL,
    status           ENUM('PENDING', 'SENT', 'FAILED') NOT NULL DEFAULT 'PENDING',
    attempts         INT            NOT NULL DEFAULT 0,
    next_attempt_at  TIMESTAMP      NULL,
    error            VARCHAR(500)   NULL,
    created_at       TIMESTAMP      NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at       TIMESTAMP      NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    sent_at          TIMESTAMP      NULL,
    deleted_at       TIMESTAMP      NULL,
    CONSTRAINT pk_notifications PRIMARY KEY (id)
) ENGINE = InnoDB DEFAULT CHARSET = utf8mb4;

-- Intermediate table of the N:M between notifications and device_tokens: the outcome of
-- sending one push notification to one device (FCM answers once per token).
CREATE TABLE notification_deliveries (
    id               BIGINT        NOT NULL AUTO_INCREMENT,
    notification_id  BIGINT        NOT NULL,
    device_token_id  BIGINT        NOT NULL,
    status           ENUM('PENDING', 'SENT', 'FAILED') NOT NULL DEFAULT 'PENDING',
    fcm_message_id   VARCHAR(200)  NULL,
    error            VARCHAR(500)  NULL,
    sent_at          TIMESTAMP     NULL,
    created_at       TIMESTAMP     NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at       TIMESTAMP     NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    deleted_at       TIMESTAMP     NULL,
    CONSTRAINT pk_notification_deliveries PRIMARY KEY (id)
) ENGINE = InnoDB DEFAULT CHARSET = utf8mb4;

-- Whether each user receives each type of notification (RF5.2).
CREATE TABLE notification_preferences (
    id          BIGINT       NOT NULL AUTO_INCREMENT,
    user_id     BIGINT       NOT NULL,
    type        VARCHAR(40)  NOT NULL,
    enabled     BOOLEAN      NOT NULL DEFAULT TRUE,
    created_at  TIMESTAMP    NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at  TIMESTAMP    NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    deleted_at  TIMESTAMP    NULL,
    CONSTRAINT pk_notification_preferences PRIMARY KEY (id)
) ENGINE = InnoDB DEFAULT CHARSET = utf8mb4;

-- The audit table, the same structure in every service (BD-06, RNF-21).
-- It only admits inserts, so it has no updated_at.
CREATE TABLE audit_log (
    id          BIGINT       NOT NULL AUTO_INCREMENT,
    user_id     BIGINT       NULL,
    action      VARCHAR(50)  NOT NULL,
    module      VARCHAR(50)  NOT NULL,
    result      VARCHAR(20)  NOT NULL,
    ip          VARCHAR(45)  NULL,
    created_at  TIMESTAMP    NOT NULL DEFAULT CURRENT_TIMESTAMP,
    deleted_at  TIMESTAMP    NULL,
    CONSTRAINT pk_audit_log PRIMARY KEY (id)
) ENGINE = InnoDB DEFAULT CHARSET = utf8mb4;
