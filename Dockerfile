# Stage 1: build the JAR with Maven and JDK 21
FROM maven:3.9-eclipse-temurin-21 AS build
WORKDIR /app
COPY pom.xml .
RUN mvn -B -q dependency:go-offline
COPY src ./src
RUN mvn -B -q package -DskipTests

# Stage 2: small image with only the JRE, run by a user without privileges (RNF-27)
FROM eclipse-temurin:21-jre
WORKDIR /app
RUN useradd --system --uid 1001 fixgo
COPY --from=build /app/target/fixgo-notification-service.jar app.jar
USER fixgo
EXPOSE 8082
ENTRYPOINT ["java", "-jar", "/app/app.jar"]
