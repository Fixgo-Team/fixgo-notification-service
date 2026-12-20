package co.fixgo.notification.support;

import org.springframework.boot.test.context.TestConfiguration;
import org.springframework.boot.testcontainers.service.connection.ServiceConnection;
import org.springframework.context.annotation.Bean;
import org.testcontainers.mysql.MySQLContainer;

/**
 * Real MySQL 8.4 in a container for the integration tests (BD-01). Spring takes the URL and the credentials from
 * the container through @ServiceConnection, and the Flyway migrations run on it.
 * <p>
 * {@code --log-bin-trust-function-creators=1} lets the application user create the triggers of V2: MySQL 8 has
 * binary logging on, and without SUPER it refuses CREATE TRIGGER (error 1419). docker-compose.yml sets the same.
 */
@TestConfiguration(proxyBeanMethods = false)
public class MySqlContainerConfig {

    @Bean
    @ServiceConnection
    MySQLContainer mysqlContainer() {
        return new MySQLContainer("mysql:8.4")
                .withDatabaseName("fixgo_notification")
                .withCommand("--character-set-server=utf8mb4", "--collation-server=utf8mb4_unicode_ci",
                        "--log-bin-trust-function-creators=1");
    }
}
