package com.farm;

import com.fasterxml.jackson.databind.JsonNode;
import java.math.BigDecimal;
import java.time.*;
import java.time.format.DateTimeParseException;
import java.util.*;
import org.springframework.jdbc.core.JdbcTemplate;
import static com.farm.FarmStore.invalid;
import static com.farm.Resource.*;

final class RecordInput {
    private final JdbcTemplate db;
    private final long farm;
    private final JsonNode body;
    private final Set<String> accepted = new HashSet<>();
    private final Map<String, Object> columns = new LinkedHashMap<>();

    RecordInput(JdbcTemplate db, long farm, JsonNode body) {
        this.db = db;
        this.farm = farm;
        this.body = body;
        if (!body.isObject()) throw invalid("Expected a record");
    }

    Map<String, Object> read(Resource resource) {
        if (resource.direct) columns.put("farm_id", farm);
        switch (resource) {
            case FIELDS -> {
                put("name", text("name", 150, true));
                put("area", number("area", 3, false));
                put("soil_type", text("soilType", 100, false));
            }
            case SEASONS -> {
                put("name", text("name", 100, true));
                dates("startDate", "start_date", "endDate", "end_date", false);
            }
            case CROPS -> {
                put("field_id", link("fieldId", FIELDS, true));
                put("season_id", link("seasonId", SEASONS, false));
                put("crop_type_id", type("crop_type", text("cropType", 100, true)));
                put("variety", text("variety", 100, false));
                dates("plantingDate", "planting_date", "expectedHarvest", "expected_harvest", false);
                put("status", choice("status", "PLANNED", "GROWING", "HARVESTED", "FAILED"));
            }
            case HARVESTS -> {
                put("crop_id", link("cropId", CROPS, true));
                put("harvest_date", date("harvestDate", true));
                put("quantity", number("quantity", 3, true));
                put("unit", text("unit", 30, true));
            }
            case LIVESTOCK -> {
                put("type_id", type("livestock_type", text("species", 100, true)));
                put("tag_no", text("tagNo", 100, true));
                put("breed", text("breed", 100, false));
                put("birth_date", date("birthDate", false));
                put("status", choice("status", "ACTIVE", "SOLD", "DECEASED"));
            }
            case HEALTH -> {
                put("livestock_id", link("livestockId", LIVESTOCK, true));
                dates("checkDate", "check_date", "nextCheck", "next_check", true);
                put("diagnosis", text("diagnosis", 500, false));
                put("treatment", text("treatment", 500, false));
            }
            case INVENTORY -> {
                put("name", text("name", 150, true));
                put("category", text("category", 100, false));
                put("unit", text("unit", 30, true));
                put("reorder_level", number("reorderLevel", 3, false));
            }
            case MOVEMENTS -> {
                put("item_id", link("itemId", INVENTORY, true));
                put("movement_type", choice("movementType", "IN", "OUT"));
                put("quantity", number("quantity", 3, true));
                put("occurred_at", timestamp("occurredAt", true));
            }
            case ACTIVITIES -> {
                put("title", text("title", 150, true));
                put("crop_id", link("cropId", CROPS, false));
                put("livestock_id", link("livestockId", LIVESTOCK, false));
                put("occurred_at", timestamp("occurredAt", false));
                put("notes", text("notes", 1000, false));
            }
            case TASKS -> {
                put("title", text("title", 150, true));
                put("activity_id", link("activityId", ACTIVITIES, false));
                Long user = id("assignedTo", false);
                if (user != null && db.queryForList(
                        "select id from farm_membership where farm_id=? and user_id=?", farm, user).isEmpty()) {
                    throw invalid("Assignee must belong to this farm");
                }
                put("assigned_to", user);
                put("due_at", timestamp("dueAt", false));
                put("status", choice("status", "OPEN", "IN_PROGRESS", "DONE", "CANCELLED"));
                put("priority", choice("priority", "NORMAL", "LOW", "HIGH"));
            }
            case FINANCE -> {
                String kind = choice("kind", "INCOME", "EXPENSE");
                String category = text("category", 100, true);
                db.update("merge into finance_category(name,kind) key(name,kind) values(?,?)", category, kind);
                put("category_id", db.queryForObject("select id from finance_category where name=? and kind=?",
                        Long.class, category, kind));
                put("amount", number("amount", 2, true));
                String currency = text("currency", 3, true).toUpperCase(Locale.ROOT);
                if (!currency.matches("[A-Z]{3}")) throw invalid("Enter a three-letter currency code");
                put("currency", currency);
                put("transaction_date", date("transactionDate", true));
                put("notes", text("notes", 1000, false));
            }
        }
        body.fieldNames().forEachRemaining(key -> {
            if (!accepted.contains(key)) throw invalid("Unexpected field: " + key);
        });
        return columns;
    }

    private void put(String column, Object value) {
        columns.put(column, value);
    }

    private Long type(String table, String name) {
        db.update("merge into " + table + "(name) key(name) values(?)", name);
        return db.queryForObject("select id from " + table + " where name=?", Long.class, name);
    }

    private String value(String key, boolean required, boolean numeric) {
        accepted.add(key);
        JsonNode node = body.path(key);
        if (!node.isMissingNode() && !node.isNull() && !node.isTextual() && !(numeric && node.isNumber())) {
            throw invalid("Invalid " + key);
        }
        String value = node.asText("").strip();
        if (value.isEmpty() && required) throw invalid(key + " is required");
        return value.isEmpty() ? null : value;
    }

    private String text(String key, int max, boolean required) {
        String value = value(key, required, false);
        if (value != null && value.length() > max) throw invalid(key + " is too long");
        return value;
    }

    private String choice(String key, String... options) {
        String value = text(key, 30, key.equals("movementType") || key.equals("kind"));
        if (value == null) return options[0];
        if (!List.of(options).contains(value)) throw invalid("Invalid " + key);
        return value;
    }

    private BigDecimal number(String key, int scale, boolean positive) {
        String raw = value(key, positive, true);
        if (raw == null) return null;
        if (!raw.matches("[0-9]{1," + (14 - scale) + "}(\\.[0-9]{1," + scale + "})?")) {
            throw invalid("Invalid " + key + ". Use up to " + scale + " decimal places.");
        }
        BigDecimal amount = new BigDecimal(raw);
        if (positive && amount.signum() <= 0) throw invalid(key + " must be positive");
        return amount;
    }

    private Long id(String key, boolean required) {
        String raw = value(key, required, true);
        if (raw == null) return null;
        try {
            long id = Long.parseLong(raw);
            if (id > 0) return id;
        } catch (NumberFormatException ignored) {}
        throw invalid("Invalid " + key);
    }

    private Long link(String key, Resource parent, boolean required) {
        Long id = id(key, required);
        if (id != null) parent.one(db, farm, id);
        return id;
    }

    private LocalDate date(String key, boolean required) {
        String raw = text(key, 10, required);
        try {
            return raw == null ? null : LocalDate.parse(raw);
        } catch (DateTimeParseException ex) {
            throw invalid("Invalid date for " + key);
        }
    }

    private LocalDateTime timestamp(String key, boolean required) {
        String raw = text(key, 26, required);
        try {
            return raw == null ? null : LocalDateTime.parse(raw);
        } catch (DateTimeParseException ex) {
            throw invalid("Invalid date and time for " + key);
        }
    }

    private void dates(String start, String startColumn, String end, String endColumn, boolean required) {
        LocalDate first = date(start, required);
        LocalDate last = date(end, false);
        if (first != null && last != null && first.isAfter(last)) throw invalid(end + " precedes " + start);
        put(startColumn, first);
        put(endColumn, last);
    }
}
