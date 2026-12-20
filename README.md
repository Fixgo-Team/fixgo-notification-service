# fixgo-notification-service

Microservicio de notificaciones de FixGo: notificaciones push, correos, preferencias de notificación y el registro de cada envío (ADR-005).

| Dato | Valor |
|---|---|
| Requisitos del SRS v3.1 | RF5.1 (push), RF5.2 (preferencias), RF5.3 (correo) |
| Puerto | `8082` |
| Base de datos | MySQL 8 · `fixgo_notification` |
| Stack | Java 21, Spring Boot 4.2, Spring Data JPA, Flyway, springdoc-openapi |
| Responsable | Juan David Romero Calderón |

> **Estado: porción N1 (esqueleto).** Hay base de datos, migraciones, salud y Swagger, pero todavía no hay endpoints de negocio ni seguridad. Llegan en las porciones siguientes (N2 seguridad, N3 dispositivos, N4 envío, N5 reintentos, N6 preferencias e historial, N7 FCM real, N8 correo).

## Requisitos

- JDK 21 (sirve uno más nuevo: el código se compila para 21).
- Maven: no hace falta instalarlo, el repo trae Maven Wrapper (`mvnw` / `mvnw.cmd`).
- Docker y Docker Compose (también para las pruebas de integración con Testcontainers).

## Ejecutar con Docker

```bash
cp .env.example .env      # pon DB_PASSWORD y MYSQL_ROOT_PASSWORD
docker compose up --build
```

## Ejecutar en local (la API sin Docker)

```bash
docker compose up -d notification-db
# exporta DB_PASSWORD con el mismo valor de .env
./mvnw spring-boot:run    # en Windows: .\mvnw.cmd spring-boot:run
```

Spring no lee `.env`: con Maven, exporta las variables o defínelas en el IDE.

## Direcciones

| Ruta | Para qué |
|---|---|
| `GET /actuator/health` | Salud del servicio y de la base de datos |
| `GET /actuator/health/readiness`, `/actuator/health/liveness` | Sondas para el orquestador |
| `GET /actuator/info` | Información del servicio |
| `GET /v3/api-docs` | Contrato OpenAPI 3 (RNF-24) |
| `GET /swagger-ui.html` | Swagger UI |

Las métricas (`/actuator/metrics`) no se exponen hasta que N2 añada la seguridad.

## Variables de entorno

Toda la configuración sale de variables de entorno (RNF-27). Detalle en `.env.example`.

| Variable | Por defecto | Para qué |
|---|---|---|
| `SERVER_PORT` | `8082` | Puerto HTTP |
| `DB_HOST` / `DB_PORT` | `localhost` / `3308` | Servidor MySQL (en compose: `notification-db` / `3306`) |
| `DB_NAME` | `fixgo_notification` | Base de datos |
| `DB_USERNAME` / `DB_PASSWORD` | `fixgo` / vacío | Credenciales de la base |
| `DB_HOST_PORT` | `3308` | Solo compose: puerto del equipo donde se publica MySQL |
| `MYSQL_ROOT_PASSWORD` | ninguno | Solo compose: contraseña de root del contenedor |
| `JPA_SHOW_SQL` | `false` | Mostrar el SQL de Hibernate |

## Base de datos

Las migraciones de Flyway (`src/main/resources/db/migration`) crean el mismo esquema entregado en la guía G2 (`fixgo-docs`, `09-microservices/services/08-notification-service/db`):

- **V1:** las 5 tablas: `device_tokens`, `notifications`, `notification_deliveries`, `notification_preferences` y `audit_log`.
- **V2:** llaves foráneas, `UNIQUE`, `CHECK`, índices, 2 vistas y 2 triggers.

V2 crea triggers. MySQL 8 tiene el registro binario activo y, sin el privilegio `SUPER`, rechaza `CREATE TRIGGER` (error 1419). Por eso el compose y las pruebas arrancan MySQL con `--log-bin-trust-function-creators=1`. Cualquier otro servidor donde corra el servicio necesita la misma opción, o que las migraciones las ejecute un usuario con ese privilegio.

Hibernate solo valida el esquema (`ddl-auto=validate`, BD-04). Los roles de base de datos (V3 de G2) y los datos de ejemplo (V4 de G2) no van en las migraciones de la aplicación: los roles se crean por entorno.

## Pruebas

```bash
./mvnw test      # pruebas unitarias
./mvnw verify    # además las de integración (*IT, con MySQL real) y la puerta de cobertura de JaCoCo
```

Las pruebas `*IT` necesitan Docker. La cobertura mínima es 80 % de líneas en todo el servicio y 90 % en `service`, `policy` y `model` (RNF-23). Esta última regla está apagada mientras esos paquetes estén vacíos. El informe queda en `target/site/jacoco`.

GitHub Actions (`.github/workflows/ci.yml`) ejecuta `./mvnw verify` en cada push y pull request hacia `main`.

## Convenciones

Ramas `feature/<porción>-<tema>`, un PR por porción hacia `main`, Conventional Commits y merge commit. Nunca subir `.env` ni credenciales de Firebase.
