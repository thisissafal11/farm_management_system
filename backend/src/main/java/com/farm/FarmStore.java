package com.farm;

import java.util.*;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.jdbc.core.simple.SimpleJdbcInsert;
import org.springframework.security.core.context.SecurityContextHolder;
import org.springframework.stereotype.Repository;
import org.springframework.web.server.ResponseStatusException;
import static org.springframework.http.HttpStatus.*;

@Repository
class FarmStore {
    private final JdbcTemplate db;

    FarmStore(JdbcTemplate db) {
        this.db = db;
    }

    long userId() {
        String email = SecurityContextHolder.getContext().getAuthentication().getName();
        return db.queryForObject("select id from farm_user where email=?", Long.class, email);
    }

    // Serialize writes within a farm, including membership changes and stock checks.
    String access(long farm, boolean write) {
        if (write) {
            db.queryForList("select id from farm where id=? for update", farm);
        }
        String role = db.queryForList("select role from farm_membership where farm_id=? and user_id=?",
                String.class, farm, userId()).stream().findFirst().orElseThrow(FarmStore::missing);
        if (write && !Set.of("OWNER", "EDITOR").contains(role)) {
            throw new ResponseStatusException(FORBIDDEN, "Read-only farm access");
        }
        return role;
    }

    void owner(long farm) {
        if (!access(farm, true).equals("OWNER")) {
            throw new ResponseStatusException(FORBIDDEN, "Only the farm owner can do this");
        }
    }

    // Table and column names are supplied only by the server's resource definitions.
    long insert(String table, Map<String, ?> values) {
        return new SimpleJdbcInsert(db).withTableName(table)
                .usingColumns(values.keySet().toArray(String[]::new))
                .usingGeneratedKeyColumns("id").executeAndReturnKey(values).longValue();
    }

    static ResponseStatusException missing() {
        return new ResponseStatusException(HttpStatus.NOT_FOUND, "Record not found");
    }

    static ResponseStatusException invalid(String message) {
        return new ResponseStatusException(BAD_REQUEST, message);
    }
}
