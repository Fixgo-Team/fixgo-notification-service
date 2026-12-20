-- V2__constraints_indexes.sql
-- Service: 08-notification-service (database fixgo_notification, MySQL 8).
-- Adds the foreign keys, CHECK and UNIQUE constraints, indexes, two views and a trigger.
-- Same content as the G2 delivery in fixgo-docs, without the schema prefix.
-- Names follow coding-standard.md: fk_, uq_, chk_, idx_, v_ and trg_.
-- user_id has NO foreign key in any table: it belongs to auth-service (BD-03, RNF-22).

-- Foreign keys, only between tables of this service. ON DELETE RESTRICT in all of them:
-- a device token or a notification that has deliveries is never erased, it is marked with
-- deleted_at instead (RN-08).
ALTER TABLE notification_deliveries
    ADD CONSTRAINT fk_notification_deliveries_notifications
        FOREIGN KEY (notification_id) REFERENCES notifications (id)
        ON DELETE RESTRICT ON UPDATE RESTRICT,
    ADD CONSTRAINT fk_notification_deliveries_device_tokens
        FOREIGN KEY (device_token_id) REFERENCES device_tokens (id)
        ON DELETE RESTRICT ON UPDATE RESTRICT;

-- Unique constraints.
-- RF5.1: one row per device, so the FCM token is unique. A removed token that registers
-- again is restored (deleted_at back to NULL), not inserted again.
ALTER TABLE device_tokens
    ADD CONSTRAINT uq_dt_token UNIQUE (token);
-- data-model.md: a notification is delivered once to each device.
ALTER TABLE notification_deliveries
    ADD CONSTRAINT uq_nd_notification_device UNIQUE (notification_id, device_token_id);
-- RF5.2: one setting per user and notification type.
ALTER TABLE notification_preferences
    ADD CONSTRAINT uq_np_user_type UNIQUE (user_id, type);

-- Check constraints. Each one cites the rule of the design that it enforces.
ALTER TABLE device_tokens
    -- RF5.1: a registration token is never empty.
    ADD CONSTRAINT chk_dt_token_not_empty CHECK (CHAR_LENGTH(TRIM(token)) > 0);

ALTER TABLE notifications
    -- RNF-12: the attempts are a counter of sends, so it cannot be negative.
    ADD CONSTRAINT chk_not_attempts CHECK (attempts >= 0),
    -- data-model.md: sent_at is the moment the send succeeded, so a SENT notification has it.
    ADD CONSTRAINT chk_not_sent_at CHECK (status <> 'SENT' OR sent_at IS NOT NULL),
    -- RF5.1: the title of a push, or the subject of an email, is never empty.
    ADD CONSTRAINT chk_not_title_not_empty CHECK (CHAR_LENGTH(TRIM(title)) > 0);

ALTER TABLE notification_deliveries
    -- data-model.md: a SENT delivery has the id that FCM returned and the moment it was sent.
    ADD CONSTRAINT chk_nd_sent
        CHECK (status <> 'SENT' OR (fcm_message_id IS NOT NULL AND sent_at IS NOT NULL));

ALTER TABLE notification_preferences
    -- RF5.2: the type of notification that the setting refers to is never empty.
    ADD CONSTRAINT chk_np_type_not_empty CHECK (CHAR_LENGTH(TRIM(type)) > 0);

-- Indexes, one per real query (data-model.md, section Indexes).
-- Find the active devices of a user when a notification is sent.
CREATE INDEX idx_dt_user ON device_tokens (user_id);
-- List the notifications of a user, newest first.
CREATE INDEX idx_not_user_created ON notifications (user_id, created_at);
-- RNF-12, RNF-29: find the pending sends whose retry is due.
CREATE INDEX idx_not_status_next ON notifications (status, next_attempt_at);
-- Foreign key: when FCM reports a token invalid, find every delivery sent to that device.
-- The UNIQUE constraint already covers the lookups by notification_id.
CREATE INDEX idx_nd_device_token_id
    ON notification_deliveries (device_token_id);

-- View for the retry job (RNF-12, RNF-29): the sends whose retry deadline has passed.
CREATE VIEW v_pending_retries AS
SELECT id, user_id, channel, type, attempts, next_attempt_at
FROM notifications
WHERE status = 'PENDING'
  AND deleted_at IS NULL
  AND next_attempt_at IS NOT NULL
  AND next_attempt_at <= CURRENT_TIMESTAMP;

-- View for monitoring by the IT administrator (RNF-28). It has no personal data: it leaves
-- out user_id, title, body and data (Law 1581 of 2012, data-security.md).
CREATE VIEW v_delivery_summary AS
SELECT n.id AS notification_id,
       n.type,
       n.channel,
       n.status,
       n.attempts,
       n.created_at,
       n.sent_at,
       COUNT(d.id) AS deliveries,
       COALESCE(SUM(d.status = 'SENT'), 0) AS deliveries_sent,
       COALESCE(SUM(d.status = 'FAILED'), 0) AS deliveries_failed
FROM notifications n
LEFT JOIN notification_deliveries d ON d.notification_id = n.id
WHERE n.deleted_at IS NULL
GROUP BY n.id, n.type, n.channel, n.status, n.attempts, n.created_at, n.sent_at;

-- Triggers. data-model.md: the notification is SENT when at least one of its deliveries was
-- accepted. The database keeps that true, so the application cannot forget it. A SENT
-- notification has no retry, so next_attempt_at is cleared (RNF-12).
DELIMITER $$

CREATE TRIGGER trg_nd_ai_sync_notification
AFTER INSERT ON notification_deliveries
FOR EACH ROW
BEGIN
    IF NEW.status = 'SENT' THEN
        UPDATE notifications
        SET status = 'SENT',
            sent_at = COALESCE(sent_at, NEW.sent_at),
            next_attempt_at = NULL
        WHERE id = NEW.notification_id
          AND status <> 'SENT';
    END IF;
END$$

CREATE TRIGGER trg_nd_au_sync_notification
AFTER UPDATE ON notification_deliveries
FOR EACH ROW
BEGIN
    IF NEW.status = 'SENT' AND OLD.status <> 'SENT' THEN
        UPDATE notifications
        SET status = 'SENT',
            sent_at = COALESCE(sent_at, NEW.sent_at),
            next_attempt_at = NULL
        WHERE id = NEW.notification_id
          AND status <> 'SENT';
    END IF;
END$$

DELIMITER ;
