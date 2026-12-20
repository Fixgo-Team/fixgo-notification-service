package co.fixgo.notification;

import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import co.fixgo.notification.support.MySqlContainerConfig;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.context.annotation.Import;
import org.springframework.test.web.servlet.MockMvc;

/**
 * Starts the whole application against a real MySQL: Flyway migrations, Hibernate schema validation, health and
 * the OpenAPI contract.
 */
@SpringBootTest
@AutoConfigureMockMvc
@Import(MySqlContainerConfig.class)
class NotificationServiceApplicationIT {

    @Autowired
    private MockMvc mockMvc;

    @Test
    void healthIsUpWithTheDatabase() throws Exception {
        mockMvc.perform(get("/actuator/health"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.status").value("UP"));
        mockMvc.perform(get("/actuator/health/readiness")).andExpect(status().isOk());
        mockMvc.perform(get("/actuator/health/liveness")).andExpect(status().isOk());
    }

    @Test
    void openApiContractNamesTheService() throws Exception {
        mockMvc.perform(get("/v3/api-docs"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.info.title").value("FixGo notification-service"))
                .andExpect(jsonPath("$.info.version").value("v1"));
    }

    @Test
    void swaggerUiIsServed() throws Exception {
        mockMvc.perform(get("/swagger-ui/index.html")).andExpect(status().isOk());
    }

    @Test
    void metricsAreNotExposedYet() throws Exception {
        mockMvc.perform(get("/actuator/metrics")).andExpect(status().isNotFound());
    }
}
