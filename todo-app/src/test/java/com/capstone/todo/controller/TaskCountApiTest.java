package com.capstone.todo.controller;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertTrue;

import com.capstone.todo.dto.TaskRequest;
import com.capstone.todo.repository.TaskRepository;
import com.capstone.todo.service.TaskService;
import java.net.URI;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpRequest.BodyPublishers;
import java.net.http.HttpResponse;
import java.net.http.HttpResponse.BodyHandlers;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.ValueSource;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.test.context.SpringBootTest.WebEnvironment;
import org.springframework.boot.test.web.server.LocalServerPort;
import tools.jackson.databind.JsonNode;
import tools.jackson.databind.json.JsonMapper;

/**
 * API-level tests for GET /api/tasks/count (US-109). Uses exactly
 * {@code @SpringBootTest(webEnvironment = RANDOM_PORT)} so the cached context of TaskApiTest is reused.
 */
@SpringBootTest(webEnvironment = WebEnvironment.RANDOM_PORT)
class TaskCountApiTest {

    @LocalServerPort
    int port;

    @Autowired
    TaskService service;

    @Autowired
    TaskRepository repository;

    private final HttpClient client = HttpClient.newHttpClient();
    private final JsonMapper json = JsonMapper.builder().build();

    @BeforeEach
    void clearBefore() {
        repository.deleteAll();
    }

    @AfterEach
    void clearAfter() {
        repository.deleteAll();
    }

    private HttpResponse<String> send(String method, String path, String body) throws Exception {
        HttpRequest.Builder b = HttpRequest.newBuilder(URI.create("http://localhost:" + port + path))
                .header("Content-Type", "application/json");
        b.method(method, body == null ? BodyPublishers.noBody() : BodyPublishers.ofString(body));
        return client.send(b.build(), BodyHandlers.ofString());
    }

    private JsonNode jsonOf(HttpResponse<String> response) {
        return json.readTree(response.body());
    }

    private long createTask(String title, boolean completed) {
        return service.create(new TaskRequest(title, null, completed, null, null)).id();
    }

    private long totalOf(String path) throws Exception {
        HttpResponse<String> r = send("GET", path, null);
        assertEquals(200, r.statusCode());
        return jsonOf(r).get("total").asLong();
    }

    @Test
    void totalCountsCompletedAndOpenTasks() throws Exception {
        createTask("open 1", false);
        createTask("open 2", false);
        createTask("done", true);
        assertEquals(3L, totalOf("/api/tasks/count"));
    }

    @Test
    void emptyStoreReturnsZero() throws Exception {
        assertEquals(0L, totalOf("/api/tasks/count"));
    }

    @Test
    void totalFollowsCreateAndDelete() throws Exception {
        createTask("existing", false);
        long n = totalOf("/api/tasks/count");
        assertEquals(1L, n);

        HttpResponse<String> created = send("POST", "/api/tasks", "{\"title\":\"added\"}");
        assertEquals(201, created.statusCode());
        long id = jsonOf(created).get("id").asLong();
        assertEquals(n + 1, totalOf("/api/tasks/count"));

        assertEquals(204, send("DELETE", "/api/tasks/" + id, null).statusCode());
        assertEquals(n, totalOf("/api/tasks/count"));
    }

    @Test
    void countIsNotHandledAsTaskId() throws Exception {
        createTask("only", false);
        HttpResponse<String> r = send("GET", "/api/tasks/count", null);
        assertEquals(200, r.statusCode());
        JsonNode body = jsonOf(r);
        assertTrue(body.has("total"));
        assertFalse(body.has("id"));
        assertFalse(body.has("title"));
    }

    @Test
    void queryParametersAreIgnored() throws Exception {
        createTask("open 1", false);
        createTask("open 2", false);
        createTask("done", true);
        long unfiltered = totalOf("/api/tasks/count");
        assertEquals(3L, unfiltered);
        assertEquals(unfiltered, totalOf("/api/tasks/count?completed=true&limit=x"));
    }

    @Test
    void totalIsAJsonInteger() throws Exception {
        createTask("one", false);
        JsonNode total = jsonOf(send("GET", "/api/tasks/count", null)).get("total");
        assertTrue(total.isIntegralNumber());
        assertFalse(total.isString());
    }

    @Test
    void existingEndpointsAreUnchanged() throws Exception {
        createTask("a", false);
        createTask("b", true);
        HttpResponse<String> stats = send("GET", "/api/tasks/stats", null);
        assertEquals(200, stats.statusCode());
        assertEquals(jsonOf(stats).get("total").asLong(), totalOf("/api/tasks/count"));
        assertEquals(200, send("GET", "/api/tasks/recent", null).statusCode());
    }

    @ParameterizedTest
    @ValueSource(strings = {"POST", "PUT", "PATCH", "DELETE"})
    void otherMethodsAreNotSuccessful(String method) throws Exception {
        createTask("keep", false);
        int status = send(method, "/api/tasks/count", "{\"title\":\"x\"}").statusCode();
        assertFalse(status >= 200 && status < 300, method + " returned " + status);
        assertEquals(1L, repository.count());
    }
}
