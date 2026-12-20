package co.fixgo.notification.config;

import io.swagger.v3.oas.models.OpenAPI;
import io.swagger.v3.oas.models.info.Info;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;

/** Title and version of the OpenAPI 3 contract that springdoc publishes at /v3/api-docs (RNF-24). */
@Configuration(proxyBeanMethods = false)
public class OpenApiConfig {

    @Bean
    OpenAPI notificationServiceOpenApi(@Value("${fixgo.api.version:v1}") String apiVersion) {
        return new OpenAPI().info(new Info()
                .title("FixGo notification-service")
                .description("Push notifications, emails, notification preferences and a record of every send "
                        + "(SRS v3.1: RF5.1, RF5.2, RF5.3; ADR-005).")
                .version(apiVersion));
    }
}
