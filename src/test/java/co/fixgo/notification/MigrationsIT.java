package co.fixgo.notification;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

import co.fixgo.notification.support.MySqlContainerConfig;
import java.util.List;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.context.annotation.Import;
import org.springframework.dao.DataAccessException;
import org.springframework.dao.DataIntegrityViolationException;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.transaction.annotation.Transactional;

/**
 * Checks that Flyway V1 and V2 build the schema of the G2 delivery on a real MySQL: the 5 tables, the 2 views,
 * the 2 triggers and a sample of the constraints. Each test runs in a transaction that is rolled back.
 */
@SpringBootTest
@Import(MySqlContainerConfig.class)
@Transactional
class MigrationsIT {

    @Autowired
    private JdbcTemplate jdbc;

    @Test
    void flywayAppliedBothMigrations() {
        List<String> versions = jdbc.queryForList(
                "SELECT version FROM flyway_schema_history WHERE success = 1 ORDER BY installed_rank", String.class);
        assertThat(versions).containsExactly("1", "2");
    }

    @Test
    void createsTheFiveTablesAndTheTwoViews() {
        List<String> tables = jdbc.queryForList(
                "SELECT table_name FROM information_schema.tables WHERE table_schema = DATABASE()"
                        + " AND table_type = 'BASE TABLE' AND table_name <> 'flyway_schema_history'",
                String.class);
        assertThat(tables).containsExactlyInAnyOrder("device_tokens", "notifications", "notification_deliveries",
                "notification_preferences", "audit_log");

        List<String> views = jdbc.queryForList(
                "SELECT table_name FROM information_schema.views WHERE table_schema = DATABASE()", String.class);
        assertThat(views).containsExactlyInAnyOrder("v_pending_retries", "v_delivery_summary");
    }

    @Test
    void createsTheTwoDeliveryTriggers() {
        List<String> triggers = jdbc.queryForList(
                "SELECT trigger_name FROM information_schema.triggers WHERE trigger_schema = DATABASE()",
                String.class);
        assertThat(triggers).containsExactlyInAnyOrder("trg_nd_ai_sync_notification", "trg_nd_au_sync_notification");
    }

    @Test
    void theSameTokenCannotBeRegisteredTwice() {
        insertDevice(1L, "token-a");
        assertThatThrownBy(() -> insertDevice(2L, "token-a")).isInstanceOf(DataIntegrityViolationException.class);
    }

    @Test
    void aSentNotificationNeedsItsSentAt() {
        assertThatThrownBy(() -> jdbc.update(
                "INSERT INTO notifications (user_id, type, channel, title, body, status) VALUES (?, ?, ?, ?, ?, ?)",
                1L, "REQUEST_STATUS_CHANGED", "PUSH", "Title", "Body", "SENT"))
                // MySQL error 3819; Spring does not translate it into DataIntegrityViolationException
                .isInstanceOf(DataAccessException.class)
                .hasMessageContaining("chk_not_sent_at");
    }

    @Test
    void aSentDeliveryMarksItsNotificationAsSent() {
        long deviceId = insertDevice(7L, "token-b");
        jdbc.update("INSERT INTO notifications (user_id, type, channel, title, body, next_attempt_at)"
                + " VALUES (?, ?, ?, ?, ?, CURRENT_TIMESTAMP)", 7L, "REQUEST_STATUS_CHANGED", "PUSH", "Title", "Body");
        long notificationId = lastId();

        jdbc.update("INSERT INTO notification_deliveries (notification_id, device_token_id, status, fcm_message_id,"
                + " sent_at) VALUES (?, ?, 'SENT', 'msg-1', CURRENT_TIMESTAMP)", notificationId, deviceId);

        assertThat(jdbc.queryForObject("SELECT status FROM notifications WHERE id = ?", String.class, notificationId))
                .isEqualTo("SENT");
        assertThat(jdbc.queryForObject("SELECT next_attempt_at IS NULL FROM notifications WHERE id = ?",
                Boolean.class, notificationId)).isTrue();
    }

    private long insertDevice(long userId, String token) {
        jdbc.update("INSERT INTO device_tokens (user_id, token, platform) VALUES (?, ?, 'ANDROID')", userId, token);
        return lastId();
    }

    private long lastId() {
        return jdbc.queryForObject("SELECT LAST_INSERT_ID()", Long.class);
    }
}
