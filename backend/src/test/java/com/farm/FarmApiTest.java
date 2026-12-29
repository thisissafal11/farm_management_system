package com.farm;

import com.fasterxml.jackson.databind.*;
import java.net.*;
import java.net.http.*;
import java.time.LocalDate;
import java.util.*;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.test.web.server.LocalServerPort;
import static org.junit.jupiter.api.Assertions.*;

@SpringBootTest(webEnvironment = SpringBootTest.WebEnvironment.RANDOM_PORT,
        properties = "spring.datasource.url=jdbc:h2:mem:farmtests;DB_CLOSE_DELAY=-1")
class FarmApiTest {
    @LocalServerPort int port;
    @Autowired ObjectMapper json;

    class Client implements AutoCloseable {
        final HttpClient client = HttpClient.newBuilder().cookieHandler(new CookieManager()).build();
        final String email = UUID.randomUUID() + "@example.test";
        String csrf;

        JsonNode call(String method, String path, Object body, int expected) throws Exception {
            boolean form = body instanceof String;
            var request = HttpRequest.newBuilder(URI.create("http://127.0.0.1:" + port + "/api/v2/" + path))
                    .header("Content-Type", form ? "application/x-www-form-urlencoded" : "application/json")
                    .method(method, body == null ? HttpRequest.BodyPublishers.noBody()
                            : HttpRequest.BodyPublishers.ofString(form ? (String) body : json.writeValueAsString(body)));
            if (csrf != null && !method.equals("GET")) request.header("X-CSRF-TOKEN", csrf);
            var response = client.send(request.build(), HttpResponse.BodyHandlers.ofString());
            assertEquals(expected, response.statusCode(), method + " " + path + " " + response.body());
            return json.readTree(response.body());
        }

        void login() throws Exception {
            csrf = get("auth/csrf").get("token").asText();
            post("auth/register", Map.of("name", "Owner", "email", email, "password", "Testfarm123"));
            call("POST", "auth/login", "email=" + email + "&password=Testfarm123", 204);
            csrf = get("auth/csrf").get("token").asText();
        }

        JsonNode get(String path) throws Exception {
            return call("GET", path, null, 200);
        }

        JsonNode post(String path, Object body) throws Exception {
            return call("POST", path, body, 201);
        }

        String farm() throws Exception {
            return "farms/" + post("farms", Map.of("name", "Hillside")).get("id") + "/";
        }

        public void close() {
            client.close();
        }
    }

    @Test
    void loginAndLogoutEnforceSessionAndCsrf() throws Exception {
        try (Client c = new Client()) {
            c.call("GET", "farms", null, 401);
            c.call("POST", "auth/register", Map.of(), 403);
            c.login();
            assertTrue(c.get("farms").isEmpty());
            c.call("POST", "auth/logout", null, 204);
            c.call("GET", "farms", null, 401);
        }
    }

    @Test
    void ownershipAndMembership() throws Exception {
        try (Client owner = new Client(); Client other = new Client()) {
            owner.login();
            other.login();
            String f = owner.farm();
            String farm = f.substring(0, f.length()-1);
            other.call("GET", f+"dashboard", null, 404);
            other.call("POST", f+"fields", Map.of("name", "North"), 404);
            owner.post(f+"members", Map.of("email", other.email, "role", "VIEWER"));
            var ownerId = owner.get(f+"members").get(0).get("id");
            String id = other.get(f+"members").findValues("id").stream()
                    .filter(n -> !n.equals(ownerId)).findFirst().orElseThrow().asText();
            other.call("POST", f+"fields", Map.of("name", "North"), 403);
            owner.call("PUT", f+"members/"+id, Map.of("email", other.email, "role", "EDITOR"), 204);
            other.call("DELETE", farm, null, 403);
            var field = other.post(f+"fields", Map.of("name", "North", "soilType", "Clay"));
            assertEquals("Clay", field.get("soilType").asText());
            owner.call("DELETE", farm, null, 409);
            owner.call("DELETE", f+"members/"+id, null, 204);
            other.call("GET", f+"fields", null, 404);
            owner.call("DELETE", f+"fields/"+field.get("id"), null, 204);
            owner.call("DELETE", farm, null, 204);
        }
    }

