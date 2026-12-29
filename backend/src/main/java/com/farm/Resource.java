package com.farm;

import java.math.BigDecimal;
import java.sql.*;
import java.util.*;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.jdbc.core.RowMapper;

// Each query exposes the owning farm, including records owned through a parent.
enum Resource {
    FIELDS("field"),
    SEASONS("season"),
    CROPS("crop", "f.farm_id", ", k.name as crop_type, f.name as field_name, s.name as season_name",
            " join field f on f.id=t.field_id join crop_type k on k.id=t.crop_type_id left join season s on s.id=t.season_id"),
    HARVESTS("harvest", "f.farm_id", ", k.name as crop_type, f.name as field_name",
            " join crop c on c.id=t.crop_id join field f on f.id=c.field_id join crop_type k on k.id=c.crop_type_id"),
    LIVESTOCK("livestock", "t.farm_id", ", k.name as species", " join livestock_type k on k.id=t.type_id"),
    HEALTH("livestock_health", "l.farm_id", ", l.tag_no", " join livestock l on l.id=t.livestock_id"),
    INVENTORY("inventory_item", "t.farm_id", """
            , coalesce((select sum(case when m.movement_type='IN' then m.quantity else -m.quantity end)
              from stock_movement m where m.item_id=t.id),0) as balance
            """, ""),
    MOVEMENTS("stock_movement", "i.farm_id", ", i.name as item_name, i.unit",
            " join inventory_item i on i.id=t.item_id"),
    ACTIVITIES("activity", "t.farm_id", ", k.name as crop_type, l.tag_no",
            " left join crop c on c.id=t.crop_id left join crop_type k on k.id=c.crop_type_id left join livestock l on l.id=t.livestock_id"),
    TASKS("task", "t.farm_id", ", u.name as assignee, a.title as activity_title",
            " left join farm_user u on u.id=t.assigned_to left join activity a on a.id=t.activity_id"),
    FINANCE("finance_transaction", "t.farm_id", ", k.name as category, k.kind",
            " join finance_category k on k.id=t.category_id");

    final String table;
    final String query;
    final boolean direct;

    Resource(String table) {
        this(table, "t.farm_id", "", "");
    }

    Resource(String table, String owner, String extra, String joins) {
        this.table = table;
        this.direct = owner.equals("t.farm_id");
        this.query = "select t.*" + extra + " from " + table + " t" + joins + " where " + owner + "=?";
    }

    String path() {
        return name().toLowerCase(Locale.ROOT);
    }

    static Resource named(String name) {
        for (Resource r : values()) {
            if (r.path().equals(name)) return r;
        }
        throw FarmStore.missing();
    }

    Map<String, Object> one(JdbcTemplate db, long farm, long id) {
        return db.query(query + " and t.id=?", ROW, farm, id).stream()
                .findFirst().orElseThrow(FarmStore::missing);
    }

    static final RowMapper<Map<String, Object>> ROW = (rs, row) -> {
        var result = new LinkedHashMap<String, Object>();
        var metadata = rs.getMetaData();
        for (int i = 1; i <= metadata.getColumnCount(); i++) {
            String[] parts = metadata.getColumnLabel(i).toLowerCase(Locale.ROOT).split("_");
            var key = new StringBuilder(parts[0]);
            for (int j = 1; j < parts.length; j++) {
                key.append(Character.toUpperCase(parts[j].charAt(0))).append(parts[j].substring(1));
            }
            Object value = switch (rs.getObject(i)) {
                case java.sql.Date d -> d.toLocalDate();
                case Timestamp t -> t.toLocalDateTime();
                case BigDecimal amount -> amount.toPlainString();
                case null -> null;
                default -> rs.getObject(i);
            };
            result.put(key.toString(), value);
        }
        return result;
    };
}
