
# Stage 1: Build the Java application
FROM maven:3.9.9-eclipse-temurin-21 AS builder

WORKDIR /build

COPY pom.xml .
COPY src ./src

RUN mvn -B clean package -DskipTests


# Stage 2: Runtime image
FROM eclipse-temurin:21-jre-jammy

WORKDIR /app

# Create a non-root user
RUN groupadd --system appgroup \
    && useradd --system --gid appgroup appuser

# Copy only the executable JAR
COPY --from=builder /build/target/habit-tracker.jar app.jar

# Application port
EXPOSE 8081

# Run as non-root
USER appuser

ENTRYPOINT ["java", "-jar", "/app/app.jar"]