    @Test
    void linkedRecordsAndDashboard() throws Exception {
        try (Client c = new Client()) {
            c.login();
            String f = c.farm();
            String second = c.farm();
            var field = c.post(f+"fields", Map.of("name", "East", "area", "1.503")).get("id");
            var season = c.post(f+"seasons", Map.of("name", "Spring")).get("id");
            var cropInput = Map.of("fieldId", field, "seasonId", season, "cropType", "Rice");
            c.call("POST", second+"crops", cropInput, 404);
            var crop = c.post(f+"crops", cropInput).get("id");
            var harvest = c.post(f+"harvests", Map.of("cropId", crop, "harvestDate", "2026-06-11",
                    "quantity", 30, "unit", "kg")).get("id");
            c.call("DELETE", second+"harvests/"+harvest, null, 404);
            c.call("DELETE", f+"fields/"+field, null, 409);
            var animal = c.post(f+"livestock", Map.of("species", "Goat", "tagNo", "G1")).get("id");
            c.call("POST", f+"livestock", Map.of("species", "Goat", "tagNo", "G1"), 409);
            c.post(f+"health", Map.of("livestockId", animal, "checkDate", "2020-01-02", "nextCheck", LocalDate.now()));
            var activity = c.post(f+"activities", Map.of("title", "Feed", "livestockId", animal)).get("id");
            var user = c.get(f+"members").get(0).get("id");
            var task = c.post(f+"tasks", Map.of("title", "Feed daily", "activityId", activity, "assignedTo", user));
            var dashboard = c.get(f+"dashboard");
            assertEquals(1, dashboard.get("openTasks").asInt());
            assertEquals(1, dashboard.get("healthChecks").size());
            assertEquals("Owner", dashboard.at("/nextTasks/0/assignee").asText());
            c.call("PUT", f+"tasks/"+task.get("id"), Map.of("title", "Feed daily", "status", "DONE"), 200);
            assertEquals(0, c.get(f+"dashboard").get("openTasks").asInt());
            assertEquals(0, c.get(second+"dashboard").get("harvests").asInt());
            assertEquals("30.000", c.get(f+"reports?from=2026-06-11&to=2026-06-11").at("/harvests/0/quantity").asText());
            c.call("POST", f+"seasons", Map.of("name", "X", "startDate", "2025-01-02", "endDate", "2025-01-01"), 400);
            c.call("POST", f+"fields", Map.of("name", "East", "farmId", 999), 400);
        }
    }

    @Test
    void stockHistoryRollsBackOnInvalidChange() throws Exception {
        try (Client c = new Client()) {
            c.login();
            String f = c.farm();
            var item = c.post(f+"inventory", Map.of("name", "Seed", "unit", "kg", "reorderLevel", 2)).get("id");
            var in = c.post(f+"movements", Map.of("itemId", item, "quantity", 5, "movementType", "IN",
                    "occurredAt", "2026-05-03T08:00")).get("id");
            c.post(f+"movements", Map.of("itemId", item, "quantity", "3.5", "movementType", "OUT",
                    "occurredAt", "2026-05-04T08:00"));
            c.call("DELETE", f+"movements/"+in, null, 409);
            c.call("PUT", f+"movements/"+in, Map.of("itemId", item, "quantity", 10, "movementType", "IN",
                    "occurredAt", "2026-05-05T08:00"), 409);
            assertEquals("1.500", c.get(f+"dashboard").at("/lowStock/0/balance").asText());
            assertEquals(2, c.get(f+"movements").size());
        }
    }

