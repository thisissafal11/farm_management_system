package com.farm;

import com.fasterxml.jackson.databind.JsonNode;
import java.util.*;
import java.util.stream.Collectors;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.bind.annotation.*;
import org.springframework.web.server.ResponseStatusException;
import static com.farm.Resource.*;
import static org.springframework.http.HttpStatus.*;

@RestController
@RequestMapping("/api/v2/farms/{farm}/{module}")
@Transactional
class RecordController {
    private final FarmStore store;
    private final JdbcTemplate db;

    RecordController(FarmStore store, JdbcTemplate db) {
        this.store = store;
        this.db = db;
    }

    @GetMapping
    List<Map<String, Object>> list(@PathVariable long farm, @PathVariable String module) {
        store.access(farm, false);
        return db.query(named(module).query + " order by t.id desc", ROW, farm);
    }

    @GetMapping("/{id}")
    Map<String, Object> get(@PathVariable long farm, @PathVariable String module, @PathVariable long id) {
        store.access(farm, false);
        return named(module).one(db, farm, id);
    }

    @PostMapping
    @ResponseStatus(CREATED)
    Map<String, Object> create(@PathVariable long farm, @PathVariable String module, @RequestBody JsonNode body) {
        store.access(farm, true);
        Resource resource = named(module);
        var values = new RecordInput(db, farm, body).read(resource);
        long id = store.insert(resource.table, values);
        if (resource == MOVEMENTS) checkStock(values.get("item_id"));
        return resource.one(db, farm, id);
    }

    @PutMapping("/{id}")
    Map<String, Object> update(@PathVariable long farm, @PathVariable String module,
                               @PathVariable long id, @RequestBody JsonNode body) {
        store.access(farm, true);
        Resource resource = named(module);
        var before = resource.one(db, farm, id);
        var values = new RecordInput(db, farm, body).read(resource);
        if (resource == INVENTORY && !before.get("unit").equals(values.get("unit"))
                && !db.queryForList("select id from stock_movement where item_id=? limit 1", id).isEmpty()) {
            throw new ResponseStatusException(CONFLICT, "Cannot change units after recording stock movements.");
        }
        String assignments = values.keySet().stream().map(k -> k + "=?").collect(Collectors.joining(","));
        var args = new ArrayList<>(values.values());
        args.add(id);
        db.update("update " + resource.table + " set " + assignments + " where id=?", args.toArray());
        if (resource == MOVEMENTS) {
            checkStock(before.get("itemId"));
            checkStock(values.get("item_id"));
        }
        return resource.one(db, farm, id);
    }

    @DeleteMapping("/{id}")
    @ResponseStatus(NO_CONTENT)
    void remove(@PathVariable long farm, @PathVariable String module, @PathVariable long id) {
        store.access(farm, true);
        Resource resource = named(module);
        var before = resource.one(db, farm, id);
        db.update("delete from " + resource.table + " where id=?", id);
        if (resource == MOVEMENTS) checkStock(before.get("itemId"));
    }

    private void checkStock(Object item) {
        var negative = db.queryForList("""
                select 1 from (
                    select sum(case when movement_type='IN' then quantity else -quantity end)
                    over (order by occurred_at, id) as balance from stock_movement where item_id=?
                ) history where balance<0 limit 1
                """, item);
        if (!negative.isEmpty()) {
            throw new ResponseStatusException(CONFLICT, "This change would leave negative stock.");
        }
    }
}