    @Test
    void reportsRespectCurrencyDatesAndPrecision() throws Exception {
        try (Client c = new Client()) {
            c.login();
            String f = c.farm();
            c.post(f+"finance", transaction("INCOME", "120.25", "NPR", "2026-03-01"));
            c.post(f+"finance", transaction("EXPENSE", "30.24", "NPR", "2026-03-02"));
            c.post(f+"finance", transaction("INCOME", "20", "USD", "2026-03-01"));
            c.post(f+"finance", transaction("EXPENSE", "25", "USD", "2026-04-01"));
            c.call("POST", f+"finance", transaction("EXPENSE", "0.001", "NPR", "2026-03-01"), 400);
            var report = c.get(f+"reports?from=2026-03-01&to=2026-03-31");
            assertEquals("90.01", report.at("/totals/0/net").asText());
            assertEquals("20.00", report.at("/totals/1/net").asText());
            assertEquals(3, report.get("categories").size());
        }
    }

    @Test
    void cannotMoveRecordsBetweenFarmsOrForgeTheirOwner() throws Exception {
        try (Client c = new Client()) {
            c.login();
            String a = c.farm();
            String b = c.farm();
            var fieldA = c.post(a+"fields", Map.of("name", "A")).get("id");
            var fieldB = c.post(b+"fields", Map.of("name", "B")).get("id");
            var seasonB = c.post(b+"seasons", Map.of("name", "Winter")).get("id");
            var crop = c.post(a+"crops", Map.of("fieldId", fieldA, "cropType", "Corn")).get("id");
            String path = a+"crops/"+crop;
            c.call("PUT", path, Map.of("fieldId", fieldB, "cropType", "Wheat"), 404);
            c.call("PUT", path, Map.of("fieldId", fieldA, "seasonId", seasonB, "cropType", "Wheat"), 404);
            c.call("PUT", path, Map.of("fieldId", fieldA, "cropType", "Wheat", "farmId", 1), 400);
            assertEquals("Corn", c.get(path).get("cropType").asText());
            assertTrue(c.get(b+"crops").isEmpty());
            c.call("POST", b+"activities", Map.of("title", "Harvest", "cropId", crop), 404);
            c.call("POST", a+"tasks", Map.of("title", "Harvest", "assignedTo", 9999999), 400);
            c.call("POST", a+"movements", Map.of("itemId", 1, "quantity", 0), 404);
            c.call("GET", b+"reports?from=2026-11-01&to=2026-10-01", null, 400);
        }
    }

    @Test
    void requiredInputsAndFailedSignIn() throws Exception {
        try (Client c = new Client()) {
            c.csrf = c.get("auth/csrf").get("token").asText();
            c.call("POST", "auth/register", Map.of("name", "Farmer", "email", c.email, "password", "short"), 400);
            c.call("POST", "auth/login", "email=" + c.email + "&password=wrong", 401);
            c.call("GET", "farms", null, 401);
            c.login();
            c.call("POST", "farms", Map.of("name", " "), 400);
            c.call("POST", "farms", Map.of("name", "Farm", "area", -1), 400);
            String f = c.farm();
            c.call("POST", f+"finance", Map.of("amount", 30, "category", "Feed", "currency", "NPR",
                    "transactionDate", "2026-04-01"), 400);
            var item = c.post(f+"inventory", Map.of("name", "Feed", "unit", "kg")).get("id");
            c.call("POST", f+"movements", Map.of("itemId", item, "quantity", 1, "occurredAt", "2026-04-01T10:00"), 400);
            c.call("POST", f+"movements", Map.of("itemId", item, "movementType", "IN", "quantity", 0,
                    "occurredAt", "2026-04-01T10:00"), 400);
        }
    }

    private Map<String, String> transaction(String kind, String amount, String currency, String date) {
        return Map.of("category", "Crops", "kind", kind, "amount", amount,
                "currency", currency, "transactionDate", date);
    }
}
